-- Lowers source expressions to pure core terms. The checks and calls an expression needs are hoisted,
-- in evaluation order, into the statement list before it. Contract clauses and ghost code never run,
-- so their arithmetic is exact and gets no range or divisor checks. A ghost value passed to a
-- parameter is still checked against the parameter's type. A call of a spec function lowers to its
-- FunDecl applied to the fuel and the arguments, and a quantifier to a Forall or Exists whose body is
-- spec code.

local arena = require 'clavius.ir.arena'
local builder = require 'clavius.elaborate.builder'
local coretypes = require 'clavius.coretypes'
local support = require 'clavius.ir.support'
local typetab = require 'clavius.ir.typetab'

local M = {}

-- the core operator of each source operator other than `and` and `or`
--- @type table<string, '+' | '-' | '*' | '<' | '<=' | '>' | '>=' | '==' | '!='>
local OPS = { add = '+', sub = '-', mul = '*', lt = '<', le = '<=', gt = '>', ge = '>=', eq = '==', ne = '!=' }

--- Returns the decimal digits of an int53 literal.
--- @param text string a decimal or hexadecimal integer
--- @return string
function M.int_text(text)
    return ('%.0f'):format(assert(tonumber(text)))
end

--- Lowers `lhs and rhs`, `lhs or rhs` or `implies(lhs, rhs)`. The right operand's checks run only when
--- it decides the value, so when it has any, the result goes through a temporary set in a Branch.
--- @param b Builder
--- @param id NodeId
--- @param op 'and' | 'or' | '=>'
--- @param lhs NodeId
--- @param rhs NodeId
--- @param out NodeId[]
--- @mut b, out
--- @decrease id
--- @return NodeId term
local function short_circuit(b, id, op, lhs, rhs, out)
    -- lhs always runs so it is lowered into current statement list
    local l = M.lower(b, lhs, out)
    local rhs_statements = {}
    local r = M.lower(b, rhs, rhs_statements)
    -- if rhs produced no checks, then core term is pure, evaluating it in every case is harmless
    if #rhs_statements == 0 then
        return builder.add(b, { tag = 'BinOp', op = op, lhs = l, rhs = r }, id)
    end

    -- in the case where rhs runs, rhs has checks, and t = rhs
    -- else, t = false for `and`, and true for `or` and `=>`
    local t = builder.temp(b, 'bool', id)
    builder.emit(b, rhs_statements, { tag = 'Assign', target = t, value = r }, id)
    local short = {}
    builder.emit(b, short, { tag = 'Assign', target = t, value = builder.add(b, { tag = 'Bool', value = op ~= 'and' }, id) }, id)
    if op ~= 'or' then
        builder.emit(b, out, { tag = 'Branch', cond = l, then_body = rhs_statements, else_body = short }, id)
    else
        -- short = true
        builder.emit(b, out, { tag = 'Branch', cond = l, then_body = short, else_body = rhs_statements }, id)
    end
    return builder.add(b, { tag = 'Var', name = t }, id)
end

