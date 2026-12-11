-- Liveness of a unit's locals: which of them later code may still read, after each statement and
-- each condition or bound of a loop or `if`. The ownership pass asks it whether a table that a
-- statement moves or replaces is used afterwards.
--
--   local x = 1
--   local y = x          -- live after: y
--   x = 2                -- live after: x y
--   local z = x + y      -- live after: nothing
--
-- A read of a local is any Id that names it, a field write `t.x = 1` included, and an assignment to
-- the local itself ends its liveness.
-- A local is live at a loop's head when some iteration may read it before assigning it. The walk
-- finds these by scanning the body backwards until that set stops growing.
--
-- Ghost code only reads: a ghost statement keeps the locals it names live, records nothing and
-- ends no local's liveness. Spec functions and lemmas aren't walked, since ownership checks only
-- exec code, and ghost code holds tables as values rather than places.

local source_nodes = require 'clavius.ir.source_nodes'

--- A set of Binders.
--- @alias LiveSet table<NodeId, boolean>

--- What is live after each `local`, assignment, call statement and `return`, and after each condition
--- and bound of a loop or `if`.
--- @class Liveness
--- @field after table<NodeId, LiveSet> the Binders live after each statement or condition

--- @class LivenessState
--- @field src SrcArena
--- @field res Resolution
--- @field binders NodeId[] the Binders of the unit being walked
--- @field tracked table<NodeId, boolean> the same Binders, as a set
--- @field breaks LiveSet[] what is live after each enclosing loop, innermost last
--- @field out Liveness

local M = {}

--- Returns a copy of `set`.
--- @param st LivenessState
--- @param set LiveSet
--- @return LiveSet
local function copy(st, set)
    local out = {}
    for _, b in ipairs(st.binders) do
        out[b] = set[b]
    end
    return out
end

--- Adds every Binder of `from` to `into`.
--- @param st LivenessState
--- @param into LiveSet
--- @param from LiveSet
--- @mut into
local function add_all(st, into, from)
    for _, b in ipairs(st.binders) do
        if from[b] then
            into[b] = true
        end
    end
end

--- Returns whether two sets hold the same Binders.
--- @param st LivenessState
--- @param a LiveSet
--- @param b LiveSet
--- @return boolean
local function same(st, a, b)
    for _, binder in ipairs(st.binders) do
        if (a[binder] == true) ~= (b[binder] == true) then
            return false
        end
    end
    return true
end

--- Adds to `set` the Binders that the code under `id` reads.
--- @param st LivenessState
--- @param id NodeId
--- @param set LiveSet
--- @mut set
--- @decrease id
local function reads(st, id, set)
    local n = st.src.nodes[id]
    local decl = n.tag == 'Id' and st.res.decl[id] or nil
    if decl ~= nil and st.tracked[decl] then
        set[decl] = true
    end
    for _, kid in ipairs(source_nodes.children(n)) do
        reads(st, kid, set)
    end
end

--- Adds to `set` what the directives of a loop read: its invariants and its measure, at its head.
--- @param st LivenessState
--- @param directives NodeId[]
--- @param set LiveSet
--- @mut set
local function directive_reads(st, directives, set)
    for _, d in ipairs(directives) do
        reads(st, d, set)
    end
end

--- Forward declaration.
local statement

--- Returns what is live before a list of statements, given what is live after it.
--- @param st LivenessState
--- @param statements NodeId[]
--- @param after LiveSet
--- @mut st
--- @return LiveSet
local function block(st, statements, after)
    -- a copy, since a caller may add to what it gets
    local live = copy(st, after)
    for i = #statements, 1, -1 do
        live = statement(st, statements[i], live)
    end
    return live
end

