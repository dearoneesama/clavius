-- The resolve pass. It finds the declaration behind every name in the file, gives every local a
-- unique name such as `x$3`, and rejects whatever marked code uses beyond what `clavius.ir.support`
-- lists.

local arena = require 'clavius.ir.arena'
local diag = require 'clavius.ir.diag'
local source_nodes = require 'clavius.ir.source_nodes'
local support = require 'clavius.ir.support'

--- @class Resolution
--- @field decl table<NodeId, NodeId> what each Id refers to: a Binder, or in a `---@post` the ClvReturn of the function's value; an Id with no entry names a global
--- @field names table<NodeId, string> the unique name of each Binder and ClvReturn
--- @field functions table<NodeId, NodeId> the Function node of each function definition's Binder
--- @field defined table<NodeId, NodeId> the Binder that each top-level function definition defines
--- @field assigned table<NodeId, boolean> the Binders that an assignment anywhere in the file targets
--- @field mut table<NodeId, boolean> the Binders of `---@mut` parameters
--- @field move table<NodeId, boolean> the Binders of `---@move` parameters
--- @field frozen table<NodeId, boolean> the Binders and ClvReturns that are `---@frozen`
--- @field library table<NodeId, NodeId> the `---@meta` Function that each library or host call calls
--- @field floordiv table<NodeId, boolean> the calls that are `math.floor(a / b)`, integer division
--- @field table_calls table<NodeId, string> the `table` function, such as `table.insert`, that each call of one in exec code calls
--- @field string_calls table<NodeId, string> the built-in function on strings, such as `string.char`, of each call of one
--- @field prints table<NodeId, boolean> the calls of the built-in `print`
--- @field ipairs table<NodeId, NodeId> the Seq that each `for i, v in ipairs(t)` loop in marked code iterates, `t`
--- @field kinds table<NodeId, FunctionKind> the kind of each Function node
--- @field fuel table<NodeId, NodeId> the spec function's Function that each `---@reveal_with_fuel` names
--- @field prelude table<NodeId, PreludeName> the prelude function that each call of one in marked code calls
--- @field generalize_claims table<NodeId, NodeId> the claim of each `generalize`: the condition of the `assert` that ends its body
--- @field generalize_lemmas table<NodeId, NodeId> the lemma that each `generalize` by name generalizes, by the call
--- @field outer_reads PendingUse[] the reads in marked code of a local from outside its unit, which only a constant may be

--- A spec function that Clavius provides.
--- @alias PreludeName 'forall' | 'exists' | 'implies' | 'trigger' | 'choose' | 'generalize' | 'old' | SeqFunctionName | StringFunctionName

--- A function of the prelude's `Seq` namespace.
--- @alias SeqFunctionName 'Seq.push' | 'Seq.update' | 'Seq.sub' | 'Seq.concat' | 'Seq.count' | 'Seq.perm' | 'Seq.drop_last' | 'Seq.last'

--- A function of the prelude's `Str` namespace.
--- @alias StringFunctionName 'Str.len' | 'Str.byte' | 'Str.sub' | 'Str.bytes' | 'Str.join'

--- What a function is: a spec function, a lemma, or an exec function.
--- @alias FunctionKind 'spec' | 'lemma' | 'exec'

--- What the code being visited is: exec code, a spec function's body, or proof code.
--- @alias ResolveMode 'exec' | 'spec' | 'proof'

--- A read in marked code of a local declared outside its unit, or a call that marked code makes. Both
--- are checked once the whole file is resolved.
--- @class PendingUse
--- @field id NodeId the Id, or the Call
--- @field binder NodeId

--- @class ResolveState
--- @field src SrcArena
--- @field out Resolution
--- @field diags Diag[]
--- @field scope_parent integer[] the enclosing scope of each scope, or 0
--- @field scope_names table<string, NodeId>[] the locals declared so far in each scope
--- @field unit_of table<NodeId, NodeId> the unit root, a ClvRegion or a Function, that declared each local of marked code
--- @field binders integer locals so far
--- @field top_functions table<NodeId, boolean> the Function nodes of top-level function definitions
--- @field binder_of table<NodeId, NodeId> the Binder of each function definition's Function node
--- @field forward table<NodeId, boolean> the `local`s without values that declare only functions
--- @field gapped table<NodeId, boolean> forward-declared functions that may be called while still nil
--- @field verified table<NodeId, boolean> the Function nodes whose bodies are marked code
--- @field loop_vars table<NodeId, boolean> the Binders of `for` loops, which marked code may not assign
--- @field fn NodeId|nil the Binder of the function definition whose body is being visited, or the Function of a quantifier's body
--- @field in_clause boolean whether a contract clause is being visited
--- @field old_place boolean whether a `---@post` or a loop invariant is being visited, where `old` may be
--- @field mode ResolveMode
--- @field ghost table<NodeId, boolean> the declarations in ghost code, which exec code can't see
--- @field proof_loops integer|nil the loops opened in the proof code being visited in exec code, or nil outside it
--- @field choose_place NodeId|nil the value of the `local` of one name, or the assignment to one, being visited: the one place `choose` may be
--- @field generalize_depth integer the `generalize` bodies around the code being visited
--- @field generalize_depth_of table<NodeId, integer> the `generalize_depth` where each declaration was made
--- @field generalize_initializer_of table<NodeId, NodeId> the initializer of each `local` in the body of a `generalize`
--- @field calls PendingUse[]
--- @field iface Interface|nil what the run's `---@meta` files declare
--- @field meta_kind MetaKind|nil the kind of `---@meta` file being resolved, or nil for a Lua module
--- @field meta_functions table<NodeId, boolean> the Function nodes that the run's `---@meta` files declare
--- @field top_statements table<NodeId, boolean> the file's top-level statements, outside regions
--- @field alias_path table<NodeId, string> the library name of each alias Binder, such as `math.floor`
--- @field alias_calls PendingUse[] the calls in marked code through an alias

local M = {}