--- Lowers spec code, such as a contract clause, to a term, with `subst` giving the term that replaces
--- each declaration it names.
--- @param b Builder
--- @param cond NodeId
--- @param subst table<NodeId, NodeId>
--- @mut b
--- @return NodeId term
function M.clause(b, cond, subst)
    local spec, outer = b.spec, b.subst
    b.spec, b.subst = true, subst
    -- spec code has no checks and no calls, so nothing is hoisted
    local hoisted = {}
    local t = M.lower(b, cond, hoisted)
    assert(#hoisted == 0, 'elaborate: spec code needs statements')
    b.spec, b.subst = spec, outer
    return t
end

--- What is left of a spec body to lower: a statement list from `index` on, and then what follows the
--- block that the list is in.
--- @class SpecRest
--- @field statements NodeId[]
--- @field index integer
--- @field next SpecRest|nil

--- Lowers what is left of a spec body, a spec function's or a quantifier's, to the term for its value.
--- An `if` is an Ite whose arms each go on with the statements after it, and a `local` binds its names
--- in a Let around the rest.
--- @param b Builder
--- @param rest SpecRest
--- @mut b
--- @return NodeId term
function M.spec_term(b, rest)
    while rest.index > #rest.statements do
        -- every path returns, which resolve checks
        rest = assert(rest.next, 'elaborate: a spec body may end without a value')
    end
    local id = rest.statements[rest.index]
    local n = b.src.nodes[id]
    --- @type SpecRest
    local after = { statements = rest.statements, index = rest.index + 1, next = rest.next }
    if n.tag == 'Return' then
        return M.clause(b, n.values[1], b.subst)
    elseif n.tag == 'Local' then
        -- the names are fresh, so a value can't refer to the names bound before it
        local values = {}
        for i, v in ipairs(n.values) do
            values[i] = M.clause(b, v, b.subst)
        end
        local value = M.spec_term(b, after)
        for i = #n.names, 1, -1 do
            value = builder.add(b, { tag = 'Let', name = builder.name_of(b, n.names[i]), value = values[i], body = value }, id)
        end
        return value
    elseif n.tag == 'Block' then
        return M.spec_term(b, { statements = n.statements, index = 1, next = after })
    elseif n.tag == 'If' then
        local value
        if n.else_block ~= nil then
            local else_block = b.src.nodes[n.else_block] --[[@as SrcBlock]]
            value = M.spec_term(b, { statements = else_block.statements, index = 1, next = after })
        else
            value = M.spec_term(b, after)
        end
        for i = #n.arms, 1, -1 do
            local arm = b.src.nodes[n.arms[i]] --[[@as SrcIfArm]]
            local cond = M.clause(b, arm.cond, b.subst)
            local body = b.src.nodes[arm.body] --[[@as SrcBlock]]
            local if_true = M.spec_term(b, { statements = body.statements, index = 1, next = after })
            value = builder.add(b, { tag = 'Ite', cond = cond, if_true = if_true, if_false = value }, n.arms[i])
        end
        return value
    end
    error(('elaborate: unhandled spec statement %s'):format(n.tag))
end

--- Returns the term that applies the FunDecl of the spec function `fn_id` to `terms`, after the fuel
--- when it is recursive. In the axiom that defines a function of its cycle, the fuel is one less than
--- the axiom's.
--- @param b Builder
--- @param fn_id NodeId
--- @param terms NodeId[] a term for each parameter
--- @param origin NodeId
--- @mut b
--- @return NodeId
local function apply(b, fn_id, terms, origin)
    local spec = b.spec_of[fn_id]
    local args = {}
    if spec.recursive and b.axiom ~= nil and builder.same_cycle(b, b.axiom.fn, fn_id) then
        args[1] = builder.add(b, { tag = 'Var', name = b.axiom.fuel }, origin)
    elseif spec.recursive then
        args[1] = builder.fuel(b, b.fuel[fn_id] or 1, origin)
    end
    for _, t in ipairs(terms) do
        args[#args + 1] = t
    end
    return builder.add(b, { tag = 'App', fn = spec.name, args = args }, origin)
end

--- Lowers a quantifier over a spec function by name to a Forall or Exists over its parameters, whose
--- body is its call, which is also the trigger. Each parameter's type fact guards the body: `n >= 0 =>`
--- for a `Nat` under `forall`, and `n >= 0 and` under `exists`.
--- @param b Builder
--- @param id NodeId
--- @param fn_id NodeId
--- @mut b
--- @return NodeId term
local function named_quantifier(b, id, fn_id)
    local fn = b.src.nodes[fn_id] --[[@as SrcFunction]]
    local forall = b.res.prelude[id] == 'forall'
    local vars, terms = {}, {}
    for i, p in ipairs(fn.params) do
        local name = builder.name_of(b, p)
        vars[i] = builder.add(b, { tag = 'VarDecl', name = name, sort = coretypes.sort(b.tt, b.typeinfo.types[p]) }, p)
        terms[i] = builder.add(b, { tag = 'Var', name = name }, p)
    end
    local call = apply(b, fn_id, terms, id)
    local body = call
    for i = #fn.params, 1, -1 do
        local fact = builder.type_fact(b, b.typeinfo.types[fn.params[i]], terms[i], id, false)
        if fact ~= nil then
            body = builder.add(b, { tag = 'BinOp', op = forall and '=>' or 'and', lhs = fact, rhs = body }, id)
        end
    end
    local triggers = { builder.add(b, { tag = 'Trigger', terms = { call } }, id) }
    return builder.add(b, { tag = forall and 'Forall' or 'Exists', vars = vars, triggers = triggers, body = body }, id)
end

--- Lowers a call of `forall` or `exists` to a Forall or Exists over its function's parameters, whose
--- body is that function's, and whose trigger is the one `triggers` chose. A `local` of the body is
--- replaced by its value in the trigger, which is outside the body. For a `generalize`, it gives the
--- Forall that the code after it assumes, whose body is the claim, with each `local` of the
--- `generalize` body replaced by its value.
--- @param b Builder
--- @param id NodeId
--- @mut b
--- @return NodeId term
function M.quantifier(b, id)
    local n = b.src.nodes[id] --[[@as SrcCall]]
    if b.src.nodes[n.args[1]].tag == 'Id' then
        return named_quantifier(b, id, b.res.functions[b.res.decl[n.args[1]]])
    end
    local fn = b.src.nodes[n.args[1]] --[[@as SrcFunction]]
    local vars = {}
    for i, p in ipairs(fn.params) do
        vars[i] = builder.add(b, { tag = 'VarDecl', name = builder.name_of(b, p), sort = coretypes.sort(b.tt, b.typeinfo.types[p]) }, p)
    end
    local inline = b.inline
    local body
    if b.res.generalize_claims[id] ~= nil then
        b.inline = b.triggers.locals
        body = M.clause(b, b.res.generalize_claims[id], b.subst)
        b.inline = inline
    else
        local block = b.src.nodes[fn.body] --[[@as SrcBlock]]
        body = M.spec_term(b, { statements = block.statements, index = 1, next = nil })
    end
    local terms = {}
    b.inline = b.triggers.locals
    for i, t in ipairs(b.triggers.groups[id]) do
        terms[i] = M.clause(b, t, b.subst)
    end
    b.inline = inline
    local triggers = { builder.add(b, { tag = 'Trigger', terms = terms }, id) }
    -- a `choose` assumes the `exists` of its condition
    local exists = b.res.prelude[id] == 'exists' or b.res.prelude[id] == 'choose'
    local tag = exists and 'Exists' or 'Forall'
    return builder.add(b, { tag = tag, vars = vars, triggers = triggers, body = body }, id)
end

--- Lowers `local w = choose(function(i) return P(i) end)`, or `w = choose(...)`: `w` is arbitrary
--- except that `(exists i :: P(i)) => P(w)`. Some value of `w` always satisfies that, whether or not
--- some `i` satisfies `P`, so the assumption rules out no path. Over a spec function `p` by name, the
--- assumption also says that `w` fits `p`'s parameter's type, which some value always does.
--- @param b Builder
--- @param id NodeId the Local, or the Set of an assignment to one name
--- @param out NodeId[]
--- @mut b, out
function M.choose(b, id, out)
    local n = b.src.nodes[id] --[[@as SrcLocal|SrcSet]]
    local call = n.values[1]
    local arg = (b.src.nodes[call] --[[@as SrcCall]]).args[1]
    local target = n.tag == 'Local' and n.names[1] or n.targets[1]
    local name = builder.name_of(b, target)
    if n.tag == 'Local' then
        builder.var(b, name, coretypes.sort(b.tt, b.typeinfo.types[target]), target)
    end
    builder.emit(b, out, { tag = 'Havoc', target = name }, id)
    local w = builder.add(b, { tag = 'Var', name = name }, id)
    local some = M.quantifier(b, call)
    local cond
    if b.src.nodes[arg].tag == 'Id' then
        -- named form builds `P(w)` directly
        local fn_id = b.res.functions[b.res.decl[arg]]
        local fn = b.src.nodes[fn_id] --[[@as SrcFunction]]
        cond = builder.add(b, { tag = 'BinOp', op = '=>', lhs = some, rhs = apply(b, fn_id, { w }, call) }, call)
        local fact = builder.type_fact(b, b.typeinfo.types[fn.params[1]], w, call, false)
        if fact ~= nil then
            cond = builder.add(b, { tag = 'BinOp', op = 'and', lhs = fact, rhs = cond }, call)
        end
    else
        -- the body again, with `w` for the bound variable
        local fn = b.src.nodes[arg] --[[@as SrcFunction]]
        local binder = fn.params[1]
        b.subst[binder] = w
        local block = b.src.nodes[fn.body] --[[@as SrcBlock]]
        local at_w = M.spec_term(b, { statements = block.statements, index = 1, next = nil })
        b.subst[binder] = nil
        cond = builder.add(b, { tag = 'BinOp', op = '=>', lhs = some, rhs = at_w }, call)
    end
    builder.assume(b, out, 'witness', cond, call)
end

--- Returns `t`, the term of the expression `ids[i]`, or a copy of it in a temporary when a later
--- expression of `ids` calls a function that writes a `---@mut` argument. A term reads the caller's
--- places where it is used, so that call could change what `t` reads, though Lua has read it already.
---
--- e.g. `q.x + g(q)` when `g` is `mut q`: `g`'s write effect happens first. if `q` is not copied before,
--- then `q.x` would see the new value when evaluating `+`.
--- @param b Builder
--- @param ids NodeId[] expressions in the order Lua evaluates them
--- @param i integer
--- @param t NodeId
--- @param out NodeId[]
--- @mut b, out
--- @return NodeId term
function M.settle(b, ids, i, t, out)
    for j = i + 1, #ids do
        if b.writes[ids[j]] then
            local name = builder.temp(b, coretypes.sort(b.tt, b.typeinfo.types[ids[i]]), ids[i])
            builder.emit(b, out, { tag = 'Assign', target = name, value = t }, ids[i])
            return builder.add(b, { tag = 'Var', name = name }, ids[i])
        end
    end
    return t
end

--- Lowers the arguments of a call to `fn`, and in ghost code checks that each fits its parameter's type.
--- Returns the term for each parameter.
--- @param b Builder
--- @param n SrcCall
--- @param fn SrcFunction
--- @param out NodeId[]
--- @mut b, out
--- @return table<NodeId, NodeId> subst
local function arguments(b, n, fn, out)
    --- @type table<NodeId, NodeId>
    local subst = {}
    local args = support.call_args(n)
    for i, a in ipairs(args) do
        local t = M.settle(b, args, i, M.lower(b, a, out), out)
        if b.ghost then
            builder.narrow(b, out, b.typeinfo.types[fn.params[i]], b.typeinfo.types[a], t, a)
        end
        subst[fn.params[i]] = t
    end
    return subst
end

--- Checks, at a call `id` of `fn_id` that stays in its caller's cycle of recursive calls, that the
--- callee's measure at the arguments is below the caller's on entry. This makes it sound to assume what
--- the callee promises, by induction on the measure.
--- @param b Builder
--- @param id NodeId
--- @param fn_id NodeId
--- @param subst table<NodeId, NodeId>
--- @param out NodeId[]
--- @mut b, out
--- @return boolean recursive whether the call stays in the cycle
local function check_decrease(b, id, fn_id, subst, out)
    local caller = b.fn and b.fn.id
    if caller == nil or not builder.same_cycle(b, caller, fn_id) then
        return false
    end
    local mine = arena.directives(b.src, b.src.nodes[caller] --[[@as SrcFunction]], 'ClvDecrease')[1]
    local theirs = arena.directives(b.src, b.src.nodes[fn_id] --[[@as SrcFunction]], 'ClvDecrease')[1]
    local entry_measure = b.src.nodes[mine] --[[@as SrcClvDecrease]]
    local call_measure = b.src.nodes[theirs] --[[@as SrcClvDecrease]]
    -- the caller's measure on entry, and the callee's at the arguments
    local before, after = {}, {}
    for i, m in ipairs(entry_measure.measures) do
        before[i] = M.clause(b, m, assert(b.fn).entry)
    end
    for i, m in ipairs(call_measure.measures) do
        after[i] = M.clause(b, m, subst)
    end
    builder.check(b, out, 'decrease', builder.decreases(b, before, after, id), id, theirs)
    return true
end

--- Havocs a value that a call gives, its result or a `---@mut` argument, and assumes its type's fact.
--- A trusted callee promises that fact, and of a table also its shape. Returns the value's term and
--- whether anything was assumed.
--- @param b Builder
--- @param out NodeId[]
--- @param ty TypeId
--- @param trusted boolean
--- @param exec boolean whether the callee is exec code, rather than a lemma
--- @param id NodeId the call
--- @param decl NodeId|nil the trusted callee
--- @mut b, out
--- @return NodeId value
--- @return boolean assumed
local function havoc_value(b, out, ty, trusted, exec, id, decl)
    local t = builder.temp(b, coretypes.sort(b.tt, ty), id)
    builder.emit(b, out, { tag = 'Havoc', target = t }, id)
    local value = builder.add(b, { tag = 'Var', name = t }, id)
    local fact = builder.type_fact(b, ty, value, id, exec)
    if trusted and typetab.is_table(b.tt, ty) then
        builder.assume(b, out, 'boundary', fact or builder.add(b, { tag = 'Bool', value = true }, id), id, decl)
        return value, true
    elseif fact ~= nil then
        builder.assume(b, out, trusted and 'trusted' or 'type_fact', fact, id, decl)
        return value, true
    end
    return value, false
end

--- Lowers a call of a local, library or host function. The arguments are evaluated and each `---@pre`
--- checked on them. A call that stays in its caller's cycle of recursive calls also checks that the
--- callee's measure at the arguments is below the caller's on entry. The value, if any, and each
--- `---@mut` argument are then arbitrary but for their types and the callee's `---@post`s, which are
--- assumed: proved in a verified callee or lemma, and trusted in any other. A `---@post` sees the
--- arguments as they were before the call, except that each `---@mut` parameter is its new value and
--- `old` of it the one before. Returns the value's term, or nil when the callee has no `---@return`.
--- @param b Builder
--- @param id NodeId
--- @param out NodeId[]
--- @mut b, out
--- @decrease id
--- @return NodeId|nil term
function M.call(b, id, out)
    local n = b.src.nodes[id] --[[@as SrcCall]]
    local op = b.typeinfo.ops[id]
    local fn_id = assert(op.callee)
    local fn = b.src.nodes[fn_id] --[[@as SrcFunction]]
    local subst = arguments(b, n, fn, out)
    M.disjoint(b, out, id, {})
    for _, pre in ipairs(arena.directives(b.src, fn, 'ClvPre')) do
        local cond = (b.src.nodes[pre] --[[@as SrcClvPre]]).cond
        builder.check(b, out, 'pre', M.clause(b, cond, subst), id, pre)
    end
    check_decrease(b, id, fn_id, subst, out)
    local trusted = op.trusted
    local decl = trusted and fn_id or nil
    local exec = b.res.kinds[fn_id] ~= 'lemma'
    local value = nil
    local assumed = false
    local r = arena.directives(b.src, fn, 'ClvReturn')[1]
    if r ~= nil then
        local assumes
        value, assumes = havoc_value(b, out, b.typeinfo.types[r], trusted, exec, id, decl)
        assumed = assumed or assumes
        subst[r] = value
    end
    --- @type table<NodeId, NodeId>
    local olds = {}
    local lends = false
    for _, p in ipairs(fn.params) do
        if b.res.mut[p] then
            local new, assumes = havoc_value(b, out, b.typeinfo.types[p], trusted, exec, id, decl)
            assumed = assumed or assumes
            olds[p] = subst[p]
            subst[p] = new
        elseif not b.res.move[p] then
            lends = lends or typetab.is_table(b.tt, b.typeinfo.types[p])
        end
    end
    if trusted and lends then
        -- a trusted callee writes no table that it is lent, and keeps none
        builder.assume(b, out, 'boundary', builder.add(b, { tag = 'Bool', value = true }, id), id, decl)
        assumed = true
    end
    local outer = b.olds
    b.olds = olds
    local posts = arena.directives(b.src, fn, 'ClvPost')
    for _, post in ipairs(posts) do
        local cond = (b.src.nodes[post] --[[@as SrcClvPost]]).cond
        builder.assume(b, out, trusted and 'trusted' or 'callee_post', M.clause(b, cond, subst), id, decl)
        assumed = true
    end
    b.olds = outer
    -- the arguments' terms read the caller's places, so the posts come before the writes to them
    for i, a in ipairs(support.call_args(n)) do
        local p = fn.params[i]
        if b.res.mut[p] then
            builder.assign(b, out, assert(b.own.paths[a]), subst[p], id)
        end
    end
    -- this lists a trusted callee in the trust report even when the call assumes nothing of it
    if trusted and not assumed then
        builder.assume(b, out, 'trusted', builder.add(b, { tag = 'Bool', value = true }, id), id, decl)
    end
    return value
end

--- Returns a fresh string: arbitrary but for an exec string's type fact, which the library function
--- that gives it promises.
--- @param b Builder
--- @param out NodeId[]
--- @param id NodeId
--- @mut b, out
--- @return NodeId term
local function fresh_string(b, out, id)
    local t = builder.temp(b, coretypes.sort(b.tt, typetab.STRING), id)
    builder.emit(b, out, { tag = 'Havoc', target = t }, id)
    local value = builder.add(b, { tag = 'Var', name = t }, id)
    builder.assume(b, out, 'stdlib', assert(builder.type_fact(b, typetab.STRING, value, id, true)), id)
    return value
end

--- Lowers `table.concat(t, sep, i, j)`, whose arguments' terms are `args`, on the Seq `t` of type `ty`:
--- - on strings -> `i <= j and Str.join(Seq.sub(t, i, j), sep) or ''`, with `j` being `#t` when left out,
---   and `Str.join(t, sep)` with no range, `sep` being `''` when left out
--- - on integers -> a fresh string
---
--- A given `i` and `j` are checked to be within ±2^31, and a range that isn't empty to be in `t`.
--- @param b Builder
--- @param id NodeId
--- @param ty TypeId
--- @param args NodeId[]
--- @param out NodeId[]
--- @mut b, out
--- @return NodeId term
local function concat(b, id, ty, args, out)
    --- @param fn string
    --- @param fn_args NodeId[]
    --- @return NodeId
    local function seq_fn(fn, fn_args)
        return builder.add(b, { tag = 'App', fn = coretypes.seq_fn(b.tt, ty, fn), args = fn_args }, id)
    end

    --- @param op '<=' | 'and' | '=>'
    --- @param lhs NodeId
    --- @param rhs NodeId
    --- @return NodeId
    local function bin(op, lhs, rhs)
        return builder.add(b, { tag = 'BinOp', op = op, lhs = lhs, rhs = rhs }, id)
    end

    local empty = builder.add(b, { tag = 'App', fn = coretypes.seq_fn(b.tt, typetab.STRING, 'empty'), args = {} }, id)
    local t = args[1]
    local sep = args[2] or empty
    local i = args[3] or builder.add(b, { tag = 'Int', text = '1' }, id)
    local j = args[4] or seq_fn('len', { t })
    -- an empty range joins nothing, but its bounds are read as 32-bit integers
    local some = bin('<=', i, j)
    local inside = bin('and', bin('<=', builder.add(b, { tag = 'Int', text = '1' }, id), i), bin('<=', j, seq_fn('len', { t })))
    local check = bin('=>', some, inside)
    for k = 3, 4 do
        if args[k] ~= nil then
            local lo = bin('<=', builder.add(b, { tag = 'Int', text = typetab.INT32_MIN }, id), args[k])
            local hi = bin('<=', args[k], builder.add(b, { tag = 'Int', text = typetab.INT32_MAX }, id))
            check = bin('and', bin('and', lo, hi), check)
        end
    end
    builder.check(b, out, 'index', check, id)

    if typetab.elem(b.tt, ty) ~= typetab.STRING then
        -- an integer prints as Lua writes it
        return fresh_string(b, out, id)
    end

    builder.assume(b, out, 'stdlib', builder.add(b, { tag = 'Bool', value = true }, id), id)
    -- the whole Seq, which `join` gives `''` when it is empty, or a range
    local result = seq_fn('join', { t, sep })
    if args[3] ~= nil then
        local joined = seq_fn('join', { seq_fn('sub', { t, i, j }), sep })
        result = builder.add(b, { tag = 'Ite', cond = some, if_true = joined, if_false = empty }, id)
    end
    -- an exec string is within the platform's bound, which a longer one would leave by raising
    builder.assume_bound(b, out, typetab.STRING, result, id)
    return result
end

--- Lowers a call of a built-in `table` function on a Seq `t`, as the specs written out in the shipped
--- `---@meta` file of `table` say:
--- - `table.insert(t, v)` -> `t = Seq.push(t, v)`
--- - `table.insert(t, pos, v)` -> `t = Seq.concat(Seq.push(Seq.sub(t, 1, pos - 1), v), Seq.sub(t, pos, #t))`
--- - `table.remove(t)` -> `t[#t]`, then `t = Seq.sub(t, 1, #t - 1)`
--- - `table.remove(t, pos)` -> `t[pos]`, then `t = Seq.concat(Seq.sub(t, 1, pos - 1), Seq.sub(t, pos + 1, #t))`
--- - `table.maxn(t)` -> `#t`
--- - `table.concat(t, sep, i, j)` -> a string, as `concat` lowers it
---
--- A position is checked to be in `t`, or one past its end for an insert, and `table.remove(t)` checks
--- that `t` has an element. A Seq that grows gets the platform's length bound. Returns the value's term, nil for `table.insert`.
--- @param b Builder
--- @param id NodeId
--- @param out NodeId[]
--- @mut b, out
--- @decrease id
--- @return NodeId|nil term
function M.table_call(b, id, out)
    local n = b.src.nodes[id] --[[@as SrcCall]]
    local name = b.res.table_calls[id]
    local ty = b.typeinfo.types[n.args[1]]
    local args = {}
    for i, a in ipairs(n.args) do
        args[i] = M.settle(b, n.args, i, M.lower(b, a, out), out)
    end
    --- @param fn string
    --- @param fn_args NodeId[]
    --- @return NodeId
    local function seq(fn, fn_args)
        return builder.add(b, { tag = 'App', fn = coretypes.seq_fn(b.tt, ty, fn), args = fn_args }, id)
    end
    --- @param text string
    --- @return NodeId
    local function int(text)
        return builder.add(b, { tag = 'Int', text = text }, id)
    end
    --- @param op '+' | '-'
    --- @param lhs NodeId
    --- @param rhs NodeId
    --- @return NodeId
    local function arith(op, lhs, rhs)
        return builder.add(b, { tag = 'BinOp', op = op, lhs = lhs, rhs = rhs }, id)
    end
    local t = args[1]
    local len = seq('len', { t })
    if name == 'table.maxn' then
        return len
    elseif name == 'table.concat' then
        return concat(b, id, ty, args, out)
    end
    -- `table.insert(t, pos, v)` and `table.remove(t, pos)` take a position second
    local pos = nil
    if (name == 'table.insert' and #args == 3) or (name == 'table.remove' and #args == 2) then
        pos = args[2]
    end
    M.disjoint(b, out, id, {})
    -- the elements before `pos`, and from `from` on
    --- @param from NodeId
    --- @return NodeId
    local function rest(from)
        return seq('sub', { t, from, len })
    end
    --- @type NodeId
    local new
    local value = nil
    if pos == nil then
        if name == 'table.insert' then
            new = seq('push', { t, args[2] })
        else
            M.check_index(b, out, ty, t, len, id)
            value = seq('at', { t, len })
            new = seq('sub', { t, int '1', arith('-', len, int '1') })
        end
    elseif name == 'table.insert' then
        M.check_index(b, out, ty, t, pos, id, true)
        local before = seq('sub', { t, int '1', arith('-', pos, int '1') })
        new = seq('concat', { seq('push', { before, args[3] }), rest(pos) })
    else
        M.check_index(b, out, ty, t, pos, id)
        value = seq('at', { t, pos })
        local before = seq('sub', { t, int '1', arith('-', pos, int '1') })
        new = seq('concat', { before, rest(arith('+', pos, int '1')) })
    end
    if name == 'table.insert' then
        builder.assume_bound(b, out, ty, new, id)
    end
    -- the value reads the Seq before the call changes it
    local result = nil
    if value ~= nil then
        local r = builder.temp(b, coretypes.sort(b.tt, typetab.elem(b.tt, ty)), id)
        builder.emit(b, out, { tag = 'Assign', target = r, value = value }, id)
        result = builder.add(b, { tag = 'Var', name = r }, id)
    end
    builder.assign(b, out, assert(b.own.paths[n.args[1]]), new, id)
    builder.assume(b, out, 'stdlib', builder.add(b, { tag = 'Bool', value = true }, id), id)
    return result
end

--- Returns the core's Euclidean remainder of `a` and `d`, and the condition under which Lua's floored
--- division differs from it: a negative divisor and a remainder that isn't 0. Both are unspecified when
--- `d == 0`.
--- @param b Builder
--- @param a NodeId
--- @param d NodeId the divisor
--- @param origin NodeId
--- @mut b
--- @return NodeId remainder
--- @return NodeId differs
local function euclidean(b, a, d, origin)
    local zero = builder.add(b, { tag = 'Int', text = '0' }, origin)
    local r = builder.add(b, { tag = 'BinOp', op = 'mod', lhs = a, rhs = d }, origin)
    local negative = builder.add(b, { tag = 'BinOp', op = '<', lhs = d, rhs = zero }, origin)
    local inexact = builder.add(b, { tag = 'BinOp', op = '!=', lhs = r, rhs = zero }, origin)
    return r, builder.add(b, { tag = 'BinOp', op = 'and', lhs = negative, rhs = inexact }, origin)
end

--- Adds the check that a divisor isn't 0: `n % 0` is NaN, and `math.floor(n / 0)` is an infinity or NaN.
--- @param b Builder
--- @param out NodeId[]
--- @param d NodeId the divisor
--- @param origin NodeId
--- @mut b, out
local function check_divisor(b, out, d, origin)
    local zero = builder.add(b, { tag = 'Int', text = '0' }, origin)
    builder.check(b, out, 'div_zero', builder.add(b, { tag = 'BinOp', op = '!=', lhs = d, rhs = zero }, origin), origin)
end

--- Lowers `math.floor(a / b)`, integer division. LuaJIT computes it exactly, and it needs no range check
--- since `|a / b| <= |a|`.
--- @param b Builder
--- @param id NodeId
--- @param out NodeId[]
--- @mut b, out
--- @decrease id
--- @return NodeId term
local function floordiv(b, id, out)
    local n = b.src.nodes[id] --[[@as SrcCall]]
    local q = b.src.nodes[assert(support.floordiv_arg(b.src, n))] --[[@as SrcBinOp]]
    local l = M.settle(b, { q.lhs, q.rhs }, 1, M.lower(b, q.lhs, out), out)
    local r = M.lower(b, q.rhs, out)
    if not b.spec and not b.ghost then
        check_divisor(b, out, r, id)
        -- the result is `math.floor`'s only if nothing replaced it
        builder.assume(b, out, 'stdlib', builder.add(b, { tag = 'Bool', value = true }, id), id)
    end
    local _, differs = euclidean(b, l, r, id)
    local one = builder.add(b, { tag = 'Int', text = '1' }, id)
    local q_euclid = builder.add(b, { tag = 'BinOp', op = 'div', lhs = l, rhs = r }, id)
    local q_fixed = builder.add(b, { tag = 'BinOp', op = '-', lhs = q_euclid, rhs = one }, id)
    return builder.add(b, { tag = 'Ite', cond = differs, if_true = q_fixed, if_false = q_euclid }, id)
end

--- Lowers `a % b` with Lua's floored semantics. LuaJIT computes `a - math.floor(a / b) * b` in doubles,
--- so it also checks that the product is within ±2^53.
--- @param b Builder
--- @param id NodeId
--- @param n SrcBinOp
--- @param out NodeId[]
--- @mut b, out
--- @decrease id
--- @return NodeId term
local function mod(b, id, n, out)
    local l = M.settle(b, { n.lhs, n.rhs }, 1, M.lower(b, n.lhs, out), out)
    local r = M.lower(b, n.rhs, out)
    local r_euclid, differs = euclidean(b, l, r, id)
    local r_fixed = builder.add(b, { tag = 'BinOp', op = '+', lhs = r_euclid, rhs = r }, id)
    local remainder = builder.add(b, { tag = 'Ite', cond = differs, if_true = r_fixed, if_false = r_euclid }, id)
    if not b.spec and not b.ghost then
        check_divisor(b, out, r, id)
        local product = builder.add(b, { tag = 'BinOp', op = '-', lhs = l, rhs = remainder }, id)
        builder.check(b, out, 'mod_range', builder.is_int53(b, product, id), id)
    end
    return remainder
end

--- Lowers a call of a spec function to the term that applies its FunDecl to the arguments. A call that
--- stays in the cycle of the spec function whose unit is being built checks the measure, and then
--- assumes the value's type, which that unit proves.
--- @param b Builder
--- @param id NodeId
--- @param out NodeId[]
--- @mut b, out
--- @decrease id
--- @return NodeId term
function M.spec_call(b, id, out)
    local n = b.src.nodes[id] --[[@as SrcCall]]
    local fn_id = assert(b.typeinfo.ops[id].callee)
    local fn = b.src.nodes[fn_id] --[[@as SrcFunction]]
    local subst = arguments(b, n, fn, out)
    local recursive = not b.spec and check_decrease(b, id, fn_id, subst, out)
    local terms = {}
    for i, p in ipairs(fn.params) do
        terms[i] = subst[p]
    end
    local app = apply(b, fn_id, terms, id)
    local r = arena.directives(b.src, fn, 'ClvReturn')[1]
    local fact = recursive and builder.type_fact(b, b.typeinfo.types[r], app, id, false)
    if fact then
        builder.assume(b, out, 'callee_post', fact, id)
    end
    return app
end

--- Checks, in exec code, that `key` is an index of the Seq `seq` of type `ty`: `1 <= key <= #seq`, or
--- `1 <= key <= #seq + 1` with `past`, a position to insert at.
--- @param b Builder
--- @param out NodeId[]
--- @param ty TypeId
--- @param seq NodeId
--- @param key NodeId
--- @param origin NodeId
--- @param past boolean|nil
--- @mut b, out
function M.check_index(b, out, ty, seq, key, origin, past)
    local one = builder.add(b, { tag = 'Int', text = '1' }, origin)
    local len = builder.add(b, { tag = 'App', fn = coretypes.seq_fn(b.tt, ty, 'len'), args = { seq } }, origin)
    if past then
        len = builder.add(b, { tag = 'BinOp', op = '+', lhs = len, rhs = one }, origin)
    end
    local above = builder.add(b, { tag = 'BinOp', op = '<=', lhs = one, rhs = key }, origin)
    local below = builder.add(b, { tag = 'BinOp', op = '<=', lhs = key, rhs = len }, origin)
    builder.check(b, out, 'index', builder.add(b, { tag = 'BinOp', op = 'and', lhs = above, rhs = below }, origin), origin)
end

--- Forward declarations.
local constructor, list

--- Returns the term that every pair of index keys in `pairs` is equal, whose terms `b.key_terms` holds.
--- @param b Builder
--- @param pairs NodeId[][]
--- @param origin NodeId
--- @mut b
--- @return NodeId
local function all_equal(b, pairs, origin)
    --- @type NodeId|nil
    local t = nil
    for _, pair in ipairs(pairs) do
        local x = assert(b.key_terms[pair[1]], 'elaborate: an index with no term')
        local y = assert(b.key_terms[pair[2]], 'elaborate: an index with no term')
        local eq = builder.add(b, { tag = 'BinOp', op = '==', lhs = x, rhs = y }, origin)
        t = t and builder.add(b, { tag = 'BinOp', op = 'and', lhs = t, rhs = eq }, origin) or eq
    end
    return t or builder.add(b, { tag = 'Bool', value = true }, origin)
end

--- Checks the pending obligations that `ownership` left at the assignment or call `node`, once its keys
--- are evaluated: some pair of keys differs, or every pair of its places' keys is equal, or its two
--- values are equal. `values` gives the term of each value of an assignment.
--- @param b Builder
--- @param out NodeId[]
--- @param node NodeId
--- @param values table<NodeId, NodeId>
--- @mut b, out
function M.disjoint(b, out, node, values)
    for _, p in ipairs(b.own.pending_at[node] or {}) do
        -- not all_equal(differ) or all_equal(same) or values[1] == values[2]
        local differ = builder.add(b, { tag = 'Not', arg = all_equal(b, p.differ, node) }, node)
        if p.same ~= nil then
            differ = builder.add(b, { tag = 'BinOp', op = 'or', lhs = differ, rhs = all_equal(b, p.same, node) }, node)
        end
        if p.values ~= nil then
            local x = assert(values[p.values[1]], 'elaborate: a value with no term')
            local y = assert(values[p.values[2]], 'elaborate: a value with no term')
            local eq = builder.add(b, { tag = 'BinOp', op = '==', lhs = x, rhs = y }, node)
            differ = builder.add(b, { tag = 'BinOp', op = 'or', lhs = differ, rhs = eq }, node)
        end
        builder.check_pending(b, out, differ, p)
    end
end

-- the core function of each of the prelude's `Seq` functions but `Seq.last` and `Seq.drop_last`
local SEQ_FNS = {
    ['Seq.push'] = 'push',
    ['Seq.update'] = 'update',
    ['Seq.sub'] = 'sub',
    ['Seq.concat'] = 'concat',
    ['Seq.count'] = 'count',
    ['Seq.perm'] = 'perm',
}

--- Lowers a call of a `Seq` function of the prelude:
--- - `Seq.push`, `Seq.update`, `Seq.sub`, `Seq.concat`, `Seq.count`, `Seq.perm` -> the core function of
---   that name
--- - `Seq.last(s)` -> `s[#s]`
--- - `Seq.drop_last(s)` -> `Seq.sub(s, 1, #s - 1)`
---
--- Ghost code checks that an element that `Seq.push` or `Seq.update` adds fits the element type, as
--- ghost arithmetic is exact.
--- @param b Builder
--- @param id NodeId
--- @param out NodeId[]
--- @mut b, out
--- @decrease id
--- @return NodeId term
local function seq_function(b, id, out)
    local n = b.src.nodes[id] --[[@as SrcCall]]
    local name = b.res.prelude[id]
    local ty = b.typeinfo.types[n.args[1]]
    local args = {}
    for i, a in ipairs(n.args) do
        args[i] = M.settle(b, n.args, i, M.lower(b, a, out), out)
    end
    if b.ghost and (name == 'Seq.push' or name == 'Seq.update') then
        local v = n.args[#n.args]
        builder.narrow(b, out, typetab.elem(b.tt, ty), b.typeinfo.types[v], args[#args], v)
    end
    if name == 'Seq.last' or name == 'Seq.drop_last' then
        -- the element at the length, and the elements up to the one before it
        local len = builder.add(b, { tag = 'App', fn = coretypes.seq_fn(b.tt, ty, 'len'), args = { args[1] } }, id)
        if name == 'Seq.last' then
            return builder.add(b, { tag = 'App', fn = coretypes.seq_fn(b.tt, ty, 'at'), args = { args[1], len } }, id)
        end
        local one = builder.add(b, { tag = 'Int', text = '1' }, id)
        local before = builder.add(b, { tag = 'BinOp', op = '-', lhs = len, rhs = one }, id)
        return builder.add(b, { tag = 'App', fn = coretypes.seq_fn(b.tt, ty, 'sub'), args = { args[1], one, before } }, id)
    end
    return builder.add(b, { tag = 'App', fn = coretypes.seq_fn(b.tt, ty, SEQ_FNS[name]), args = args }, id)
end

-- the core function of each of the prelude's `Str` functions but `Str.bytes` and `Str.join`
local STRING_FNS = {
    ['Str.len'] = 'len',
    ['Str.byte'] = 'at',
    ['Str.sub'] = 'sub',
}

--- Lowers a call of a `Str` function of the prelude:
--- - `Str.len`, `Str.byte` and `Str.sub` -> the string sort's `len`, `at` and `sub`
--- - `Str.bytes(s)` -> `s` itself, whose elements are its bytes
--- - `Str.join(t, sep)` -> the `join` of the sort of `t`
--- @param b Builder
--- @param id NodeId
--- @param out NodeId[]
--- @mut b, out
--- @decrease id
--- @return NodeId term
local function str_function(b, id, out)
    local n = b.src.nodes[id] --[[@as SrcCall]]
    local name = b.res.prelude[id]
    local args = {}
    for i, a in ipairs(n.args) do
        args[i] = M.settle(b, n.args, i, M.lower(b, a, out), out)
    end
    if name == 'Str.bytes' then
        return args[1]
    elseif name == 'Str.join' then
        return builder.add(b, { tag = 'App', fn = coretypes.seq_fn(b.tt, b.typeinfo.types[n.args[1]], 'join'), args = args }, id)
    end
    return builder.add(b, { tag = 'App', fn = coretypes.seq_fn(b.tt, typetab.STRING, STRING_FNS[name]), args = args }, id)
end

--- Lowers a call of a built-in function on strings:
--- - `string.char(...)` -> the empty string with each argument pushed onto it, after checking that each is
---   a byte
--- - `tostring(s)` on a string -> `s`
--- - `string.format(f, ...)`, and `tostring(x)` on an integer or boolean -> a fresh string
--- @param b Builder
--- @param id NodeId
--- @param out NodeId[]
--- @mut b, out
--- @decrease id
--- @return NodeId term
local function string_call(b, id, out)
    local n = b.src.nodes[id] --[[@as SrcCall]]
    local name = b.typeinfo.ops[id].op
    local args = support.call_args(n)
    local terms = {}
    for i, a in ipairs(args) do
        terms[i] = M.settle(b, args, i, M.lower(b, a, out), out)
    end
    if name ~= 'string.char' and not (name == 'tostring' and b.typeinfo.types[args[1]] == typetab.STRING) then
        return fresh_string(b, out, id)
    end
    local t = terms[1]
    if name == 'string.char' then
        t = builder.add(b, { tag = 'App', fn = coretypes.seq_fn(b.tt, typetab.STRING, 'empty'), args = {} }, id)
        for i, a in ipairs(args) do
            builder.check(b, out, 'byte', assert(builder.type_fact(b, typetab.UINT8, terms[i], a, false)), a)
            t = builder.add(b, { tag = 'App', fn = coretypes.seq_fn(b.tt, typetab.STRING, 'push'), args = { t, terms[i] } }, id)
        end
    end
    -- the value is the function's only if nothing replaced it
    builder.assume(b, out, 'stdlib', builder.add(b, { tag = 'Bool', value = true }, id), id)
    return t
end

--- Lowers a call of the built-in `print`: its arguments, and nothing about what it writes, which verified
--- code never reads.
--- @param b Builder
--- @param id NodeId
--- @param out NodeId[]
--- @mut b, out
function M.print_call(b, id, out)
    local n = b.src.nodes[id] --[[@as SrcCall]]
    for i, a in ipairs(n.args) do
        M.settle(b, n.args, i, M.lower(b, a, out), out)
    end
    -- it writes the values only if nothing replaced it
    builder.assume(b, out, 'stdlib', builder.add(b, { tag = 'Bool', value = true }, id), id)
end

--- Lowers an expression to a term and adds the statements it needs to `out`.
--- @param b Builder
--- @param id NodeId
--- @param out NodeId[]
--- @mut b, out
--- @decrease id
--- @return NodeId term
function M.lower(b, id, out)
    local n = b.src.nodes[id]
    local op = b.typeinfo.ops[id]
    local ty = b.typeinfo.types[id]
    if n.tag == 'Literal' and ty ~= nil and (ty == typetab.STRING or typetab.is_opaque(b.tt, ty)) then
        return builder.add(b, { tag = 'App', fn = coretypes.literal(b.tt, ty, n.text), args = {} }, id)
    elseif n.tag == 'Literal' and n.kind == 'number' then
        return builder.add(b, { tag = 'Int', text = M.int_text(n.text) }, id)
    elseif n.tag == 'Literal' then
        return builder.add(b, { tag = 'Bool', value = n.kind == 'true' }, id)
    elseif n.tag == 'Id' then
        local decl = b.res.decl[id]
        if b.subst[decl] ~= nil then
            return b.subst[decl]
        elseif b.inline ~= nil and b.inline[decl] ~= nil then
            return M.lower(b, b.inline[decl], out)
        elseif b.consts.values[decl] ~= nil and not b.declared[builder.name_of(b, id)] then
            -- a constant declared outside this unit
            local value = b.consts.values[decl]
            if type(value) == 'boolean' then
                return builder.add(b, { tag = 'Bool', value = value }, id)
            end
            return builder.add(b, { tag = 'Int', text = ('%.0f'):format(value) }, id)
        end
        local alias = b.own.aliases[decl]
        if alias ~= nil then
            return builder.read(b, alias, id)
        end
        return builder.add(b, { tag = 'Var', name = builder.name_of(b, id) }, id)
    elseif n.tag == 'Call' and b.res.prelude[id] == 'trigger' then
        return M.lower(b, n.args[1], out)
    elseif n.tag == 'Call' and b.res.prelude[id] == 'old' then
        return (assert(b.olds[b.res.decl[n.args[1]]], 'elaborate: `old` of a parameter with no snapshot'))
    elseif n.tag == 'Call' and b.res.prelude[id] == 'implies' then
        return short_circuit(b, id, '=>', n.args[1], n.args[2], out)
    elseif n.tag == 'Call' and support.SEQ_FUNCTIONS[b.res.prelude[id]] then
        return seq_function(b, id, out)
    elseif n.tag == 'Call' and support.STRING_FUNCTIONS[b.res.prelude[id]] then
        return str_function(b, id, out)
    elseif n.tag == 'Call' and b.res.prelude[id] ~= nil then
        return M.quantifier(b, id)
    elseif n.tag == 'Call' and b.res.table_calls[id] ~= nil then
        return assert(M.table_call(b, id, out))
    elseif n.tag == 'Call' and support.STRING_BUILTINS[op.op] then
        return string_call(b, id, out)
    elseif n.tag == 'Call' and op.op == 'int.floordiv' then
        return floordiv(b, id, out)
    elseif n.tag == 'Call' and b.spec_of[op.callee] ~= nil then
        return M.spec_call(b, id, out)
    elseif n.tag == 'Call' then
        -- `types` has made sure the callee has a value
        return assert(M.call(b, id, out))
    elseif n.tag == 'Paren' then
        return M.lower(b, n.expr, out)
    elseif n.tag == 'Index' and op ~= nil and op.op == 'seq.at' then
        local o = M.settle(b, { n.obj, n.key }, 1, M.lower(b, n.obj, out), out)
        local k = M.lower(b, n.key, out)
        b.key_terms[n.key] = k
        local seq = b.typeinfo.types[n.obj]
        if not b.spec and not b.ghost then
            M.check_index(b, out, seq, o, k, id)
        end
        return builder.add(b, { tag = 'App', fn = coretypes.seq_fn(b.tt, seq, 'at'), args = { o, k } }, id)
    elseif n.tag == 'Index' then
        local key = b.src.nodes[n.key] --[[@as SrcLiteral]]
        local field = coretypes.field(b.tt, b.typeinfo.types[n.obj], key.text)
        return builder.add(b, { tag = 'Field', name = field, record = M.lower(b, n.obj, out) }, id)
    elseif n.tag == 'Table' and typetab.is_seq(b.tt, b.typeinfo.types[id]) then
        return list(b, id, out)
    elseif n.tag == 'Table' then
        return constructor(b, id, out)
    elseif n.tag == 'UnOp' and op ~= nil and op.op == 'seq.len' then
        local seq = b.typeinfo.types[n.arg]
        return builder.add(b, { tag = 'App', fn = coretypes.seq_fn(b.tt, seq, 'len'), args = { M.lower(b, n.arg, out) } }, id)
    elseif n.tag == 'UnOp' and n.op == 'not' then
        return builder.add(b, { tag = 'Not', arg = M.lower(b, n.arg, out) }, id)
    elseif n.tag == 'UnOp' then
        -- -x stays within ±2^53 when x does, so it needs no check
        local arg = b.src.nodes[n.arg]
        if arg.tag == 'Literal' then
            local text = M.int_text(arg.text)
            return builder.add(b, { tag = 'Int', text = text == '0' and text or '-' .. text }, id)
        end
        local zero = builder.add(b, { tag = 'Int', text = '0' }, id)
        return builder.add(b, { tag = 'BinOp', op = '-', lhs = zero, rhs = M.lower(b, n.arg, out) }, id)
    elseif n.tag == 'BinOp' and (n.op == 'and' or n.op == 'or') then
        local connective = n.op == 'and' and 'and' or 'or'
        return short_circuit(b, id, connective, n.lhs, n.rhs, out)
    elseif n.tag == 'BinOp' and op ~= nil and op.op == 'int.mod' then
        return mod(b, id, n, out)
    elseif n.tag == 'BinOp' and b.own.same[id] ~= nil then
        -- exec code compares tables by identity, which ownership decided up to the indices of their
        -- paths; the operands are evaluated for what their calls do and for those indices
        M.lower(b, n.lhs, out)
        M.lower(b, n.rhs, out)
        local same = b.own.same[id]
        if type(same) == 'boolean' then
            return builder.add(b, { tag = 'Bool', value = same == (n.op == 'eq') }, id)
        end
        --- @cast same NodeId[][]
        local t = all_equal(b, same, id)
        return n.op == 'eq' and t or builder.add(b, { tag = 'Not', arg = t }, id)
    elseif n.tag == 'BinOp' and op ~= nil and op.op == 'str.concat' then
        local l = M.settle(b, { n.lhs, n.rhs }, 1, M.lower(b, n.lhs, out), out)
        local r = M.lower(b, n.rhs, out)
        local t = builder.add(b, { tag = 'App', fn = coretypes.seq_fn(b.tt, typetab.STRING, 'concat'), args = { l, r } }, id)
        if not b.spec and not b.ghost then
            -- an exec string is within the platform's bound, which a longer one would leave by raising
            builder.assume_bound(b, out, typetab.STRING, t, id)
        end
        return t
    elseif n.tag == 'BinOp' and op ~= nil and op.op == 'str.fresh' then
        -- an integer prints as Lua writes it, so the result is only a string
        M.lower(b, n.lhs, out)
        M.lower(b, n.rhs, out)
        return fresh_string(b, out, id)
    elseif n.tag == 'BinOp' and (n.op == 'eq' or n.op == 'ne') and typetab.has_elems(b.tt, b.typeinfo.types[n.lhs]) then
        -- spec and ghost code compare Seqs by their elements, and all code compares strings by their
        -- bytes
        local seq = b.typeinfo.types[n.lhs]
        local l = M.settle(b, { n.lhs, n.rhs }, 1, M.lower(b, n.lhs, out), out)
        local r = M.lower(b, n.rhs, out)
        local eq = builder.add(b, { tag = 'App', fn = coretypes.seq_fn(b.tt, seq, 'equal'), args = { l, r } }, id)
        return n.op == 'eq' and eq or builder.add(b, { tag = 'Not', arg = eq }, id)
    elseif n.tag == 'BinOp' then
        local l = M.settle(b, { n.lhs, n.rhs }, 1, M.lower(b, n.lhs, out), out)
        local r = M.lower(b, n.rhs, out)
        local t = builder.add(b, { tag = 'BinOp', op = OPS[n.op], lhs = l, rhs = r }, id)
        if support.ARITH[n.op] and not b.spec and not b.ghost then
            builder.check(b, out, 'range', builder.is_int53(b, t, id), id)
        end
        return t
    end
    error(('elaborate: unhandled expression %s'):format(n.tag))
end

--- Lowers a table constructor to its class's constructor applied to its fields' values, in the order
--- the class declares them. The values are lowered in the order they are written, which is the order
--- Lua evaluates them in. Ghost code checks that each value fits its field, as its arithmetic is exact:
--- lemmas and spec functions take a table's fact on trust, so every table must satisfy it.
--- @param b Builder
--- @param id NodeId
--- @param out NodeId[]
--- @mut b, out
--- @decrease id
--- @return NodeId term
function constructor(b, id, out)
    local n = b.src.nodes[id] --[[@as SrcTable]]
    local ty = b.typeinfo.types[id]
    --- @type table<string, NodeId>
    local values = {}
    local ids = {}
    for i, f in ipairs(n.fields) do
        ids[i] = (b.src.nodes[f] --[[@as SrcTableField]]).value
    end
    for i, f in ipairs(n.fields) do
        local tf = b.src.nodes[f] --[[@as SrcTableField]]
        local key = b.src.nodes[assert(tf.key)] --[[@as SrcLiteral]]
        local value = M.settle(b, ids, i, M.lower(b, tf.value, out), out)
        if b.ghost then
            local field = assert(typetab.field(b.tt, ty, key.text))
            builder.narrow(b, out, field.type, b.typeinfo.types[tf.value], value, tf.value)
        end
        values[key.text] = value
    end
    local args = {}
    local desc = b.tt.types[ty] --[[@as TypeStruct]]
    for i, field in ipairs(desc.fields) do
        args[i] = assert(values[field.name])
    end
    return builder.add(b, { tag = 'App', fn = coretypes.ctor(b.tt, ty), args = args }, id)
end

--- Lowers a table constructor of a Seq type to the empty Seq with each item pushed onto it in the order
--- Lua evaluates them. Ghost code checks that each item fits the element type.
--- @param b Builder
--- @param id NodeId
--- @param out NodeId[]
--- @mut b, out
--- @decrease id
--- @return NodeId term
function list(b, id, out)
    local n = b.src.nodes[id] --[[@as SrcTable]]
    local ty = b.typeinfo.types[id]
    local ids = {}
    for i, f in ipairs(n.fields) do
        ids[i] = (b.src.nodes[f] --[[@as SrcTableField]]).value
    end
    local t = builder.add(b, { tag = 'App', fn = coretypes.seq_fn(b.tt, ty, 'empty'), args = {} }, id)
    for i, v in ipairs(ids) do
        local value = M.settle(b, ids, i, M.lower(b, v, out), out)
        if b.ghost then
            builder.narrow(b, out, typetab.elem(b.tt, ty), b.typeinfo.types[v], value, v)
        end
        t = builder.add(b, { tag = 'App', fn = coretypes.seq_fn(b.tt, ty, 'push'), args = { t, value } }, id)
    end
    return t
end

return M