--- Returns what is live before the statement `id`, given what is live after it, and records what is
--- live after each statement and condition in it.
--- @param st LivenessState
--- @param id NodeId
--- @param after LiveSet
--- @mut st
--- @decrease id
--- @return LiveSet
function statement(st, id, after)
    local n = st.src.nodes[id]
    if n.tag == 'Local' then
        -- remove this local's name (not defined yet), add what values refer to
        st.out.after[id] = after
        local live = copy(st, after)
        for _, name in ipairs(n.names) do
            live[name] = nil
        end
        for _, v in ipairs(n.values) do
            reads(st, v, live)
        end
        return live
    elseif n.tag == 'Set' and st.res.defined[id] == nil then
        -- remove assigned locals, add tables that field targets write into and what values refer to
        st.out.after[id] = after
        local live = copy(st, after)
        for _, t in ipairs(n.targets) do
            local decl = st.src.nodes[t].tag == 'Id' and st.res.decl[t] or nil
            if decl ~= nil then
                live[decl] = nil
            end
        end
        for _, t in ipairs(n.targets) do
            if st.src.nodes[t].tag ~= 'Id' then
                reads(st, t, live)
            end
        end
        for _, v in ipairs(n.values) do
            reads(st, v, live)
        end
        return live
    elseif n.tag == 'Call' then
        -- add what the callee and arguments refer to
        st.out.after[id] = after
        local live = copy(st, after)
        reads(st, id, live)
        return live
    elseif n.tag == 'Return' then
        -- nothing after it runs, so start empty and add what the values refer to
        st.out.after[id] = {}
        local live = {}
        reads(st, id, live)
        return live
    elseif n.tag == 'Break' then
        -- go on with what is live after the innermost loop
        return copy(st, assert(st.breaks[#st.breaks]))
    elseif n.tag == 'Block' then
        return block(st, n.statements, after)
    elseif n.tag == 'If' then
        -- walk the arms from last to first: after a condition comes its arm, or the next condition
        -- (or the else) when it fails, so join both, then add what the condition refers to
        local live = n.else_block and statement(st, n.else_block, after) or copy(st, after)
        for i = #n.arms, 1, -1 do
            local arm = st.src.nodes[n.arms[i]] --[[@as SrcIfArm]]
            local after_cond = statement(st, arm.body, after)
            add_all(st, after_cond, live)
            st.out.after[arm.cond] = after_cond
            live = copy(st, after_cond)
            reads(st, arm.cond, live)
        end
        return live
    elseif n.tag == 'While' then
        -- scan until the head stops changing: after the condition comes the body or the exit,
        -- and the head adds what the condition and the directives refer to
        local head = {}
        repeat
            st.breaks[#st.breaks + 1] = after
            local body_in = statement(st, n.body, head)
            st.breaks[#st.breaks] = nil
            local after_cond = copy(st, after)
            add_all(st, after_cond, body_in)
            st.out.after[n.cond] = after_cond
            local next_head = copy(st, after_cond)
            reads(st, n.cond, next_head)
            directive_reads(st, n.directives, next_head)
            local done = same(st, next_head, head)
            head = next_head
        until done
        return head
    elseif n.tag == 'Repeat' then
        -- scan until the head stops changing: after the condition comes the exit or the head
        -- again, and the body ends with what the condition refers to, its own locals included
        local head = {}
        repeat
            local after_cond = copy(st, after)
            add_all(st, after_cond, head)
            st.out.after[n.cond] = after_cond
            local body_out = copy(st, after_cond)
            reads(st, n.cond, body_out)
            st.breaks[#st.breaks + 1] = after
            local next_head = statement(st, n.body, body_out)
            st.breaks[#st.breaks] = nil
            directive_reads(st, n.directives, next_head)
            local done = same(st, next_head, head)
            head = next_head
        until done
        return head
    elseif n.tag == 'Forin' then
        -- scan until the head stops changing: the head is the exit or the body, without the loop
        -- variables, which each iteration sets, plus the Seq, which each iteration reads, and what the
        -- directives refer to
        local source = assert(st.res.ipairs[id])
        local head = {}
        repeat
            st.breaks[#st.breaks + 1] = after
            local body_in = statement(st, n.body, head)
            st.breaks[#st.breaks] = nil
            local next_head = copy(st, after)
            add_all(st, next_head, body_in)
            for _, b in ipairs(n.names) do
                next_head[b] = nil
            end
            reads(st, source, next_head)
            directive_reads(st, n.directives, next_head)
            local done = same(st, next_head, head)
            head = next_head
        until done
        -- the Seq is evaluated once, right before the head
        st.out.after[n.iters[1]] = head
        return head
    elseif n.tag == 'Fornum' then
        -- scan until the head stops changing: the head is the exit or the body, without the
        -- loop variable, which each iteration sets, plus what the directives refer to
        local head = {}
        repeat
            st.breaks[#st.breaks + 1] = after
            local body_in = statement(st, n.body, head)
            st.breaks[#st.breaks] = nil
            local next_head = copy(st, after)
            add_all(st, next_head, body_in)
            next_head[n.var] = nil
            directive_reads(st, n.directives, next_head)
            local done = same(st, next_head, head)
            head = next_head
        until done
        -- the bounds are evaluated once, in order, before the loop starts
        local bounds = { n.start, n.limit }
        if n.step ~= nil then
            bounds[3] = n.step
        end
        local live = head
        for i = #bounds, 1, -1 do
            st.out.after[bounds[i]] = live
            live = copy(st, live)
            reads(st, bounds[i], live)
        end
        return live
    end
    -- function definitions are units of their own, and ghost code only reads
    local live = copy(st, after)
    if n.tag ~= 'LocalFunction' and n.tag ~= 'Set' then
        reads(st, id, live)
    end
    return live
end

--- Adds the Binders under `id` to the state's.
--- @param st LivenessState
--- @param id NodeId
--- @mut st
--- @decrease id
local function collect(st, id)
    local n = st.src.nodes[id]
    if n.tag == 'Binder' then
        st.binders[#st.binders + 1] = id
        st.tracked[id] = true
    end
    for _, kid in ipairs(source_nodes.children(n)) do
        collect(st, kid)
    end
end

--- Finds what is live after each statement and condition in the exec code of every unit: each verified
--- function's body, and each region's own statements.
--- @param src SrcArena
--- @param idx NodeIndex
--- @param res Resolution
--- @return Liveness
function M.run(src, idx, res)
    --- @type LivenessState
    local st = { src = src, res = res, binders = {}, tracked = {}, breaks = {}, out = { after = {} } }
    for _, id in ipairs(idx.by_tag.Function or {}) do
        local fn = src.nodes[id] --[[@as SrcFunction]]
        if idx.unit[fn.body] == id and idx.ghost[id] == 0 then
            st.binders, st.tracked = {}, {}
            for _, p in ipairs(fn.params) do
                collect(st, p)
            end
            collect(st, fn.body)
            statement(st, fn.body, {})
        end
    end
    for _, id in ipairs(idx.by_tag.ClvRegion or {}) do
        local region = src.nodes[id] --[[@as SrcClvRegion]]
        st.binders, st.tracked = {}, {}
        for _, s in ipairs(region.statements) do
            collect(st, s)
        end
        block(st, region.statements, {})
    end
    return st.out
end

return M
