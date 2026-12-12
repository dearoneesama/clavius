-- The generated invariants of loops that write Seqs. A loop havocs each place it writes, and a write to
-- an element `t[i]` havocs all of `t`. For each frame that the effects pass finds, the loop holds the
-- Seq's value on entry, and its invariants compare the Seq with it. They are checked on entry and after
-- each iteration like written ones, and assumed at the head.
--
-- `report/invariants.lua` prints them as Lua.

local builder = require 'clavius.elaborate.builder'
local coretypes = require 'clavius.coretypes'
local typetab = require 'clavius.ir.typetab'

local M = {}

--- Returns the term that reads the field path `fields` from `t`, of the class type `ty`.
--- @param b Builder
--- @param t NodeId
--- @param ty TypeId
--- @param fields string[]
--- @param origin NodeId
--- @mut b
--- @return NodeId
local function field_term(b, t, ty, fields, origin)
    for _, f in ipairs(fields) do
        t = builder.add(b, { tag = 'Field', name = coretypes.field(b.tt, ty, f), record = t }, origin)
        ty = assert(typetab.field(b.tt, ty, f)).type
    end
    return t
end

--- Returns the generated invariants of a frame, over the Seq `t` now and its value `e` on entry, which the
--- variable `entry` holds.
--- @param b Builder
--- @param f SeqFrame
--- @param entry string
--- @param origin NodeId
--- @mut b
--- @return NodeId[]
local function invariants(b, f, entry, origin)
    --- @param fn string
    --- @param args NodeId[]
    --- @return NodeId
    local function seq(fn, args)
        return builder.add(b, { tag = 'App', fn = coretypes.seq_fn(b.tt, f.ty, fn), args = args }, origin)
    end
    --- @param op '<=' | '>=' | '==' | 'and' | '=>' | '-' | '*'
    --- @param lhs NodeId
    --- @param rhs NodeId
    --- @return NodeId
    local function bin(op, lhs, rhs)
        return builder.add(b, { tag = 'BinOp', op = op, lhs = lhs, rhs = rhs }, origin)
    end
    --- @return NodeId
    local function now()
        return builder.read(b, f.path, origin)
    end
    --- @return NodeId
    local function before()
        return builder.add(b, { tag = 'Var', name = entry }, origin)
    end
    --- @return NodeId
    local function k()
        return builder.add(b, { tag = 'Var', name = 'k$frame' }, origin)
    end
    --- @return NodeId
    local function counter()
        local loop = b.src.nodes[origin] --[[@as SrcFornum|SrcForin]]
        return builder.add(b, { tag = 'Var', name = builder.name_of(b, loop.var or loop.names[1]) }, origin)
    end
    -- forall k. range => body, triggered on t[k]
    --- @param range NodeId
    --- @param body NodeId
    --- @return NodeId
    local function each(range, body)
        local var = builder.add(b, { tag = 'VarDecl', name = 'k$frame', sort = 'int' }, origin)
        local trigger = builder.add(b, { tag = 'Trigger', terms = { seq('at', { now(), k() }) } }, origin)
        return builder.add(b, { tag = 'Forall', vars = { var }, triggers = { trigger }, body = bin('=>', range, body) }, origin)
    end
    local one = builder.add(b, { tag = 'Int', text = '1' }, origin)
    local out = {}
    if f.length then
        -- #t == #e
        out[#out + 1] = bin('==', seq('len', { now() }), seq('len', { before() }))
    end
    if f.prefix ~= nil then
        -- after pushes: #t >= #e and forall k. 1 <= k <= #e => t[k] == e[k]
        -- after pops:   #e >= #t and forall k. 1 <= k <= #t => t[k] == e[k]
        local short = f.prefix == 'push' and before or now
        local long = f.prefix == 'push' and now or before
        local longer = bin('>=', seq('len', { long() }), seq('len', { short() }))
        local in_short = bin('and', bin('<=', one, k()), bin('<=', k(), seq('len', { short() })))
        local same = bin('==', seq('at', { now(), k() }), seq('at', { before(), k() }))
        out[#out + 1] = bin('and', longer, each(in_short, same))
    end
    if #f.fields > 0 then
        -- forall k. 1 <= k <= #t and k <= #e => t[k].x == e[k].x and ..., for each kept field path
        local elem = typetab.elem(b.tt, f.ty)
        local in_both = bin('and', bin('<=', one, k()), bin('and', bin('<=', k(), seq('len', { now() })), bin('<=', k(), seq('len', { before() }))))
        local same = nil
        for _, fields in ipairs(f.fields) do
            local eq = bin(
                '==',
                field_term(b, seq('at', { now(), k() }), elem, fields, origin),
                field_term(b, seq('at', { before(), k() }), elem, fields, origin)
            )
            same = same and bin('and', same, eq) or eq
        end
        out[#out + 1] = each(in_both, assert(same))
    end
    if f.unreached ~= nil then
        -- counter up:   forall k. 1 <= k <= #t and i <= k => t[k] == e[k]
        -- counter down: forall k. 1 <= k <= #t and k <= i => t[k] == e[k]
        local ahead = f.unreached == 'up' and bin('<=', counter(), k()) or bin('<=', k(), counter())
        local range = bin('and', bin('<=', one, k()), bin('and', bin('<=', k(), seq('len', { now() })), ahead))
        out[#out + 1] = each(range, bin('==', seq('at', { now(), k() }), seq('at', { before(), k() })))
    end
    if f.growth ~= nil then
        -- step * (#t - #e) == growth * (i - start), as (i - start) / step iterations have run
        local c = b.counters[origin]
        local grown = bin('-', seq('len', { now() }), seq('len', { before() }))
        local growth = builder.add(b, { tag = 'Int', text = tostring(f.growth) }, origin)
        out[#out + 1] = bin('==', bin('*', c.step, grown), bin('*', growth, bin('-', counter(), c.start)))
    end
    return out
end

--- Before the loop `id` starts, keeps the value of each Seq that it writes, and checks its frame's
--- invariants, which hold there by construction.
--- @param b Builder
--- @param out NodeId[]
--- @param id NodeId
--- @mut b
--- @mut out
function M.enter(b, out, id)
    local entries = {}
    for i, f in ipairs(b.effects.frames[id] or {}) do
        entries[i] = builder.temp(b, coretypes.sort(b.tt, f.ty), id)
        builder.emit(b, out, { tag = 'Assign', target = entries[i], value = builder.read(b, f.path, id) }, id)
        for _, inv in ipairs(invariants(b, f, entries[i], id)) do
            builder.check_frame(b, out, 'invariant_entry', inv, id)
        end
    end
    b.entries[id] = entries
end

--- At the head of the loop `id`, after its writes are havoc'd, assumes its frames' invariants.
--- @param b Builder
--- @param out NodeId[]
--- @param id NodeId
--- @mut b
--- @mut out
function M.assume(b, out, id)
    for i, f in ipairs(b.effects.frames[id] or {}) do
        for _, inv in ipairs(invariants(b, f, b.entries[id][i], id)) do
            builder.assume(b, out, 'invariant', inv, id)
        end
    end
end

--- At the end of an iteration of the loop `id`, checks its frames' invariants again.
--- @param b Builder
--- @param out NodeId[]
--- @param id NodeId
--- @mut b
--- @mut out
function M.check(b, out, id)
    for i, f in ipairs(b.effects.frames[id] or {}) do
        for _, inv in ipairs(invariants(b, f, b.entries[id][i], id)) do
            builder.check_frame(b, out, 'invariant_preserved', inv, id)
        end
    end
end

return M