--- @param st ResolveState
--- @param code DiagCode
--- @param id NodeId
--- @param args string[]
--- @param related NodeId[]|nil the other nodes it points at
--- @mut st
local function report(st, code, id, args, related)
    st.diags[#st.diags + 1] = diag.at_node(code, id, args, related)
end

--- @param st ResolveState
--- @param parent integer
--- @mut st
--- @return integer scope
local function open(st, parent)
    local s = #st.scope_parent + 1
    st.scope_parent[s] = parent
    st.scope_names[s] = {}
    return s
end

--- Gives a declaration its unique name and binds `name` to it in `scope`.
--- @param st ResolveState
--- @param id NodeId a Binder or a ClvReturn
--- @param name string
--- @param scope integer
--- @param unit NodeId the unit root, or 0 outside marked code
--- @mut st
local function declare(st, id, name, scope, unit)
    st.binders = st.binders + 1
    st.out.names[id] = ('%s$%d'):format(name, st.binders)
    st.scope_names[scope][name] = id
    st.ghost[id] = st.mode ~= 'exec'
    st.generalize_depth_of[id] = st.generalize_depth
    if unit ~= 0 then
        st.unit_of[id] = unit
    end
end

--- Returns the declaration that `name` refers to in `scope`, or nil for a global. Unmarked code doesn't
--- see ghost declarations, which don't exist at runtime.
--- @param st ResolveState
--- @param scope integer
--- @param name string
--- @param ghosts boolean whether ghost declarations count
--- @return NodeId|nil
local function lookup(st, scope, name, ghosts)
    local s = scope
    while s ~= 0 do
        local b = st.scope_names[s][name]
        if b ~= nil and (ghosts or not st.ghost[b]) then
            return b
        end
        s = st.scope_parent[s]
    end
    return nil
end

--- If `id` names a global or a field of one, such as `print` or `math.floor`, returns the global and
--- the name as written. A ghost local hides a global of its name here, as it does for every other use
--- in marked code, so that exec code naming it is reported as using a ghost name.
--- @param st ResolveState
--- @param id NodeId
--- @param scope integer
--- @return string|nil base
--- @return string|nil path
local function global_name(st, id, scope)
    local base, path = support.global_path(st.src, id)
    if base ~= nil and lookup(st, scope, base, true) == nil then
        return base, path
    end
    return nil, nil
end

--- Reports a use of a global in marked code other than a call to `assert`, `assume`, `error` or a prelude
--- function.
--- @param st ResolveState
--- @param id NodeId
--- @param base string
--- @param path string
--- @mut st
local function report_global(st, id, base, path)
    local use = support.global_use(base, path)
    if support.PRELUDE[path] then
        report(st, 'E-prelude-form', id, { 'prelude-value' })
    elseif st.iface ~= nil and st.iface.functions[path] ~= nil then
        report(st, 'E-unsupported-feature', id, { 'library-value' })
    elseif use == 'supported' then
        report(st, 'E-unsupported-feature', id, { 'call-value' })
    elseif use == 'banned' then
        report(st, 'E-banned-call', id, { path })
    elseif use == 'library' then
        report(st, 'E-unsupported-call', id, { path })
    else
        report(st, 'E-banned-global', id, { base })
    end
end

--- Records the declaration of an Id. In marked code, a local of another unit may be read only if it is
--- a constant, which is known once the whole file is resolved, and a function only by calling it. Exec
--- code may not name a ghost declaration.
--- @param st ResolveState
--- @param id NodeId
--- @param scope integer
--- @param unit NodeId
--- @mut st
local function use(st, id, scope, unit)
    local n = st.src.nodes[id] --[[@as SrcId]]
    local b = lookup(st, scope, n.name, unit ~= 0)
    if b ~= nil then
        st.out.decl[id] = b
        if unit ~= 0 and st.mode == 'exec' and not st.in_clause and st.ghost[b] then
            report(st, 'E-mode', id, { 'ghost-name' })
        elseif unit ~= 0 and st.out.functions[b] then
            report(st, 'E-unsupported-feature', id, { 'function-name' })
        elseif unit ~= 0 and st.unit_of[b] ~= unit then
            st.out.outer_reads[#st.out.outer_reads + 1] = { id = id, binder = b }
        end
    elseif unit ~= 0 then
        report_global(st, id, n.name, n.name)
    end
end

--- Forward declaration.
local visit

--- Records the library aliases that a top-level `local` of unmarked code declares, such as
--- `local floor = math.floor`. A host function can't be aliased, since the host may install it later.
--- @param st ResolveState
--- @param n SrcLocal
--- @param scope integer
--- @mut st
local function record_aliases(st, n, scope)
    for i, b in ipairs(n.names) do
        local v = n.values[i]
        local path = v and select(2, global_name(st, v, scope))
        local fns = path and st.iface and st.iface.functions[path]
        local stdlib = fns and st.iface.kinds[fns[1]] == 'stdlib'
        if path ~= nil and (path == support.FLOORDIV or stdlib) then
            st.alias_path[b] = path
        end
    end
end

--- Checks that a statement call to `assume` has one argument. `assert` and `error` take any.
--- @param st ResolveState
--- @param id NodeId
--- @param n SrcCall
--- @param name string
--- @mut st
local function check_builtin_args(st, id, n, name)
    if name == 'assume' and #n.args ~= 1 then
        report(st, 'E-unsupported-feature', id, { 'assume-args' })
    end
end

--- Checks a call in marked code of a local: it must be a function definition whose parameters the
--- arguments match. Whether the callee is verified or `---@unsafe` is checked once the whole file is
--- resolved, since a forward-declared callee may be defined below.
--- @param st ResolveState
--- @param id NodeId
--- @param n SrcCall
--- @param scope integer
--- @mut st
local function check_local_call(st, id, n, scope)
    local callee = st.src.nodes[n.func]
    local b = callee.tag == 'Id' and n.method == nil and lookup(st, scope, callee.name, true) or nil
    local fn_id = b and st.out.functions[b]
    if not fn_id then
        report(st, 'E-unsupported-feature', id, { 'call' })
        return
    end
    --- @cast b NodeId
    local fn = st.src.nodes[fn_id] --[[@as SrcFunction]]
    if fn.vararg or #n.args ~= #fn.params then
        report(st, 'E-unsupported-feature', id, { 'call-args' })
    else
        st.calls[#st.calls + 1] = { id = id, binder = b }
    end
end

--- Returns the Id at the base of a callee, `f` in `f(x)` or `math` in `math.floor(x)`, when it names a
--- ghost declaration, or nil.
--- @param st ResolveState
--- @param id NodeId the callee
--- @param scope integer
--- @return NodeId|nil
local function ghost_base(st, id, scope)
    local n = st.src.nodes[id]
    if n.tag == 'Index' then
        id = n.obj
        n = st.src.nodes[id]
    end
    if n.tag == 'Id' then
        local b = lookup(st, scope, n.name, true)
        if b ~= nil and st.ghost[b] then
            return id
        end
    end
    return nil
end

--- Returns what a call of a local calls: a spec function, a lemma or an exec function, or nil when the
--- callee is no function definition.
--- @param st ResolveState
--- @param n SrcCall
--- @param scope integer
--- @return FunctionKind|nil
local function callee_kind(st, n, scope)
    local callee = st.src.nodes[n.func]
    local b = callee.tag == 'Id' and n.method == nil and lookup(st, scope, callee.name, true) or nil
    local fn_id = b and st.out.functions[b]
    if not fn_id then
        return nil
    end
    return st.out.kinds[fn_id]
end

--- Returns the key of the error for a call of a local function of kind `kind` where it isn't allowed, or
--- nil where it is. Exec code calls exec functions; contracts, invariants and measures call spec
--- functions; spec functions call spec functions; and proof code calls lemmas and spec functions.
--- @param st ResolveState
--- @param kind FunctionKind|nil
--- @return string|nil
local function misplaced_call(st, kind)
    if kind == 'spec' then
        return (st.mode == 'exec' and not st.in_clause) and 'spec-call' or nil
    elseif kind == 'lemma' then
        return (st.mode ~= 'proof' or st.in_clause) and 'lemma-call' or nil
    elseif st.in_clause then
        return 'call-in-contract'
    elseif kind == 'exec' and st.mode ~= 'exec' then
        return 'ghost-exec-call'
    end
    return nil
end

--- Returns whether every path through a block ends in `return`.
--- @param src SrcArena
--- @param id NodeId a Block
--- @decrease id
--- @return boolean
local function always_returns(src, id)
    local block = src.nodes[id] --[[@as SrcBlock]]
    for _, s in ipairs(block.statements) do
        local n = src.nodes[s]
        if n.tag == 'Return' or (n.tag == 'Block' and always_returns(src, s)) then
            return true
        elseif n.tag == 'If' and n.else_block ~= nil then
            local all = always_returns(src, n.else_block)
            for _, arm in ipairs(n.arms) do
                all = all and always_returns(src, (src.nodes[arm] --[[@as SrcIfArm]]).body)
            end
            if all then
                return true
            end
        end
    end
    return false
end

--- Visits the function that a quantifier takes. Its parameters are the bound variables, and its body is
--- spec code that holds what a spec function's body holds.
--- @param st ResolveState
--- @param id NodeId the Function
--- @param scope integer
--- @param unit NodeId
--- @mut st
--- @decrease id
local function visit_quantifier(st, id, scope, unit)
    local fn = st.src.nodes[id] --[[@as SrcFunction]]
    st.out.kinds[id] = 'spec'
    if fn.vararg then
        report(st, 'E-prelude-form', id, { 'quantifier-binders' })
        unit = 0
    elseif not always_returns(st.src, fn.body) then
        report(st, 'E-mode', id, { 'quantifier-return' })
    end
    local mode, outer_fn, proof_loops = st.mode, st.fn, st.proof_loops
    st.mode, st.fn, st.proof_loops = 'spec', id, nil
    local s = open(st, scope)
    for _, p in ipairs(fn.params) do
        declare(st, p, (st.src.nodes[p] --[[@as SrcBinder]]).name, s, unit)
    end
    visit(st, fn.body, s, unit)
    st.mode, st.fn, st.proof_loops = mode, outer_fn, proof_loops
end

--- Returns whether the expression `id` is spec code: it calls no lemma and is no `choose`. `res` needs
--- only the names under `id` resolved.
--- @param src SrcArena
--- @param res Resolution
--- @param id NodeId
--- @decrease id
--- @return boolean
function M.is_term(src, res, id)
    local n = src.nodes[id]
    if n.tag == 'Call' then
        local b = res.decl[n.func]
        local fn_id = b and res.functions[b]
        if res.prelude[id] == 'choose' or (fn_id and res.kinds[fn_id] == 'lemma') then
            return false
        end
    end
    for _, kid in ipairs(source_nodes.children(n)) do
        if not M.is_term(src, res, kid) then
            return false
        end
    end
    return true
end

--- Reports each name in the expression `id` that refers to a `local` of the innermost `generalize`
--- body and that the claim can't replace with its initializer: one that is assigned again, or whose
--- initializer isn't spec code.
--- @param st ResolveState
--- @param id NodeId the claim, or an expression in it or in an initializer it brings in
--- @mut st
--- @decrease id
local function claim_locals(st, id)
    local n = st.src.nodes[id]
    local decl = n.tag == 'Id' and st.out.decl[id] or nil
    local initializer = decl and st.generalize_initializer_of[decl]
    -- a local from outside this body stays a variable of the claim; they are the same in every instance
    if initializer ~= nil and st.generalize_depth_of[decl] == st.generalize_depth then
        -- the claim is assumed as a `forall` after the body, where a body local means nothing. so its
        -- initializer takes its place, which is wrong for a local assigned again with unrelated stuff.
        -- a lemma's result or a `choose` is only a havoc'd value of this one instance, with no term
        -- to put in its place
        if st.out.assigned[decl] or not M.is_term(st.src, st.out, initializer) then
            report(st, 'E-mode', id, { 'claim-local' })
        else
            claim_locals(st, initializer)
        end
    end
    for _, kid in ipairs(source_nodes.children(n)) do
        claim_locals(st, kid)
    end
end

--- Visits the function of a `generalize`, a call statement in proof code. Its body is proof code that
--- runs for arbitrary values of the parameters and ends in `assert(claim)`, and the code after it knows
--- the claim for every value. A `local` of the body that the claim names is replaced by its value there.
--- @param st ResolveState
--- @param call NodeId
--- @param id NodeId the Function
--- @param scope integer
--- @param unit NodeId
--- @mut st
--- @decrease id
local function visit_generalize(st, call, id, scope, unit)
    local fn = st.src.nodes[id] --[[@as SrcFunction]]
    st.out.kinds[id] = 'lemma'
    local block = st.src.nodes[fn.body] --[[@as SrcBlock]]
    local last = st.src.nodes[block.statements[#block.statements] or fn.body]
    local claim = nil
    if last.tag == 'Call' and #last.args >= 1 then
        local base, path = global_name(st, last.func, scope)
        claim = base == 'assert' and path == 'assert' and last.args[1] or nil
    end
    if fn.vararg then
        report(st, 'E-prelude-form', id, { 'quantifier-binders' })
        unit = 0
    elseif claim == nil and last.tag ~= 'Return' then
        -- a final `return` gets its own error, which names the claim
        report(st, 'E-mode', id, { 'generalize-claim' })
    end
    local mode, outer_fn, proof_loops = st.mode, st.fn, st.proof_loops
    -- a `return` or `break` would leave the body, which has to reach its claim
    st.mode, st.fn, st.proof_loops = 'proof', id, 0
    local s = open(st, scope)
    for _, p in ipairs(fn.params) do
        declare(st, p, (st.src.nodes[p] --[[@as SrcBinder]]).name, s, unit)
    end
    -- the parameters count as outside the body, so that it can't assign them
    st.generalize_depth = st.generalize_depth + 1
    visit(st, fn.body, s, unit)
    if claim ~= nil and unit ~= 0 then
        st.out.generalize_claims[call] = claim
        claim_locals(st, claim)
    end
    st.generalize_depth = st.generalize_depth - 1
    st.mode, st.fn, st.proof_loops = mode, outer_fn, proof_loops
end

--- Returns the lemma with a `---@post` and no `---@return` that the name `id` refers to in `scope`, or
--- nil.
--- @param st ResolveState
--- @param id NodeId
--- @param scope integer
--- @return NodeId|nil binder
local function lemma_named(st, id, scope)
    local n = st.src.nodes[id]
    local b = n.tag == 'Id' and lookup(st, scope, n.name, true) or nil
    local fn_id = b and st.out.functions[b]
    local fn = fn_id and st.src.nodes[fn_id] --[[@as SrcFunction]]
    local has_post = fn and arena.has_directive(st.src, fn, 'ClvPost')
    local has_return = fn and arena.has_directive(st.src, fn, 'ClvReturn')
    if has_post and not has_return and st.out.kinds[fn_id] == 'lemma' then
        return b
    end
    return nil
end

--- Returns the spec function that the name `id` refers to in `scope`, or nil.
--- @param st ResolveState
--- @param id NodeId
--- @param scope integer
--- @return NodeId|nil binder
local function spec_named(st, id, scope)
    local n = st.src.nodes[id]
    local b = n.tag == 'Id' and lookup(st, scope, n.name, true) or nil
    local fn_id = b and st.out.functions[b]
    if fn_id and st.out.kinds[fn_id] == 'spec' then
        return b
    end
    return nil
end

--- Returns the declaration that the name `id` refers to in `scope`, or nil when `id` is no name.
--- @param st ResolveState
--- @param id NodeId
--- @param scope integer
--- @return NodeId|nil
local function mut_named(st, id, scope)
    local n = st.src.nodes[id]
    return n.tag == 'Id' and lookup(st, scope, n.name, true) or nil
end

--- Returns the parameters of the function that the call `n` takes as its one argument: a function
--- literal, or a spec function by name. Returns nil for anything else.
--- @param st ResolveState
--- @param n SrcCall
--- @param scope integer
--- @return NodeId[]|nil
local function argument_params(st, n, scope)
    local arg = #n.args == 1 and st.src.nodes[n.args[1]] or nil
    if arg ~= nil and arg.tag == 'Function' then
        return arg.params
    end
    local b = arg ~= nil and spec_named(st, n.args[1], scope) or nil
    return b and (st.src.nodes[st.out.functions[b]] --[[@as SrcFunction]]).params or nil
end

--- Visits a call of a prelude function. Exec code can't call one. `forall` and `exists` take one
--- function, a literal or a spec function's name, `implies` two values and `trigger` one. `choose`
--- takes such a function of one parameter, and is the value of a `local` of one name in proof code,
--- which gets its value. `generalize` is a call statement in proof code, and takes a function literal
--- or a lemma's name.
--- @param st ResolveState
--- @param id NodeId
--- @param name PreludeName
--- @param scope integer
--- @param unit NodeId
--- @param is_statement boolean
--- @mut st
--- @decrease id
local function visit_prelude(st, id, name, scope, unit, is_statement)
    local n = st.src.nodes[id] --[[@as SrcCall]]
    local quantifier = name == 'forall' or name == 'exists' or name == 'choose'
    local placed = st.choose_place == id
    local proof = name == 'generalize'
    local lemma = proof and #n.args == 1 and lemma_named(st, n.args[1], scope) or nil
    if unit ~= 0 then
        local first = n.args[1] and st.src.nodes[n.args[1]]
        local params = argument_params(st, n, scope)
        local wrong = nil
        if name == 'old' and not st.old_place then
            wrong = { 'E-mode', 'old-place' }
        elseif name == 'old' and not (#n.args == 1 and st.out.mut[mut_named(st, n.args[1], scope) or 0]) then
            wrong = { 'E-prelude-form', 'old-args' }
        elseif st.mode == 'exec' and not st.in_clause then
            wrong = { 'E-mode', 'spec-call' }
        elseif proof and (not is_statement or st.mode ~= 'proof' or st.in_clause) then
            wrong = { 'E-mode', 'generalize-place' }
        elseif is_statement and not proof then
            wrong = { 'E-prelude-form', name == 'forall' and 'forall-statement' or 'prelude-statement' }
        elseif proof and not (#n.args == 1 and (first.tag == 'Function' or lemma ~= nil)) then
            wrong = { 'E-prelude-form', 'generalize-args' }
        elseif
            lemma ~= nil and #(st.src.nodes[st.out.functions[lemma]] --[[@as SrcFunction]]).params == 0
        then
            wrong = { 'E-prelude-form', 'quantifier-binders' }
        elseif name == 'choose' and (st.mode ~= 'proof' or st.in_clause or not placed) then
            wrong = { 'E-mode', 'choose-place' }
        elseif name == 'choose' and (params == nil or #params ~= 1 or first.vararg) then
            wrong = { 'E-prelude-form', 'choose-args' }
        elseif quantifier and lemma == nil and params == nil then
            wrong = { 'E-prelude-form', 'quantifier-args' }
        elseif (quantifier or proof) and params ~= nil and #params == 0 then
            -- a func of no parameters would give a quantifier over no variables
            wrong = { 'E-prelude-form', 'quantifier-binders' }
        elseif name == 'implies' and #n.args ~= 2 then
            wrong = { 'E-prelude-form', 'implies-args' }
        elseif name == 'trigger' and #n.args ~= 1 then
            wrong = { 'E-prelude-form', 'trigger-args' }
        elseif support.SEQ_FUNCTIONS[name] and #n.args ~= support.SEQ_FUNCTIONS[name] then
            -- the phrase of `Seq.push` is `seq-args-push`
            wrong = { 'E-prelude-form', 'seq-args-' .. name:sub(#'Seq.' + 1) }
        elseif support.STRING_FUNCTIONS[name] and #n.args ~= support.STRING_FUNCTIONS[name] then
            -- the phrase of `Str.sub` is `string-args-sub`
            wrong = { 'E-prelude-form', 'string-args-' .. name:sub(#'Str.' + 1) }
        end
        if wrong ~= nil then
            report(st, wrong[1], id, { wrong[2] })
            unit = 0
        else
            st.out.prelude[id] = name
            if lemma ~= nil then
                st.out.generalize_lemmas[id] = st.out.functions[lemma]
            end
        end
    end
    for _, a in ipairs(n.args) do
        if unit ~= 0 and (quantifier or proof) and st.src.nodes[a].tag == 'Id' then
            -- a spec function's or lemma's name, which is read only as the quantifier's body
            st.out.decl[a] = spec_named(st, a, scope) or lemma
        elseif unit ~= 0 and proof then
            visit_generalize(st, id, a, scope, unit)
        elseif unit ~= 0 and quantifier then
            visit_quantifier(st, a, scope, unit)
        else
            visit(st, a, scope, unit)
        end
    end
end

--- Visits a call. Marked code may call `assert` and `error` as statements, and verified and `---@unsafe`
--- local functions anywhere but in a contract. Ghost code and contracts call spec functions and lemmas.
--- @param st ResolveState
--- @param id NodeId
--- @param scope integer
--- @param unit NodeId
--- @param is_statement boolean
--- @mut st
--- @decrease id
local function visit_call(st, id, scope, unit, is_statement)
    local n = st.src.nodes[id] --[[@as SrcCall]]
    if n.method ~= nil then
        -- the callee depends on the receiver's type, which `types` reads
        if unit ~= 0 and st.in_clause then
            report(st, 'E-unsupported-feature', id, { 'call-in-contract' })
            unit = 0
        end
        for _, a in ipairs(support.call_args(n)) do
            visit(st, a, scope, unit)
        end
        return
    end
    local base, path = global_name(st, n.func, scope)
    if path ~= nil and support.PRELUDE[path] then
        visit_prelude(st, id, path --[[@as PreludeName]], scope, unit, is_statement)
        return
    end
    -- a call through a library alias calls the function it names
    local callee = st.src.nodes[n.func]
    local alias = unit ~= 0 and path == nil and callee.tag == 'Id' and lookup(st, scope, callee.name, true) or nil
    if alias ~= nil and st.alias_path[alias] ~= nil then
        path = st.alias_path[alias]
        base = path:match '^[^.]+'
        st.out.decl[n.func] = alias
        st.alias_calls[#st.alias_calls + 1] = { id = id, binder = alias }
    end
    -- `math.floor(a / b)` is an operation, so a contract and ghost code may use it too
    local quotient = path == support.FLOORDIV and support.floordiv_arg(st.src, n)
    if unit ~= 0 and quotient and not is_statement then
        local q = st.src.nodes[quotient] --[[@as SrcBinOp]]
        st.out.floordiv[id] = true
        visit(st, q.lhs, scope, unit)
        visit(st, q.rhs, scope, unit)
        return
    end
    -- a run has a built-in when the shipped specs declare it
    local builtin = path ~= nil and st.iface ~= nil and st.iface.builtins[path] and support.TABLE_FUNCTIONS[path]
    if unit ~= 0 and builtin and not st.in_clause then
        if st.mode ~= 'exec' then
            report(st, 'E-mode', id, { 'ghost-exec-call' })
            unit = 0
        elseif #n.args < builtin.min or #n.args > assert(builtin.max) then
            report(st, 'E-unsupported-feature', id, { 'call-args' })
        else
            st.out.table_calls[id] = path
        end
        for _, a in ipairs(n.args) do
            visit(st, a, scope, unit)
        end
        return
    end
    local string_builtin = path ~= nil and st.iface ~= nil and st.iface.builtins[path] and support.STRING_BUILTINS[path]
    if unit ~= 0 and string_builtin and not st.in_clause and not is_statement then
        if st.mode ~= 'exec' then
            report(st, 'E-mode', id, { 'ghost-exec-call' })
            unit = 0
        elseif #n.args < string_builtin.min or #n.args > (string_builtin.max or #n.args) then
            report(st, 'E-unsupported-feature', id, { 'call-args' })
        else
            st.out.string_calls[id] = path
        end
        for _, a in ipairs(n.args) do
            visit(st, a, scope, unit)
        end
        return
    end
    if unit ~= 0 and path == support.PRINT and st.iface ~= nil and st.iface.builtins[path] and not st.in_clause then
        if st.mode ~= 'exec' then
            report(st, 'E-mode', id, { 'ghost-exec-call' })
            unit = 0
        else
            st.out.prints[id] = true
        end
        for _, a in ipairs(n.args) do
            visit(st, a, scope, unit)
        end
        return
    end
    local declared = path ~= nil and st.iface and st.iface.functions[path]
    if unit ~= 0 and declared and not st.in_clause then
        local fn_id = support.declaration(st.src, declared, #n.args)
        if st.mode ~= 'exec' then
            -- a library or host function is exec code
            report(st, 'E-mode', id, { 'ghost-exec-call' })
            unit = 0
        elseif fn_id == nil then
            report(st, 'E-unsupported-feature', id, { 'call-args' })
        else
            st.out.library[id] = fn_id
        end
        for _, a in ipairs(n.args) do
            visit(st, a, scope, unit)
        end
        return
    end
    local marked = unit ~= 0
    local wrong, at = nil, id
    if unit ~= 0 and path == nil then
        local kind = callee_kind(st, n, scope)
        wrong = misplaced_call(st, kind)
        -- a ghost local that shadows a global is still a ghost name to exec code
        local ghost = wrong == nil and kind == nil and st.mode == 'exec' and ghost_base(st, n.func, scope)
        if ghost then
            wrong, at = 'ghost-name', ghost
        end
    elseif unit ~= 0 and st.in_clause then
        wrong = 'call-in-contract'
    end
    if wrong ~= nil then
        report(st, wrong == 'call-in-contract' and 'E-unsupported-feature' or 'E-mode', at, { wrong })
        unit = 0
    elseif unit ~= 0 then
        if path == nil then
            check_local_call(st, id, n, scope)
        elseif path == 'assume' and st.mode ~= 'proof' then
            -- `assume` doesn't exist at runtime
            report(st, 'E-mode', id, { 'assume-call' })
        elseif support.global_use(assert(base), path) == 'supported' and is_statement then
            check_builtin_args(st, id, n, path)
        elseif support.global_use(assert(base), path) == 'supported' then
            report(st, 'E-unsupported-feature', id, { 'call-value' })
        else
            report_global(st, n.func, assert(base), path)
        end
    end
    -- a global callee has nothing to resolve, and a local one is read only by calling it. a plain name
    -- resolves as marked code sees it, so that a call of a lemma or spec function finds its declaration
    if path == nil and callee.tag == 'Id' then
        st.out.decl[n.func] = lookup(st, scope, callee.name, marked)
    elseif path == nil then
        visit(st, n.func, scope, 0)
    end
    for _, a in ipairs(n.args) do
        visit(st, a, scope, unit)
    end
end

--- Visits an assignment. In marked code, its targets must be distinct locals, and in ghost code ghost
--- locals.
--- @param st ResolveState
--- @param id NodeId
--- @param scope integer
--- @param unit NodeId
--- @mut st
--- @decrease id
local function visit_set(st, id, scope, unit)
    local n = st.src.nodes[id] --[[@as SrcSet]]
    if unit ~= 0 and #n.targets ~= #n.values then
        report(st, 'E-unsupported-feature', id, { 'assign-values' })
    end
    for i, t in ipairs(n.targets) do
        local target = st.src.nodes[t]
        if target.tag == 'Id' and lookup(st, scope, target.name, unit ~= 0) == nil then
            if unit ~= 0 and support.PRELUDE[target.name] then
                report(st, 'E-prelude-form', t, { 'prelude-value' })
            elseif unit ~= 0 then
                report(st, 'E-banned-global', t, { target.name })
            end
        else
            visit(st, t, scope, unit)
        end
        -- a field is written through the local at its root, which the rules below are about
        local root = M.target_root(st.src, t)
        if unit ~= 0 and root == nil then
            report(st, 'E-unsupported-feature', t, { 'write-target' })
        end
        local decl = root and st.out.decl[root]
        if target.tag == 'Id' and decl ~= nil then
            st.out.assigned[decl] = true
        end
        if unit ~= 0 and target.tag == 'Id' and decl ~= nil and st.loop_vars[decl] then
            report(st, 'E-unsupported-feature', t, { 'loop-variable-write' })
        elseif unit ~= 0 and decl ~= nil and st.mode ~= 'exec' and not st.ghost[decl] then
            -- erased code that changed an exec local would change what the verified code means
            report(st, 'E-mode', t, { 'exec-write' })
        elseif unit ~= 0 and decl ~= nil and st.generalize_depth_of[decl] < st.generalize_depth then
            -- the claim is assumed for every value the parameters could start with, so the body
            -- can't change them, and instances have no order, so it can't change an outer local
            report(st, 'E-mode', t, { 'generalize-write' })
        end
        -- LuaJIT assigns right to left, and Lua leaves the order undefined
        local j = 1
        while unit ~= 0 and target.tag == 'Id' and decl ~= nil and j < i do
            if st.out.decl[n.targets[j]] == decl then
                report(st, 'E-unsupported-feature', t, { 'repeated-target' })
                break
            end
            j = j + 1
        end
    end
    -- `choose` may be the value of an assignment to one name, as of a `local` of one
    local outer = st.choose_place
    st.choose_place = (#n.values == 1 and #n.targets == 1) and n.values[1] or nil
    for _, v in ipairs(n.values) do
        visit(st, v, scope, unit)
    end
    st.choose_place = outer
end

--- Visits the statements of a list. A call among them is a statement call. In a spec function's body,
--- a statement other than `if`, `local` and `return` is reported and not visited.
--- @param st ResolveState
--- @param statements NodeId[]
--- @param scope integer
--- @param unit NodeId
--- @mut st
local function visit_statements(st, statements, scope, unit)
    for _, statement in ipairs(statements) do
        local tag = st.src.nodes[statement].tag
        if unit ~= 0 and st.mode == 'spec' and not support.SPEC_STATEMENTS[tag] then
            report(st, 'E-mode', statement, { 'spec-statement' })
        elseif tag == 'Call' then
            visit_call(st, statement, scope, unit, true)
        else
            visit(st, statement, scope, unit)
        end
    end
end

--- Visits a contract clause in spec code, where calls aren't allowed. `old` may be in a `---@post` and a
--- loop invariant.
--- @param st ResolveState
--- @param cond NodeId
--- @param scope integer
--- @param unit NodeId
--- @param old boolean whether `old` may be in it
--- @mut st
local function visit_clause(st, cond, scope, unit, old)
    st.in_clause, st.old_place = true, old
    visit(st, cond, scope, unit)
    st.in_clause, st.old_place = false, false
end

--- Records the spec function that a `---@reveal_with_fuel` names, as seen from `scope`. A function or
--- region gives each spec function its fuel once, and `revealed` holds those it already has.
--- @param st ResolveState
--- @param d NodeId the ClvRevealWithFuel
--- @param scope integer
--- @param revealed table<NodeId, boolean>
--- @mut st, revealed
local function visit_fuel(st, d, scope, revealed)
    local dn = st.src.nodes[d] --[[@as SrcClvRevealWithFuel]]
    local b = lookup(st, scope, dn.name, true)
    local fn_id = b and st.out.functions[b]
    if not (fn_id and st.out.kinds[fn_id] == 'spec') then
        report(st, 'E-misplaced-directive', d, { 'fuel-not-spec' })
    elseif revealed[fn_id] then
        report(st, 'E-misplaced-directive', d, { 'repeated-fuel' })
    else
        st.out.fuel[d] = fn_id
        revealed[fn_id] = true
    end
end

--- Checks a function's directives and resolves its contract. A `---@param` must name a parameter once, a
--- `---@return` declares the name that `---@post` calls the value by, and a clause sees the parameters,
--- plus the value in a `---@post`. A measure sees what a `---@pre` sees. A spec function and a lemma
--- take fewer directives than an exec function.
--- @param st ResolveState
--- @param id NodeId the Function
--- @param scope integer the scope of the parameters
--- @mut st
local function visit_function_directives(st, id, scope)
    local fn = st.src.nodes[id] --[[@as SrcFunction]]
    local kind = st.out.kinds[id]
    local allowed = st.meta_kind and support.META_DIRECTIVES or support.FUNCTION_DIRECTIVES
    if kind == 'spec' then
        allowed = support.SPEC_DIRECTIVES
    elseif kind == 'lemma' then
        allowed = support.LEMMA_DIRECTIVES
    end
    local params = {}
    for _, p in ipairs(fn.params) do
        params[
            (st.src.nodes[p] --[[@as SrcBinder]]).name
        ] = true
    end
    local typed, returns, clauses = {}, {}, {}
    --- @type table<string, NodeId>
    local muts = {} -- parameter name -> its first `---@mut`
    --- @type table<string, NodeId>
    local moves = {} -- parameter name -> its first `---@move`
    --- @type NodeId[]
    local frozens = {}
    local unsafe = arena.has_directive(st.src, fn, 'ClvUnsafe')
    if st.meta_kind == 'extern' and not arena.has_directive(st.src, fn, 'ClvExtern') then
        report(st, 'E-misplaced-directive', id, { 'missing-extern' })
    end
    local measures = {}
    local revealed = {}
    for _, d in ipairs(fn.directives) do
        local dn = st.src.nodes[d]
        if kind ~= 'exec' and not allowed[dn.tag] then
            report(st, 'E-misplaced-directive', d, { kind .. '-directive' })
        elseif support.TRUST_FLAGS[dn.tag] and not st.meta_kind then
            -- the flags describe trusted code, so they sit only on an `---@unsafe` function here
            if not unsafe then
                report(st, 'E-misplaced-directive', d, { 'untrusted-flag' })
            end
        elseif not allowed[dn.tag] then
            report(st, 'E-unsupported-directive', d, { support.DIRECTIVE_TAGS[dn.tag] })
        elseif dn.tag == 'ClvRevealWithFuel' then
            visit_fuel(st, d, scope, revealed)
        elseif dn.tag == 'ClvProofBy' and dn.theory ~= 'nonlinear_arith' then
            report(st, 'E-unsupported-directive', d, { ('proof_by %s'):format(dn.theory) })
        elseif dn.tag == 'ClvParam' and not params[dn.name] then
            report(st, 'E-misplaced-directive', d, { 'no-such-param' })
        elseif dn.tag == 'ClvParam' and typed[dn.name] then
            report(st, 'E-misplaced-directive', d, { 'repeated-param' }, { typed[dn.name] })
        elseif dn.tag == 'ClvParam' then
            typed[dn.name] = d
        elseif dn.tag == 'ClvMut' or dn.tag == 'ClvMove' then
            local seen = dn.tag == 'ClvMut' and muts or moves
            for _, name in ipairs(dn.names) do
                if not params[name] then
                    report(st, 'E-misplaced-directive', d, { 'no-such-param' })
                elseif seen[name] then
                    report(st, 'E-misplaced-directive', d, { dn.tag == 'ClvMut' and 'repeated-mut' or 'repeated-move' }, { seen[name] })
                else
                    seen[name] = d
                end
            end
        elseif dn.tag == 'ClvFrozen' then
            frozens[#frozens + 1] = d
        elseif dn.tag == 'ClvReturn' then
            returns[#returns + 1] = d
        elseif dn.tag == 'ClvPre' or dn.tag == 'ClvPost' then
            clauses[#clauses + 1] = d
        elseif dn.tag == 'ClvDecrease' and unsafe then
            report(st, 'E-misplaced-directive', d, { 'unsafe-decrease' })
        elseif dn.tag == 'ClvDecrease' and #measures > 0 then
            report(st, 'E-misplaced-directive', d, { 'repeated-decrease' })
        elseif dn.tag == 'ClvDecrease' then
            measures = dn.measures
        elseif dn.tag == 'ClvUnsafe' and arena.has_directive(st.src, fn, 'ClvMarker') then
            report(st, 'E-misplaced-directive', d, { 'marked-unsafe' })
        end
    end
    if #returns > 1 then
        report(st, 'E-unsupported-feature', returns[2], { 'multiple-returns' })
    end
    local post_scope = open(st, scope)
    local r = returns[1]
    --- @type string|nil
    local value_name = nil
    if r ~= nil then
        value_name = (st.src.nodes[r] --[[@as SrcClvReturn]]).name or 'result'
        if params[value_name] then
            report(st, 'E-misplaced-directive', r, { 'return-name-clash' })
        end
        declare(st, r, value_name, post_scope, id)
    end
    --- @type table<string, NodeId>
    local frozen = {} -- parameter or value name -> its first `---@frozen`
    for _, d in ipairs(frozens) do
        local names = (st.src.nodes[d] --[[@as SrcClvFrozen]]).names
        if #names == 0 then
            report(st, 'E-misplaced-directive', d, { 'frozen-unnamed' })
        end
        for _, name in ipairs(names) do
            if not params[name] and name ~= value_name then
                report(st, 'E-misplaced-directive', d, { 'no-such-frozen' })
            elseif frozen[name] then
                report(st, 'E-misplaced-directive', d, { 'repeated-frozen' }, { frozen[name] })
            else
                frozen[name] = d
            end
        end
    end
    if r ~= nil and frozen[value_name] then
        st.out.frozen[r] = true
    end
    for _, p in ipairs(fn.params) do
        local name = (st.src.nodes[p] --[[@as SrcBinder]]).name
        if muts[name] and moves[name] then
            report(st, 'E-misplaced-directive', moves[name], { 'mut-move' }, { muts[name] })
        elseif muts[name] and frozen[name] then
            report(st, 'E-misplaced-directive', frozen[name], { 'mut-frozen' }, { muts[name] })
        elseif moves[name] and frozen[name] then
            report(st, 'E-misplaced-directive', frozen[name], { 'move-frozen' }, { moves[name] })
        elseif muts[name] then
            st.out.mut[p] = true
        elseif moves[name] then
            st.out.move[p] = true
        elseif frozen[name] then
            st.out.frozen[p] = true
        end
    end
    for _, d in ipairs(clauses) do
        local clause = st.src.nodes[d] --[[@as SrcClvPre|SrcClvPost]]
        local post = clause.tag == 'ClvPost'
        visit_clause(st, clause.cond, post and post_scope or scope, id, post)
    end
    for _, m in ipairs(measures) do
        visit_clause(st, m, scope, id, false)
    end
end

--- Checks the `---@frozen` above a `local`.
--- @param st ResolveState
--- @param n SrcLocal
--- @mut st
local function visit_local_directives(st, n)
    --- @type NodeId|nil
    local first = nil
    for _, d in ipairs(n.directives) do
        local dn = st.src.nodes[d]
        if dn.tag ~= 'ClvFrozen' then -- luacheck: ignore 542
            -- a `---@type`, which `types` reads
        elseif #dn.names > 0 then
            report(st, 'E-misplaced-directive', d, { 'frozen-local-name' })
        elseif first ~= nil then
            report(st, 'E-misplaced-directive', d, { 'repeated-frozen' }, { first })
        else
            first = d
            for _, b in ipairs(n.names) do
                st.out.frozen[b] = true
            end
        end
    end
end

--- Resolves the directives above a region's `begin` in `scope`, which holds what is declared above
--- the region.
--- @param st ResolveState
--- @param region SrcClvRegion
--- @param scope integer
--- @mut st
local function visit_region_directives(st, region, scope)
    local revealed = {}
    for _, d in ipairs(region.directives) do
        local dn = st.src.nodes[d] --[[@as SrcClvProofBy|SrcClvRevealWithFuel]]
        if dn.tag == 'ClvRevealWithFuel' then
            visit_fuel(st, d, scope, revealed)
        elseif dn.theory ~= 'nonlinear_arith' then
            report(st, 'E-unsupported-directive', d, { ('proof_by %s'):format(dn.theory) })
        end
    end
end

--- Resolves a loop's directives in `scope`. A loop has at most one measure.
--- @param st ResolveState
--- @param loop SrcWhile|SrcRepeat|SrcFornum|SrcForin
--- @param scope integer
--- @param unit NodeId
--- @mut st
local function visit_loop_directives(st, loop, scope, unit)
    local measured = false
    for _, d in ipairs(loop.directives) do
        local dn = st.src.nodes[d]
        if unit ~= 0 and not support.LOOP_DIRECTIVES[dn.tag] then
            report(st, 'E-unsupported-directive', d, { support.DIRECTIVE_TAGS[dn.tag] })
        elseif dn.tag == 'ClvInvariant' then
            visit_clause(st, dn.cond, scope, unit, true)
        elseif dn.tag == 'ClvDecrease' then
            if unit ~= 0 and measured then
                report(st, 'E-misplaced-directive', d, { 'repeated-decrease' })
            end
            measured = true
            for _, m in ipairs(dn.measures) do
                visit_clause(st, m, scope, unit, false)
            end
        end
    end
end

--- Visits a function. In marked code, or when it is `---@unsafe`, the function is a unit root for its
--- contract. Its body is marked code unless it is `---@unsafe`: exec code, or for a spec function spec
--- code and for a lemma proof code.
--- @param st ResolveState
--- @param id NodeId
--- @param scope integer
--- @param unit NodeId 0 when the function is unmarked code or has been reported
--- @param binder NodeId|nil the Binder of the `local function` that defines it
--- @mut st
--- @decrease id
local function visit_function(st, id, scope, unit, binder)
    local fn = st.src.nodes[id] --[[@as SrcFunction]]
    if st.out.kinds[id] == nil then
        -- only a top-level definition has a kind yet, and accepted quantifier and `generalize`
        -- literals never come here. any other function is exec code, and marked code rejects it anyway
        st.out.kinds[id] = 'exec'
    end
    local kind = st.out.kinds[id]
    local unsafe = arena.has_directive(st.src, fn, 'ClvUnsafe')
    -- a function in a `---@meta` file is a contract with no body to verify, like an `---@unsafe` one
    local root = (unit ~= 0 or unsafe or st.meta_functions[id]) and id or 0
    local outer_fn, outer_mode = st.fn, st.mode
    local outer_proof_loops = st.proof_loops
    st.mode = kind == 'spec' and 'spec' or (kind == 'lemma' and 'proof' or 'exec')
    local s = open(st, scope)
    for _, p in ipairs(fn.params) do
        local name = (st.src.nodes[p] --[[@as SrcBinder]]).name
        declare(st, p, name, s, root)
    end
    if root ~= 0 then
        visit_function_directives(st, id, s)
    end
    local body_unit = (unit ~= 0 and not unsafe) and id or 0
    st.verified[id] = body_unit ~= 0
    if kind == 'spec' and body_unit ~= 0 and not always_returns(st.src, fn.body) then
        report(st, 'E-mode', id, { 'spec-missing-return' })
    end
    st.fn, st.proof_loops = binder, nil
    visit(st, fn.body, s, body_unit)
    st.fn, st.mode = outer_fn, outer_mode
    st.proof_loops = outer_proof_loops
end

--- Counts a loop that the code being visited enters (`step` 1) or leaves (`step` -1) when it is
--- inside proof code in exec code.
--- @param st ResolveState
--- @param step integer
--- @mut st
local function count_loop(st, step)
    if st.proof_loops ~= nil then
        st.proof_loops = st.proof_loops + step
    end
end

--- Visits the top-level statements of a `--[[@spec` or `--[[@lemma` block, which declare into the
--- enclosing scope. Each must define a function or forward-declare one that the block defines.
--- @param st ResolveState
--- @param id NodeId
--- @param n SrcClvSpec|SrcClvLemma
--- @param scope integer
--- @mut st
--- @decrease id
local function visit_block(st, id, n, scope)
    local mode = st.mode
    st.mode = n.tag == 'ClvSpec' and 'spec' or 'proof'
    for _, s in ipairs(n.statements) do
        local sn = st.src.nodes[s]
        local declares = (sn.tag == 'Local' and #sn.values == 0 and st.forward[s]) or st.out.defined[s] ~= nil
        if not declares then
            report(st, 'E-mode', s, { 'block-statement' })
        else
            visit(st, s, scope, id)
        end
    end
    st.mode = mode
end

--- Visits proof code, ghost state or an `---@assert` or `---@assume` line. A `--[[@proof` block is a
--- scope, and ghost state declares into the enclosing one. In exec code, a `return` and a `break` that leaves a
--- loop around it would change the path that the proof takes but not the one LuaJIT takes.
--- @param st ResolveState
--- @param n SrcClvProof|SrcClvGhost|SrcClvAssert|SrcClvAssume
--- @param scope integer
--- @param unit NodeId
--- @mut st
local function visit_ghost(st, n, scope, unit)
    local mode, proof_loops = st.mode, st.proof_loops
    if mode == 'exec' then
        st.proof_loops = 0
    end
    st.mode = 'proof'
    if n.tag == 'ClvProof' then
        local s = open(st, scope)
        -- a `---@proof` line holds only lemma calls and `generalize`s
        for _, statement in ipairs(n.statements) do
            local sn = st.src.nodes[statement] --[[@as SrcCall]]
            local lemma = sn.tag == 'Call' and callee_kind(st, sn, s) == 'lemma'
            local generalize = sn.tag == 'Call' and select(2, global_name(st, sn.func, s)) == 'generalize'
            if not n.block and not (lemma or generalize) then
                report(st, 'E-mode', statement, { 'proof-line' })
            end
        end
        visit_statements(st, n.statements, s, unit)
    elseif n.tag == 'ClvGhost' then
        for _, statement in ipairs(n.statements) do
            local tag = st.src.nodes[statement].tag
            if tag ~= 'Local' and tag ~= 'Set' then
                report(st, 'E-mode', statement, { 'ghost-statement' })
            end
        end
        visit_statements(st, n.statements, scope, unit)
    else
        visit(st, n.cond, scope, unit)
    end
    st.mode, st.proof_loops = mode, proof_loops
end

--- Visits a node with `scope` as its scope. `unit` is the root of the unit whose rules apply to the
--- node: its ClvRegion, or the marked Function it is in. It is 0 when the node is unmarked code or
--- inside a construct that has already been reported.
--- @param st ResolveState
--- @param id NodeId
--- @param scope integer
--- @param unit NodeId
--- @mut st
--- @decrease id
function visit(st, id, scope, unit)
    local n = st.src.nodes[id]
    local tag = n.tag
    if tag == 'ClvClass' then
        -- a class names types, which `types` resolves
        return
    end
    if
        unit == 0
        and n.tag == 'Function'
        and arena.has_directive(st.src, n --[[@as SrcFunction]], 'ClvMarker')
    then
        unit = id
    end
    -- what marked code may use
    if unit ~= 0 then
        local base, path = nil, nil
        if tag == 'Index' then
            base, path = global_name(st, id, scope)
        end
        if path ~= nil then
            report_global(st, id, assert(base), path)
            return
        elseif support.BANNED_KINDS[tag] then
            report(st, 'E-banned-goto', id, {})
            unit = 0
        elseif not support.KINDS[tag] then
            report(st, 'E-unsupported-feature', id, { tag })
            unit = 0
        elseif n.tag == 'BinOp' and not support.BINOPS[n.op] then
            report(st, 'E-unsupported-feature', id, { n.op })
            unit = 0
        elseif n.tag == 'UnOp' and not support.UNOPS[n.op] then
            report(st, 'E-unsupported-feature', id, { n.op })
            unit = 0
        elseif
            n.tag == 'Table'
            and st.in_clause
            and M.keyed(st.src, n --[[@as SrcTable]])
        then
            report(st, 'E-unsupported-feature', id, { 'clause-table' })
            unit = 0
        elseif n.tag == 'Local' and #n.values ~= #n.names and not st.forward[id] and not M.valueless(st, n) then
            report(st, 'E-unsupported-feature', id, { 'local-values' })
        elseif n.tag == 'Function' and not st.top_functions[id] and st.mode ~= 'exec' then
            report(st, 'E-mode', id, { 'ghost-function' })
            unit = 0
        elseif n.tag == 'Function' and not st.top_functions[id] then
            report(st, 'E-unsupported-feature', id, { 'function-value' })
            unit = 0
        elseif n.tag == 'Return' and st.proof_loops ~= nil and st.generalize_depth > 0 then
            report(st, 'E-mode', id, { 'generalize-return' })
            unit = 0
        elseif n.tag == 'Return' and st.proof_loops ~= nil then
            report(st, 'E-mode', id, { 'ghost-return' })
            unit = 0
        elseif n.tag == 'Break' and st.proof_loops == 0 then
            report(st, 'E-mode', id, { 'ghost-break' })
        elseif n.tag == 'Return' and st.fn == nil then
            report(st, 'E-unsupported-feature', id, { 'return-outside-function' })
            unit = 0
        elseif n.tag == 'Return' and #n.values > 1 then
            report(st, 'E-unsupported-feature', id, { 'multiple-returns' })
            unit = 0
        elseif n.tag == 'Forin' and M.ipairs_source(st, n, scope) == nil then
            report(st, 'E-unsupported-feature', id, { 'Forin' })
            unit = 0
        end
    end

    local child_scope = scope
    local child_unit = unit
    if n.tag == 'Local' and unit == 0 and st.top_statements[id] then
        record_aliases(st, n --[[@as SrcLocal]], scope)
    end
    if n.tag == 'Block' then
        child_scope = open(st, scope)
    elseif n.tag == 'ClvRegion' then
        child_unit = id
        visit_region_directives(st, n, scope)
    elseif n.tag == 'ClvSpec' or n.tag == 'ClvLemma' then
        visit_block(st, id, n, scope)
        return
    elseif n.tag == 'ClvProof' or n.tag == 'ClvGhost' or n.tag == 'ClvAssert' or n.tag == 'ClvAssume' then
        visit_ghost(st, n, scope, unit)
        return
    elseif n.tag == 'Binder' then
        declare(st, id, n.name, scope, unit)
    elseif n.tag == 'Id' then
        use(st, id, scope, unit)
    elseif n.tag == 'Call' then
        visit_call(st, id, scope, unit, false)
        return
    elseif n.tag == 'Set' and st.out.defined[id] ~= nil then
        -- the definition of a forward-declared function, which is no assignment that marked code sees
        st.out.decl[n.targets[1]] = st.out.defined[id]
        visit(st, n.values[1], scope, unit)
        return
    elseif n.tag == 'Set' then
        visit_set(st, id, scope, unit)
        return
    elseif n.tag == 'Function' then
        visit_function(st, id, scope, unit, st.binder_of[id])
        return
    elseif n.tag == 'Local' then
        visit_local_directives(st, n)
        -- a value can't see the names, and `choose` may be the value of a single one
        local outer = st.choose_place
        st.choose_place = (#n.values == 1 and #n.names == 1) and n.values[1] or nil
        for _, v in ipairs(n.values) do
            visit(st, v, scope, unit)
        end
        st.choose_place = outer
        for i, b in ipairs(n.names) do
            visit(st, b, scope, unit)
            if st.generalize_depth > 0 then
                st.generalize_initializer_of[b] = n.values[i]
            end
        end
        return
    elseif n.tag == 'LocalFunction' then
        -- the function can see its own name
        visit(st, n.binder, scope, unit)
        st.out.functions[n.binder] = n.func
        st.binder_of[n.func] = n.binder
        visit(st, n.func, scope, unit)
        return
    elseif n.tag == 'While' then
        visit_loop_directives(st, n, scope, unit)
        visit(st, n.cond, scope, unit)
        count_loop(st, 1)
        visit(st, n.body, scope, unit)
        count_loop(st, -1)
        return
    elseif n.tag == 'Repeat' then
        -- the directives see only what is outside the loop, and the condition sees the body's locals
        visit_loop_directives(st, n, scope, unit)
        local body = st.src.nodes[n.body] --[[@as SrcBlock]]
        local s = open(st, scope)
        count_loop(st, 1)
        visit_statements(st, body.statements, s, unit)
        count_loop(st, -1)
        visit(st, n.cond, s, unit)
        return
    elseif n.tag == 'Forin' then
        -- the iterators don't see the loop variables, and the directives do
        local source = M.ipairs_source(st, n, scope)
        if unit ~= 0 then
            st.out.ipairs[id] = assert(source)
            visit(st, source, scope, unit)
        else
            for _, it in ipairs(n.iters) do
                visit(st, it, scope, unit)
            end
        end
        local s = open(st, scope)
        for _, b in ipairs(n.names) do
            visit(st, b, s, unit)
            st.loop_vars[b] = true
        end
        visit_loop_directives(st, n, s, unit)
        count_loop(st, 1)
        visit(st, n.body, s, unit)
        count_loop(st, -1)
        return
    elseif n.tag == 'Fornum' then
        -- the bounds don't see the loop variable (e.g. for i=i,i), and the directives do
        visit(st, n.start, scope, unit)
        visit(st, n.limit, scope, unit)
        if n.step ~= nil then
            visit(st, n.step, scope, unit)
        end
        local s = open(st, scope)
        visit(st, n.var, s, unit)
        st.loop_vars[n.var] = true
        visit_loop_directives(st, n, s, unit)
        count_loop(st, 1)
        visit(st, n.body, s, unit)
        count_loop(st, -1)
        return
    end

    if n.tag == 'Block' or n.tag == 'ClvRegion' then
        visit_statements(st, n.statements, child_scope, child_unit)
        return
    end
    for _, kid in ipairs(source_nodes.children(n)) do
        visit(st, kid, child_scope, child_unit)
    end
end

--- Returns whether a table constructor gives a field a key, as a class's constructor does, rather than
--- listing a Seq's elements.
--- @param src SrcArena
--- @param n SrcTable
--- @return boolean
function M.keyed(src, n)
    for _, f in ipairs(n.fields) do
        local field = src.nodes[f] --[[@as SrcTableField]]
        if field.key ~= nil then
            return true
        end
    end
    return false
end

--- Returns `t` when a generic `for` loop has the form `for i, v in ipairs(t)`, with one or two names and
--- the global `ipairs`, and nil otherwise.
--- @param st ResolveState
--- @param n SrcForin
--- @param scope integer
--- @return NodeId|nil
function M.ipairs_source(st, n, scope)
    local call = #n.iters == 1 and st.src.nodes[n.iters[1]] or nil
    if call == nil or call.tag ~= 'Call' or call.method ~= nil or #call.args ~= 1 or #n.names > 2 then
        return nil
    end
    local _, path = global_name(st, call.func, scope)
    return path == 'ipairs' and call.args[1] or nil
end

--- Returns the Id at the root of an assignment target: the target itself, or `p` in `p.a.b`. Returns nil
--- when the target's table is not local or field of one, as in `f().x`.
--- @param src SrcArena
--- @param id NodeId an Id or Index
--- @return NodeId|nil
function M.target_root(src, id)
    local n = src.nodes[id]
    while n.tag == 'Index' do
        id = n.obj
        n = src.nodes[id]
    end
    return n.tag == 'Id' and id or nil
end

--- Returns whether a `local` declares locals without values, which code must assign before it reads
--- them, and no function that it defines below. Spec code has no such locals, since each `local` there
--- names a value. The assignment pass checks the reads.
--- @param st ResolveState
--- @param n SrcLocal
--- @return boolean
function M.valueless(st, n)
    if #n.values > 0 or st.mode == 'spec' then
        return false
    end
    for _, b in ipairs(n.names) do
        if st.out.functions[b] ~= nil then
            return false
        end
    end
    return true
end

--- Returns the top-level statements of a file: those of the root Block and of its regions.
--- @param src SrcArena
--- @param root NodeId
--- @return NodeId[]
local function top_level(src, root)
    local out = {}
    local block = src.nodes[root] --[[@as SrcBlock]]
    for _, id in ipairs(block.statements) do
        local n = src.nodes[id]
        if n.tag == 'ClvRegion' then
            for _, s in ipairs(n.statements) do
                out[#out + 1] = s
            end
        else
            out[#out + 1] = id
        end
    end
    return out
end

--- Finds the top-level function definitions. Besides `local function f`, mutual recursion needs a
--- function declared by a top-level `local g` without values and defined by the first top-level
--- `function g(…)` or `g = function(…)` that assigns that local. Its definition is gapped when code
--- that may run sits between the two: anything but a function definition, a `local` without values or
--- ghost code. That code could call a function that calls `g` while `g` is still nil.
--- @param st ResolveState
--- @param statements NodeId[] the top-level statements, or those of a spec or lemma block
--- @param kind FunctionKind the kind of the functions they define
--- @mut st
local function find_definitions(st, statements, kind)
    local src = st.src
    --- @type table<string, NodeId>
    local latest = {} -- name -> the Binder of its latest top-level declaration
    --- @type table<NodeId, integer>
    local declared_at = {} -- the position of the `local` without values that declares a Binder
    for i, id in ipairs(statements) do
        local n = src.nodes[id]
        if n.tag == 'LocalFunction' then
            local name = (src.nodes[n.binder] --[[@as SrcBinder]]).name
            latest[name] = n.binder
            st.out.defined[id] = n.binder
            st.top_functions[n.func] = true
            st.out.kinds[n.func] = kind
        elseif n.tag == 'Local' then
            for _, b in ipairs(n.names) do
                local name = (src.nodes[b] --[[@as SrcBinder]]).name
                latest[name] = b
                if #n.values == 0 then
                    declared_at[b] = i
                end
            end
        elseif n.tag == 'Set' and #n.targets == 1 and #n.values == 1 and src.nodes[n.values[1]].tag == 'Function' then
            local target = src.nodes[n.targets[1]]
            local b = target.tag == 'Id' and latest[target.name] or nil
            if b ~= nil and declared_at[b] ~= nil and st.out.functions[b] == nil then
                st.out.functions[b] = n.values[1]
                st.out.defined[id] = b
                st.binder_of[n.values[1]] = b
                st.top_functions[n.values[1]] = true
                st.out.kinds[n.values[1]] = kind
                -- the window may hold only what runs no code: function definitions and `local`s without
                -- values. it's a syntactic rule, so a constant or a call that can't reach `g` is
                -- rejected too. telling those apart would need the callees that `types` finds
                for k = declared_at[b] + 1, i - 1 do
                    local between = src.nodes[statements[k]]
                    local declares = support.GHOST_CODE[between.tag] or between.tag == 'ClvClass'
                    local runs = not (declares or (between.tag == 'Local' and #between.values == 0))
                    if st.out.defined[statements[k]] == nil and runs then
                        st.gapped[b] = true
                    end
                end
            end
        elseif n.tag == 'ClvSpec' or n.tag == 'ClvLemma' then
            -- a block's forward declarations pair up only within it
            find_definitions(st, n.statements, n.tag == 'ClvSpec' and 'spec' or 'lemma')
        end
    end
    for _, id in ipairs(statements) do
        local n = src.nodes[id]
        if n.tag == 'Local' and #n.values == 0 then
            local all = true
            for _, b in ipairs(n.names) do
                all = all and st.out.functions[b] ~= nil
            end
            st.forward[id] = all
        end
    end
end

--- Returns an empty Resolution.
--- @return Resolution
local function new_resolution()
    return {
        decl = {},
        names = {},
        functions = {},
        defined = {},
        outer_reads = {},
        assigned = {},
        mut = {},
        move = {},
        frozen = {},
        kinds = {},
        fuel = {},
        library = {},
        floordiv = {},
        table_calls = {},
        string_calls = {},
        prints = {},
        ipairs = {},
        prelude = {},
        generalize_claims = {},
        generalize_lemmas = {},
    }
end

--- Makes the state for resolving one file into `out`.
--- @param src SrcArena
--- @param iface Interface|nil
--- @param meta_kind MetaKind|nil
--- @param out Resolution
--- @return ResolveState
local function new_state(src, iface, meta_kind, out)
    return {
        src = src,
        out = out,
        diags = {},
        scope_parent = {},
        scope_names = {},
        unit_of = {},
        binders = 0,
        top_functions = {},
        binder_of = {},
        forward = {},
        gapped = {},
        verified = {},
        loop_vars = {},
        fn = nil,
        in_clause = false,
        old_place = false,
        mode = 'exec',
        ghost = {},
        proof_loops = nil,
        choose_place = nil,
        generalize_depth = 0,
        generalize_depth_of = {},
        generalize_initializer_of = {},
        calls = {},
        iface = iface,
        meta_kind = meta_kind,
        meta_functions = {},
        top_statements = {},
        alias_path = {},
        alias_calls = {},
    }
end

--- Resolves the `---@meta` files of a run: the parameters and contracts of `fns`, the functions they
--- declare.
--- @param src SrcArena
--- @param metas MetaRoot[]
--- @param fns NodeId[] the Function nodes
--- @return Resolution res
--- @return Diag[] diags
function M.meta(src, metas, fns)
    local out = new_resolution()
    local declared = {}
    for _, fn in ipairs(fns) do
        declared[fn] = true
    end
    local diags = {}
    for _, m in ipairs(metas) do
        local st = new_state(src, nil, m.kind, out)
        st.meta_functions = declared
        visit(st, m.root, 0, 0)
        for _, d in ipairs(st.diags) do
            diags[#diags + 1] = d
        end
    end
    return out, diags
end

--- Resolves a parsed file. The names that the run's `---@meta` files declare are callable from its
--- marked code.
--- @param src SrcArena
--- @param root NodeId
--- @param iface Interface|nil
--- @return Resolution res
--- @return Diag[] diags
function M.run(src, root, iface)
    local st = new_state(src, iface, nil, new_resolution())
    -- the run's resolution covers the `---@meta` files too, since a call lowers its callee's contract
    if iface ~= nil then
        for id = 1, #src.nodes do
            st.out.decl[id] = iface.res.decl[id]
            st.out.names[id] = iface.res.names[id]
            st.out.mut[id] = iface.res.mut[id]
            st.out.frozen[id] = iface.res.frozen[id]
            st.out.prelude[id] = iface.res.prelude[id]
        end
    end

    local top = src.nodes[root] --[[@as SrcBlock]]
    for _, id in ipairs(top.statements) do
        st.top_statements[id] = true
    end
    local statements = top_level(src, root)
    find_definitions(st, statements, 'exec')
    visit(st, root, 0, 0)
    for _, c in ipairs(st.calls) do
        local fn_id = st.out.functions[c.binder]
        local fn = src.nodes[fn_id] --[[@as SrcFunction]]
        if not (st.verified[fn_id] or arena.has_directive(src, fn, 'ClvUnsafe')) then
            report(st, 'E-unsupported-feature', c.id, { 'unmarked-callee' })
        -- unmarked code can't swap out a function that verified code relies on
        elseif st.out.assigned[c.binder] then
            report(st, 'E-unsupported-feature', c.id, { 'reassigned-function' })
        elseif st.gapped[c.binder] then
            report(st, 'E-unsupported-feature', c.id, { 'forward-gap' })
        end
    end
    for _, c in ipairs(st.alias_calls) do
        if st.out.assigned[c.binder] then
            report(st, 'E-unsupported-feature', c.id, { 'reassigned-alias' })
        end
    end
    return st.out, st.diags
end

return M
