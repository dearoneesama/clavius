-- Builds a core program from the source arena. Every core node gets the span of the source node it
-- comes from, and every `Check` gets an obligation that points at that source node.

local arena = require 'clavius.ir.arena'
local coretypes = require 'clavius.coretypes'
local typetab = require 'clavius.ir.typetab'

--- The function whose unit is being built.
--- @class BuilderFunction
--- @field id NodeId its Function node
--- @field kind 'exec' | 'spec' | 'lemma'
--- @field result NodeId|nil its ClvReturn
--- @field posts NodeId[] its ClvPost nodes
--- @field entry table<NodeId, NodeId> the entry snapshot of each assigned or `---@move` parameter, as a Var term

--- A spec function's declarations: the FunDecl that stands for it, and the constant that guards its
--- axioms. Only a recursive one takes fuel, its FunDecl's first parameter.
--- @class BuilderSpec
--- @field id NodeId its Function node
--- @field name string
--- @field guard string
--- @field recursive boolean

--- The spec function whose definition is being lowered to an axiom: calls in its cycle take the fuel
--- that the axiom binds.
--- @class BuilderAxiom
--- @field fn NodeId the Function node
--- @field fuel string the bound fuel variable

--- A counting loop's counter, for the length that its iterations give a Seq.
--- @class BuilderCounter
--- @field start NodeId the term of its first value
--- @field step NodeId the term of its literal step

--- The state of elaborate. `old(p)` is the value that the `---@mut` parameter `p` had on entry. While a call
--- lowers its callee's clauses, it is the argument's value before the call.
--- @class Builder
--- @field src SrcArena
--- @field index NodeIndex
--- @field res Resolution
--- @field consts Constexprs
--- @field typeinfo TypeInfo
--- @field tt TypeTab
--- @field own Ownership
--- @field effects Effects
--- @field termination Termination
--- @field triggers Triggers
--- @field core CoreArena
--- @field decls NodeId[] the SortDecl, RecordDecl, FunDecl and Axiom nodes
--- @field obligations Obligation[]
--- @field assumptions Assumption[]
--- @field specs BuilderSpec[] the spec functions in source order
--- @field spec_of table<NodeId, BuilderSpec> each spec function's by its Function node
--- @field fuel table<NodeId, integer> how often the unit being built may unfold each spec function, when not once
--- @field axiom BuilderAxiom|nil
--- @field vars NodeId[] the VarDecl nodes of the unit being built
--- @field declared table<string, boolean> the names of those variables
--- @field temps integer the temporaries of the unit being built
--- @field loops integer the loops of the unit being built
--- @field breaks string[] the Block labels of the loops around the statement being lowered, innermost last
--- @field fn BuilderFunction|nil
--- @field spec boolean whether a contract clause is being lowered: its arithmetic is exact and has no checks
--- @field ghost boolean whether spec or proof code is being lowered: its arithmetic is exact
--- @field subst table<NodeId, NodeId> the term that stands for each declaration in the clause being lowered
--- @field olds table<NodeId, NodeId> what `old` gives for each `---@mut` parameter
--- @field writes table<NodeId, boolean> the source nodes with a call in them that writes a `---@mut` argument
--- @field inline table<NodeId, NodeId>|nil while a trigger is being lowered, the value that stands for each `local` of a quantifier's body
--- @field key_terms table<NodeId, NodeId> source key node of a Seq index lowered so far -> its core term, or its snapshot for an alias's key
--- @field entries table<NodeId, string[]> loop -> the variable that holds the Seq of each of its frames on entry
--- @field counters table<NodeId, BuilderCounter> loop -> its counter's first value and literal step
--- @field snapped table<NodeId, boolean> the index keys of aliases' paths that hold their snapshots, and the counters of `ipairs` loops

local M = {}

--- Returns a builder that goes on from the declarations of the run's types.
--- @param src SrcArena
--- @param index NodeIndex
--- @param res Resolution
--- @param consts Constexprs
--- @param typeinfo TypeInfo
--- @param tt TypeTab
--- @param own Ownership
--- @param effects Effects
--- @param termination Termination
--- @param triggers Triggers
--- @param core CoreArena the run's core arena, with the declarations of its types
--- @param declared NodeId[] those declarations
--- @return Builder
function M.new(src, index, res, consts, typeinfo, tt, own, effects, termination, triggers, core, declared)
    local decls = {}
    for i, d in ipairs(declared) do
        decls[i] = d
    end
    local writes = {}
    for _, id in ipairs(index.by_tag.Call or {}) do
        local op = typeinfo.ops[id]
        local callee = op and op.callee and src.nodes[op.callee] --[[@as SrcFunction]]
        if callee and arena.has_directive(src, callee, 'ClvMut') then
            local up = id
            while up ~= 0 do
                writes[up] = true
                up = index.parent[up]
            end
        end
    end
    return {
        src = src,
        index = index,
        res = res,
        consts = consts,
        typeinfo = typeinfo,
        tt = tt,
        own = own,
        effects = effects,
        termination = termination,
        triggers = triggers,
        core = core,
        decls = decls,
        obligations = {},
        assumptions = {},
        specs = {},
        spec_of = {},
        fuel = {},
        axiom = nil,
        vars = {},
        declared = {},
        temps = 0,
        loops = 0,
        breaks = {},
        fn = nil,
        spec = false,
        ghost = false,
        subst = {},
        olds = {},
        key_terms = {},
        writes = writes,
        inline = nil,
        snapped = {},
        entries = {},
        counters = {},
    }
