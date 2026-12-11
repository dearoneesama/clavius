-- The assignment pass: in marked code, a `local` without a value is read only where every path has
-- assigned it.
--
--   local r
--   if n < 0 then
--       r = -n
--   end
--   return r            -- rejected: the path where n >= 0 doesn't assign r
--
-- The paths are those of the syntax. A condition or loop bound decides which way they go only when it
-- is a constant expression, such as `while true` or `for i = 1, N` with a constant `N`. Facts that
-- only verification (or some constant propagation impl) proves don't count, so `if n == 3` after a call
-- whose `---@post` is `result == 3` still has the path that skips it.

local constexprs = require 'clavius.passes.constexprs'
local diag = require 'clavius.ir.diag'
local source_nodes = require 'clavius.ir.source_nodes'

--- Which locals without a value are assigned at a point: a flag for each Binder in `valueless`, and
--- nil for every other Binder. A nil state means that no path reaches the point.
---
--- With V the locals without a value, a statement n that starts with the locals `in` assigned ends
--- with these assigned:
---
---   S[n] = in ∪ ({ decl(t) | t ∈ targets(n) } ∩ V)    an assignment
---          S[last statement]                          a block, with `in` for each statement the S
---                                                     of the one before it
---          S[b₁] ∩ … ∩ S[bₖ] ∩ S[else]                an `if` with bodies bᵢ, where S[else] = in
---                                                     without an `else`
---          ⋂ { in(b) | b a `break` of n }             a `while` whose condition is true, or a
---                                                     `repeat` whose condition is false
---          S[body] ∩ ⋂ { in(b) | b a `break` of n }   any other `repeat`, or a numeric `for` whose
---                                                     bounds run its body at least once
---          in                                         any other `while` or numeric `for`
---          ⊥                                          a `break`, a `return` or an `error` call
---          in                                         any other statement
---
--- where ⊥ means that no path gets past n, and ⊥ ∩ X = X. A condition or bound counts only when it is
--- a constant expression. An `if` leaves out an arm whose condition is false, and every arm and the
--- `else` after one whose condition is true. A read in n is accepted when its local is in `in`, and a
--- `repeat`'s condition reads S[body]. A unit starts with ∅. A loop's body starts with the loop's `in`
--- and counts once, since running it again could only assign more. A function definition is a unit
--- of its own.
--- @alias AssignedState table<NodeId, boolean>

--- What the walk knows. Each loop around the current statement has an entry in `breaks`, which is
--- false until the loop's first `break`.
--- @class AssignmentState
--- @field src SrcArena
--- @field res Resolution
--- @field consts Constexprs
--- @field valueless NodeId[] the Binders of the `local`s without a value in marked code
--- @field breaks (AssignedState|false)[] what is assigned where each loop's `break`s meet, innermost last
--- @field diags Diag[]

local M = {}

