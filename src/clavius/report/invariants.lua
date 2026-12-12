-- The invariants report: the invariants that Clavius generates for each loop in marked code.
--
--   prog.lua:4:5: generated invariant: 1 <= i and i <= #cs + 1
--   prog.lua:4:5: generated invariant: #cs == #entry(cs)
--   prog.lua:4:5: generated invariant: forall(function(k) return implies(1 <= k and k <= #cs and i <= k, cs[k] == entry(cs)[k]) end)
--
-- `entry(t)` is the Seq `t` when the loop starts. A written invariant names it by `old(t)` when nothing
-- writes `t` before the loop, and otherwise by a ghost copy taken right before it, `---@ghost local entry = t`.
-- A numeric `for` loop's bounds are their values when it starts.
--
-- The lines follow the invariants that elaboration builds, the counters' in `elaborate/init.lua` and
-- the frames' in `elaborate/frames.lua`.

local arena = require 'clavius.ir.arena'
local effects_pass = require 'clavius.passes.effects'

local M = {}

--- What writing a run's invariants reads.
--- @class InvariantsState
--- @field src SrcArena
--- @field files table<FileId, SourceFile>

--- Returns an expression's source text.
--- @param st InvariantsState
--- @param id NodeId
--- @return string
local function source(st, id)
    local span = st.src.spans[id]
    return st.files[span.file].text:sub(span.start, span.finish)
end

--- Returns an expression's source text, in parentheses unless it is a name, a literal, a length, an
--- index or a call, so that it can be an operand.
--- @param st InvariantsState
--- @param id NodeId
--- @return string
local function operand(st, id)
    local text = source(st, id)
    if text:match '^#?[%w_.]+$' or text:match '^#?[%w_.]+%b[]$' or text:match '^[%w_.]+%b()$' then
        return text
    end
    return ('(%s)'):format(text)
end

--- Returns `n` as an integer literal.
--- @param n number
--- @return string
local function int(n)
    return ('%.0f'):format(n)
end

--- Returns `bound` plus `step`, folded when `bound` is a literal.
--- @param bound string
--- @param step number
--- @return string
local function plus(bound, step)
    local n = tonumber(bound)
    if n ~= nil then
        return int(n + step)
    end
    return step < 0 and ('%s - %s'):format(bound, int(-step)) or ('%s + %s'):format(bound, int(step))
end

--- Returns a counting loop's step: 1 for an `ipairs` loop and a numeric `for` without one, the literal
--- with its sign, or nil when it isn't a literal.
--- @param st InvariantsState
--- @param id NodeId the loop
--- @return number|nil
local function step_of(st, id)
    local n = st.src.nodes[id] --[[@as SrcFornum|SrcForin]]
    if n.tag == 'Forin' or n.step == nil then
        return 1
    end
    local literal, negative = arena.nonzero_literal(st.src, n.step)
    if literal == nil then
        return nil
    end
    local size = assert(tonumber(source(st, literal)))
    return negative and -size or size
end

--- Returns the range of a numeric `for` loop's counter `i`.
--- @param st InvariantsState
--- @param id NodeId the loop
--- @param i string
--- @return string
local function counter_range(st, id, i)
    local n = st.src.nodes[id] --[[@as SrcFornum]]
    local _, way = effects_pass.counter(st.src, id)
    local start = operand(st, n.start)
    local limit = operand(st, n.limit)
    if way == nil then
        local s = operand(st, assert(n.step))
        local up = ('0 < %s and %s <= %s and %s <= %s + %s'):format(s, start, i, i, limit, s)
        local down = ('%s < 0 and %s + %s <= %s and %s <= %s'):format(s, limit, s, i, i, start)
        return ('(%s) or (%s)'):format(up, down)
    end
    local size = math.abs(assert(step_of(st, id)))
    local range
    if way == 'down' then
        range = ('%s <= %s and %s <= %s'):format(plus(limit, -size), i, i, start)
    else
        range = ('%s <= %s and %s <= %s'):format(start, i, i, plus(limit, size))
    end
    if size ~= 1 then
        range = ('%s and (%s - %s) %% %s == 0'):format(range, i, start, int(size))
    end
    return range
end

--- Returns the generated invariants of the frames that the effects pass finds for a loop.
--- @param st InvariantsState
--- @param id NodeId the loop
--- @param frames SeqFrame[]
--- @param counter string|nil the name of the loop's counter
--- @return string[]
local function frame_invariants(st, id, frames, counter)
    local out = {}
    for _, f in ipairs(frames) do
        local root = (st.src.nodes[f.path.root] --[[@as SrcBinder]]).name
        local parts = { root }
        for _, step in ipairs(f.path.steps) do
            parts[#parts + 1] = step --[[@as string]]
        end
        local t = table.concat(parts, '.')
        local e = ('entry(%s)'):format(t)
        local k = 'k'
        for _, name in ipairs { 'k', 'j', 'm', 'n' } do
            k = name
            if name ~= counter and name ~= root then
                break
            end
        end

        --- @param range string
        --- @param body string
        --- @return string
        local function each(range, body)
            return ('forall(function(%s) return implies(%s, %s) end)'):format(k, range, body)
        end

        local same = ('%s[%s] == %s[%s]'):format(t, k, e, k)
        if f.length then
            out[#out + 1] = ('#%s == #%s'):format(t, e)
        end
        if f.prefix == 'push' then
            out[#out + 1] = ('#%s >= #%s and %s'):format(t, e, each(('1 <= %s and %s <= #%s'):format(k, k, e), same))
        elseif f.prefix == 'pop' then
            out[#out + 1] = ('#%s >= #%s and %s'):format(e, t, each(('1 <= %s and %s <= #%s'):format(k, k, t), same))
        end
        if #f.fields > 0 then
            local eqs = {}
            for i, fields in ipairs(f.fields) do
                local path = table.concat(fields, '.')
                eqs[i] = ('%s[%s].%s == %s[%s].%s'):format(t, k, path, e, k, path)
            end
            local range = ('1 <= %s and %s <= #%s and %s <= #%s'):format(k, k, t, k, e)
            out[#out + 1] = each(range, table.concat(eqs, ' and '))
        end
        if f.unreached ~= nil then
            local ahead = f.unreached == 'up' and ('%s <= %s'):format(counter, k) or ('%s <= %s'):format(k, counter)
            out[#out + 1] = each(('1 <= %s and %s <= #%s and %s'):format(k, k, t, ahead), same)
        end
        if f.growth ~= nil then
            -- `(i - start) / step` iterations have run, each growing the Seq by `growth`
            local loop = st.src.nodes[id] --[[@as SrcFornum|SrcForin]]
            local start = loop.tag == 'Forin' and '1' or operand(st, loop.start)
            local s = assert(step_of(st, id))
            local done = ('(%s - %s)'):format(counter, start)
            if s ~= 1 then
                out[#out + 1] = ('%s * (#%s - #%s) == %s * %s'):format(int(s), t, e, int(f.growth), done)
            elseif f.growth == 0 then
                out[#out + 1] = ('#%s == #%s'):format(t, e)
            elseif f.growth == 1 or f.growth == -1 then
                out[#out + 1] = ('#%s == #%s %s %s'):format(t, e, f.growth == 1 and '+' or '-', done)
            else
                out[#out + 1] = ('#%s == #%s + %s * %s'):format(t, e, int(f.growth), done)
            end
        end
    end
    return out
end

--- Returns a line for each invariant that Clavius generates, for the loops of marked code in source
--- order: a counter's range, the length of an `ipairs` loop's Seq, and what a loop keeps of each Seq
--- that it writes.
--- @param src SrcArena
--- @param res Resolution
--- @param typeinfo TypeInfo
--- @param effects Effects
--- @param files table<FileId, SourceFile> every file of the run
--- @return string[]
function M.report(src, res, typeinfo, effects, files)
    --- @type InvariantsState
    local st = { src = src, files = files }
    local loops = {}
    for id, n in ipairs(src.nodes) do
        -- only marked code has types
        local counted = (n.tag == 'Fornum' and typeinfo.types[n.var] ~= nil) or (n.tag == 'Forin' and res.ipairs[id] ~= nil)
        if counted or effects.frames[id] ~= nil then
            loops[#loops + 1] = id
        end
    end
    arena.sort_by_start(src, loops)

    --- @type table<FileId, integer[]>
    local starts = {}
    local out = {}
    for _, id in ipairs(loops) do
        local n = src.nodes[id]
        local invariants = {}
        local binder = effects_pass.counter(src, id)
        local counter = binder and (src.nodes[binder] --[[@as SrcBinder]]).name
        if n.tag == 'Fornum' then
            invariants[#invariants + 1] = counter_range(st, id, assert(counter))
        elseif n.tag == 'Forin' then
            local t = operand(st, res.ipairs[id])
            invariants[#invariants + 1] = ('1 <= %s and %s <= #%s + 1'):format(counter, counter, t)
            invariants[#invariants + 1] = ('#%s == #entry(%s)'):format(t, t)
        end
        for _, inv in ipairs(frame_invariants(st, id, effects.frames[id] or {}, counter)) do
            invariants[#invariants + 1] = inv
        end
        local at = src.spans[id].file
        local line, col = arena.locate(starts, at, files[at].text, src.spans[id].start)
        for _, inv in ipairs(invariants) do
            out[#out + 1] = ('%s:%d:%d: generated invariant: %s'):format(files[at].name, line, col, inv)
        end
    end
    return out
end

return M