end

--- Adds a core node that comes from the source node `origin`.
--- @param b Builder
--- @param node CoreNode
--- @param origin NodeId
--- @mut b
--- @return NodeId
function M.add(b, node, origin)
    return arena.add_core(b.core, node, b.src.spans[origin])
end

--- Adds a statement to `out`.
--- @param b Builder
--- @param out NodeId[]
--- @param node CoreNode
--- @param origin NodeId
--- @mut b, out
function M.emit(b, out, node, origin)
    out[#out + 1] = M.add(b, node, origin)
end

--- Adds a check of `cond` to `out`, with an obligation of `kind` on the source node `origin`. A contract
--- obligation names its clause.
--- @param b Builder
--- @param out NodeId[]
--- @param kind ObligationKind
--- @param cond NodeId
--- @param origin NodeId
--- @param clause NodeId|nil
--- @mut b, out
function M.check(b, out, kind, cond, origin, clause)
    b.obligations[#b.obligations + 1] = { kind = kind, node = origin, clause = clause }
    M.emit(b, out, { tag = 'Check', obligation = #b.obligations, cond = cond }, origin)
end

--- Adds a check of `cond` to `out` for the pending obligation `p` of a checking pass.
--- @param b Builder
--- @param out NodeId[]
--- @param cond NodeId
--- @param p PendingObligation
--- @mut b, out
function M.check_pending(b, out, cond, p)
    b.obligations[#b.obligations + 1] = { kind = p.kind, node = p.node, pending = p.id, places = p.places }
    M.emit(b, out, { tag = 'Check', obligation = #b.obligations, cond = cond }, p.node)
end

--- Adds a check of a loop's generated invariant about a Seq that it writes, with an obligation of `kind`
--- on the loop.
--- @param b Builder
--- @param out NodeId[]
--- @param kind 'invariant_entry' | 'invariant_preserved'
--- @param cond NodeId
--- @param loop NodeId
--- @mut b, out
function M.check_frame(b, out, kind, cond, loop)
    b.obligations[#b.obligations + 1] = { kind = kind, node = loop, frame = true }
    M.emit(b, out, { tag = 'Check', obligation = #b.obligations, cond = cond }, loop)
end

--- Adds an assumption of `cond` to `out`, justified by `kind`, from the source node `origin`. A trusted
--- one names the Function it trusts.
--- @param b Builder
--- @param out NodeId[]
--- @param kind Justification
--- @param cond NodeId
--- @param origin NodeId
--- @param decl NodeId|nil
--- @mut b, out
function M.assume(b, out, kind, cond, origin, decl)
    b.assumptions[#b.assumptions + 1] = { kind = kind, node = origin, decl = decl }
    M.emit(b, out, { tag = 'Assume', assumption = #b.assumptions, cond = cond }, origin)
end

--- Starts a new unit with no variables.
--- @param b Builder
--- @mut b
function M.start_unit(b)
    b.vars, b.declared = {}, {}
    b.temps, b.loops = 0, 0
end

--- Declares a variable of the unit being built.
--- @param b Builder
--- @param name string
--- @param sort string
--- @param origin NodeId
--- @mut b
function M.var(b, name, sort, origin)
    b.vars[#b.vars + 1] = M.add(b, { tag = 'VarDecl', name = name, sort = sort }, origin)
    b.declared[name] = true
end

--- Declares a fresh variable. Its name starts with `$`, so it can't clash with a Lua name.
--- @param b Builder
--- @param sort string
--- @param origin NodeId
--- @mut b
--- @return string name
function M.temp(b, sort, origin)
    b.temps = b.temps + 1
    local name = ('$t%d'):format(b.temps)
    M.var(b, name, sort, origin)
    return name
end

--- Returns a fresh label for a loop's Block: `loop$1`, `loop$2` and so on in each unit.
--- @param b Builder
--- @mut b
--- @return string
function M.loop_label(b)
    b.loops = b.loops + 1
    return ('loop$%d'):format(b.loops)
end

--- Returns the term `-2^53 <= t and t <= 2^53`.
--- @param b Builder
--- @param t NodeId
--- @param origin NodeId
--- @mut b
--- @return NodeId
function M.is_int53(b, t, origin)
    return coretypes.is_int53(b.core, t, b.src.spans[origin])
end

--- Returns the term that says the measure `after` is below `before` in the lexicographic order: at
--- some position the expression was non-negative and is now smaller, and every expression before that
--- position is unchanged. Both lists have the same length. Only `before` is bounded below, so the
--- step to `after` may overshoot below zero.
--- e.g. for `(a1, b1)` below `(a0, b0)`:
---
---     (BinOp or
---       (BinOp and (BinOp <= (Int 0) a0) (BinOp < a1 a0))
---       (BinOp and (BinOp == a1 a0) (BinOp and (BinOp <= (Int 0) b0) (BinOp < b1 b0))))
--- @param b Builder
--- @param before NodeId[]
--- @param after NodeId[]
--- @param origin NodeId
--- @mut b
--- @return NodeId
function M.decreases(b, before, after, origin)
    assert(#before == #after, 'builder: measures of different lengths')
    -- built from the last position, where only a decrease will do
    local cond = nil
    for i = #before, 1, -1 do
        local zero = M.add(b, { tag = 'Int', text = '0' }, origin)
        local bounded = M.add(b, { tag = 'BinOp', op = '<=', lhs = zero, rhs = before[i] }, origin)
        local smaller = M.add(b, { tag = 'BinOp', op = '<', lhs = after[i], rhs = before[i] }, origin)
        local here = M.add(b, { tag = 'BinOp', op = 'and', lhs = bounded, rhs = smaller }, origin) -- decreases at i
        if cond ~= nil then
            local same = M.add(b, { tag = 'BinOp', op = '==', lhs = after[i], rhs = before[i] }, origin)
            local later = M.add(b, { tag = 'BinOp', op = 'and', lhs = same, rhs = cond }, origin) -- decreases after i
            here = M.add(b, { tag = 'BinOp', op = 'or', lhs = here, rhs = later }, origin)
        end
        cond = here
    end
    return assert(cond, 'builder: a measure with no expression')
end

--- Returns the fact that a value of type `ty` satisfies or nil. `exec` says whether the value is exec
--- code's, whose Seqs have bounded lengths.
--- @param b Builder
--- @param ty TypeId|nil
--- @param t NodeId
--- @param origin NodeId
--- @param exec boolean
--- @mut b
--- @return NodeId|nil
function M.type_fact(b, ty, t, origin, exec)
    return coretypes.fact(b.core, b.tt, ty, t, b.src.spans[origin], exec)
end

--- Assumes the platform's bound on the length of the exec Seq `t` of type `ty`, which has grown.
--- @param b Builder
--- @param out NodeId[]
--- @param ty TypeId
--- @param t NodeId
--- @param origin NodeId
--- @mut b, out
function M.assume_bound(b, out, ty, t, origin)
    M.assume(b, out, 'length_bound', coretypes.within_bound(b.core, b.tt, ty, t, b.src.spans[origin]), origin)
end

--- Returns the type that a step goes to from a value of type `ty`: a field's, or a Seq's element type.
--- @param b Builder
--- @param ty TypeId
--- @param step PathStep
--- @return TypeId
local function step_type(b, ty, step)
    if type(step) == 'string' then
        return assert(typetab.field(b.tt, ty, step)).type
    end
    return typetab.elem(b.tt, ty)
end

--- Returns the type of the place at the end of a path.
--- @param b Builder
--- @param path FieldPath
--- @return TypeId
function M.path_type(b, path)
    local ty = b.typeinfo.types[path.root]
    for _, step in ipairs(path.steps) do
        ty = step_type(b, ty, step)
    end
    return ty
end

--- Returns the term that reads the place that a step goes to from `t`, of type `ty`: a field, or a Seq's
--- element at its key's term in `b.key_terms`.
--- @param b Builder
--- @param t NodeId
--- @param ty TypeId
--- @param step PathStep
--- @param origin NodeId
--- @mut b
--- @return NodeId
local function step_term(b, t, ty, step, origin)
    if type(step) == 'string' then
        return M.add(b, { tag = 'Field', name = coretypes.field(b.tt, ty, step), record = t }, origin)
    end
    local key = assert(b.key_terms[step], 'builder: an index with no term')
    return M.add(b, { tag = 'App', fn = coretypes.seq_fn(b.tt, ty, 'at'), args = { t, key } }, origin)
end

--- Returns the term that reads the place at the end of a path. A declaration that a clause replaces
--- reads as its term there.
--- @param b Builder
--- @param path FieldPath
--- @param origin NodeId
--- @mut b
--- @return NodeId
function M.read(b, path, origin)
    local t = b.subst[path.root] or M.add(b, { tag = 'Var', name = M.name_of(b, path.root) }, origin)
    local ty = b.typeinfo.types[path.root]
    for _, step in ipairs(path.steps) do
        t = step_term(b, t, ty, step, origin)
        ty = step_type(b, ty, step)
    end
    return t
end

--- Returns the value `record`, of the class or Seq type `ty`, with the place that `steps[i]` onwards
--- name replaced by `value`.
--- @param b Builder
--- @param record NodeId
--- @param ty TypeId
--- @param steps PathStep[]
--- @param i integer
--- @param value NodeId
--- @param origin NodeId
--- @mut b
--- @decrease #steps - i
--- @return NodeId
function M.update(b, record, ty, steps, i, value, origin)
    local step = steps[i]
    if i < #steps then
        local inner = step_term(b, record, ty, step, origin)
        value = M.update(b, inner, step_type(b, ty, step), steps, i + 1, value, origin)
    end
    if type(step) == 'string' then
        return M.add(b, { tag = 'With', name = coretypes.field(b.tt, ty, step), record = record, value = value }, origin)
    end
    local args = { record, assert(b.key_terms[step], 'builder: an index with no term'), value }
    return M.add(b, { tag = 'App', fn = coretypes.seq_fn(b.tt, ty, 'update'), args = args }, origin)
end

--- Assigns `value` to the place that a path names: its local, or a field or element below it.
--- @param b Builder
--- @param out NodeId[]
--- @param path FieldPath
--- @param value NodeId
--- @param origin NodeId
--- @mut b, out
function M.assign(b, out, path, value, origin)
    local name = M.name_of(b, path.root)
    if #path.steps > 0 then
        local root = M.add(b, { tag = 'Var', name = name }, origin)
        value = M.update(b, root, b.typeinfo.types[path.root], path.steps, 1, value, origin)
    end
    M.emit(b, out, { tag = 'Assign', target = name, value = value }, origin)
end

--- Checks, in ghost code, that `t` fits where a value of the narrower type `to` is expected: a `Nat` is
--- non-negative, a `uint8` is in `0..255`, and an `int53` is within ±2^53. A value of type `from`
--- already does when it is `to`.
--- @param b Builder
--- @param out NodeId[]
--- @param to TypeId|nil
--- @param from TypeId|nil
--- @param t NodeId
--- @param origin NodeId
--- @mut b, out
function M.narrow(b, out, to, from, t, origin)
    if to == from or b.spec then
        return
    elseif to == typetab.NAT then
        M.check(b, out, 'nat', assert(M.type_fact(b, to, t, origin, false)), origin)
    elseif to == typetab.UINT8 then
        M.check(b, out, 'byte', assert(M.type_fact(b, to, t, origin, false)), origin)
    elseif to == typetab.INT53 then
        M.check(b, out, 'range', M.is_int53(b, t, origin), origin)
    end
end

--- Returns the term for `fuel` unfoldings: `$succ` applied that often to `$zero`.
--- @param b Builder
--- @param fuel integer
--- @param origin NodeId
--- @mut b
--- @return NodeId
function M.fuel(b, fuel, origin)
    local t = M.add(b, { tag = 'App', fn = '$zero', args = {} }, origin)
    for _ = 1, fuel do
        t = M.add(b, { tag = 'App', fn = '$succ', args = { t } }, origin)
    end
    return t
end

--- Returns whether two functions are in one cycle of recursive calls.
--- @param b Builder
--- @param f NodeId
--- @param g NodeId
--- @return boolean
function M.same_cycle(b, f, g)
    local cycle = b.termination.cycle[f]
    return cycle ~= nil and cycle == b.termination.cycle[g]
end

--- Assumes the axioms of every spec function but those in the cycle of `except`, if any, which is the
--- spec function whose unit is being built. That unit checks that the definitions in its cycle are
--- well founded, so it may not rely on them.
--- @param b Builder
--- @param out NodeId[]
--- @param except NodeId|nil a spec function's Function node
--- @param origin NodeId
--- @mut b, out
function M.definitions(b, out, except, origin)
    -- this spits out all assumptions although some may not needed.
    for _, spec in ipairs(b.specs) do
        if except == nil or not (spec.id == except or M.same_cycle(b, spec.id, except)) then
            M.assume(b, out, 'definition', M.add(b, { tag = 'App', fn = spec.guard, args = {} }, origin), origin)
        end
    end
end

--- Returns the variable that holds a local or a function's value: the unique name of the Binder or
--- ClvReturn that `id` is or refers to.
--- @param b Builder
--- @param id NodeId
--- @return string
function M.name_of(b, id)
    local binder = b.res.decl[id] or id
    return b.res.names[binder]
end

return M