--- Reports each read in the code under `id` of a local without a value that `state` doesn't have
--- assigned.
--- @param st AssignmentState
--- @param id NodeId
--- @param state AssignedState
--- @mut st
--- @decrease id
local function check_reads(st, id, state)
    local n = st.src.nodes[id]
    local decl = n.tag == 'Id' and st.res.decl[id] or nil
    if decl ~= nil and state[decl] == false then
        st.diags[#st.diags + 1] = diag.at_node('E-unassigned', id, { n.name })
    end
    for _, kid in ipairs(source_nodes.children(n)) do
        check_reads(st, kid, state)
    end
end

--- Returns a copy of `state`.
--- @param st AssignmentState
--- @param state AssignedState
--- @return AssignedState
local function copy_state(st, state)
    local out = {}
    for _, b in ipairs(st.valueless) do
        out[b] = state[b]
    end
    return out
end

--- Returns what is assigned where two paths meet: what each of them assigned. A nil state is a path
--- that doesn't get there.
--- @param st AssignmentState
--- @param a AssignedState|nil
--- @param b AssignedState|nil
--- @return AssignedState|nil
local function meet(st, a, b)
    if a == nil or b == nil then
        return a or b
    end
    local out = {}
    for _, v in ipairs(st.valueless) do
        out[v] = a[v] and b[v]
    end
    return out
end

--- Reports the reads in a loop's invariants and measure, which hold when it starts.
--- @param st AssignmentState
--- @param loop SrcWhile|SrcRepeat|SrcFornum|SrcForin
--- @param state AssignedState
--- @mut st
local function check_loop_reads(st, loop, state)
    for _, d in ipairs(loop.directives) do
        check_reads(st, d, state)
    end
end

--- Returns whether a statement calls `error`, which ends its path.
--- @param st AssignmentState
--- @param n SrcNode
--- @return boolean
local function is_error_call(st, n)
    if n.tag ~= 'Call' then
        return false
    end
    local callee = st.src.nodes[n.func]
    -- a global, since marked code names no other global as a statement
    return callee.tag == 'Id' and callee.name == 'error' and st.res.decl[n.func] == nil
end

--- Returns the value of an expression when it is a constant expression, or nil.
--- @param st AssignmentState
--- @param id NodeId
--- @return ConstValue|nil
local function value(st, id)
    return constexprs.eval(st.src, st.res, st.consts.values, id)
end

--- Returns whether a numeric `for`'s bounds are constant expressions that run its body at least once.
--- @param st AssignmentState
--- @param n SrcFornum
--- @return boolean
local function runs(st, n)
    local start = value(st, n.start)
    local limit = value(st, n.limit)
    local step = n.step == nil and 1 or value(st, n.step)
    if type(start) ~= 'number' or type(limit) ~= 'number' or type(step) ~= 'number' then
        return false
    end
    return (step > 0 and start <= limit) or (step < 0 and start >= limit)
end

--- Forward declaration.
local assigned_after

--- Returns what is assigned after a statement list runs from `state`, or nil when no path gets past it.
--- @param st AssignmentState
--- @param statements NodeId[]
--- @param state AssignedState|nil
--- @mut st
--- @return AssignedState|nil
local function assigned_after_list(st, statements, state)
    for _, s in ipairs(statements) do
        if state == nil then
            return nil
        end
        state = assigned_after(st, s, state)
    end
    return state
end

--- Returns what is assigned after a loop's body runs once from `state` and falls through, or nil when no
--- path does, and what is assigned where its `break`s meet.
--- @param st AssignmentState
--- @param body NodeId the Block
--- @param state AssignedState
--- @mut st
--- @return AssignedState|nil after
--- @return AssignedState|nil breaks
local function loop_body(st, body, state)
    st.breaks[#st.breaks + 1] = false
    local after = assigned_after_list(st, (st.src.nodes[body] --[[@as SrcBlock]]).statements, state)
    return after, table.remove(st.breaks) or nil
end

--- Returns what is assigned after the statement `id` runs from `state`, or nil when no path gets past it,
--- and reports each read of a local that may still be unassigned there.
--- @param st AssignmentState
--- @param id NodeId
--- @param state AssignedState
--- @mut st
--- @decrease id
--- @return AssignedState|nil
function assigned_after(st, id, state)
    local n = st.src.nodes[id]
    if st.res.defined[id] ~= nil or n.tag == 'ClvSpec' or n.tag == 'ClvLemma' then
        return state
    elseif n.tag == 'Local' then
        for _, v in ipairs(n.values) do
            check_reads(st, v, state)
        end
        return state
    elseif n.tag == 'Set' then
        for _, v in ipairs(n.values) do
            check_reads(st, v, state)
        end
        local after = copy_state(st, state)
        for _, t in ipairs(n.targets) do
            local decl = st.res.decl[t]
            if st.src.nodes[t].tag ~= 'Id' then
                -- a field's table is read before the field is written
                check_reads(st, t, state)
            elseif decl ~= nil and after[decl] == false then
                after[decl] = true
            end
        end
        return after
    elseif n.tag == 'Block' or n.tag == 'ClvProof' or n.tag == 'ClvGhost' then
        return assigned_after_list(st, n.statements, state)
    elseif n.tag == 'If' then
        local out = nil
        for _, arm_id in ipairs(n.arms) do
            local arm = st.src.nodes[arm_id] --[[@as SrcIfArm]]
            check_reads(st, arm.cond, state)
            local cond = value(st, arm.cond)
            local after = assigned_after(st, arm.body, state)
            if cond ~= false then
                out = meet(st, out, after)
            end
            if cond == true then
                return out
            end
        end
        if n.else_block ~= nil then
            return meet(st, out, assigned_after(st, n.else_block, state))
        end
        return meet(st, out, state)
    elseif n.tag == 'While' then
        check_loop_reads(st, n, state)
        check_reads(st, n.cond, state)
        local _, breaks = loop_body(st, n.body, state)
        -- `while true` is left only by a `break`
        if value(st, n.cond) == true then
            return breaks
        end
        return state
    elseif n.tag == 'Repeat' then
        check_loop_reads(st, n, state)
        -- the condition sees the body's locals
        local after, breaks = loop_body(st, n.body, state)
        if after ~= nil then
            check_reads(st, n.cond, after)
        end
        -- `until false` is left only by a `break`
        if value(st, n.cond) == false then
            return breaks
        end
        return meet(st, after, breaks)
    elseif n.tag == 'Forin' then
        -- the Seq may be empty, so the body may never run
        check_reads(st, assert(st.res.ipairs[id]), state)
        check_loop_reads(st, n, state)
        loop_body(st, n.body, state)
        return state
    elseif n.tag == 'Fornum' then
        check_reads(st, n.start, state)
        check_reads(st, n.limit, state)
        if n.step ~= nil then
            check_reads(st, n.step, state)
        end
        check_loop_reads(st, n, state)
        local after, breaks = loop_body(st, n.body, state)
        if runs(st, n) then
            return meet(st, after, breaks)
        end
        return state
    elseif n.tag == 'Break' then
        local i = #st.breaks
        -- multiple breaks in same loop intersect, like ifs
        st.breaks[i] = assert(meet(st, st.breaks[i] or nil, state))
        return nil
    elseif n.tag == 'Return' then
        for _, v in ipairs(n.values) do
            check_reads(st, v, state)
        end
        return nil
    end
    -- a call statement, or an `---@assert` or `---@assume` line
    check_reads(st, id, state)
    if is_error_call(st, n) then
        return nil
    end
    return state
end

--- Returns the Binders of the `local`s without a value in marked code. A `local` that declares
--- functions defined below it declares nothing else, which resolve checks.
--- @param src SrcArena
--- @param idx NodeIndex
--- @param res Resolution
--- @return NodeId[]
local function valueless_binders(src, idx, res)
    local out = {}
    for _, id in ipairs(idx.by_tag.Local or {}) do
        local n = src.nodes[id] --[[@as SrcLocal]]
        if idx.unit[id] ~= 0 and #n.values == 0 and res.functions[n.names[1]] == nil then
            for _, b in ipairs(n.names) do
                out[#out + 1] = b
            end
        end
    end
    return out
end

--- Reports each read in marked code of a local without a value that some path reaches before it
--- assigns the local.
--- @param src SrcArena
--- @param idx NodeIndex
--- @param res Resolution
--- @param consts Constexprs
--- @return Diag[]
function M.run(src, idx, res, consts)
    --- @type AssignmentState
    local st = { src = src, res = res, consts = consts, valueless = valueless_binders(src, idx, res), breaks = {}, diags = {} }
    if #st.valueless == 0 then
        return st.diags
    end
    local start = {}
    for _, b in ipairs(st.valueless) do
        start[b] = false
    end
    for _, id in ipairs(idx.by_tag.ClvRegion or {}) do
        assigned_after_list(st, (src.nodes[id] --[[@as SrcClvRegion]]).statements, start)
    end
    for _, id in ipairs(idx.by_tag.Function or {}) do
        local fn = src.nodes[id] --[[@as SrcFunction]]
        -- a verified function's body is a unit of its own
        if idx.unit[fn.body] == id then
            assigned_after(st, fn.body, start)
        end
    end
    return st.diags
end

return M
