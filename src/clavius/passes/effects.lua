-- The effects pass: what each loop in marked code writes. A loop's encoding havocs exactly these places
-- at its head, and keeps every fact about the others. A place is a local or a field below one, so a
-- loop that writes `p.x` keeps what it knew of `p.y`. A call writes the places of its `---@mut`
-- arguments.
--
--   local x, z = 0, 0
--   while a do          -- writes x, p.x and p
--       local y = 0
--       while b do      -- writes x, y and p
--           if c then
--               x = 1
--           end
--           y = 2
--           bump(p)     -- writes p, since bump's parameter is `---@mut`
--       end
--       p.x = 1
--   end
--
-- Neither loop writes z. The outer loop doesn't write y either, since each of its iterations declares
-- a fresh one. Both write p, which holds p.x, and the outer loop lists both.
--
-- A write to an element of a Seq, `t[i] = v` or `s.ps[i].hp = 0`, writes the whole Seq, `t` or `s.ps`,
-- since the index may differ in each iteration. So for each Seq that a loop writes, the pass also finds
-- the frame that its body can't change: the length, the elements on entry or those of them left after
-- pops, field paths of the elements, or the elements that the loop's counter hasn't reached. A counting
-- loop whose every iteration pushes and pops a Seq the same net number of times also keeps how its
-- length grows with the counter. Elaboration turns it into generated invariants:
--
--   for i = 1, #ps do     -- keeps #ps, each ps[k].name, and each ps[k] from i on
--       ps[i].hp = 0
--   end

local arena = require 'clavius.ir.arena'
local source_nodes = require 'clavius.ir.source_nodes'
local support = require 'clavius.ir.support'
local typetab = require 'clavius.ir.typetab'

--- How a loop's body writes a place: an assignment to it or a `---@mut` argument, which may replace it,
--- or a push `t[#t + 1] = v` or a pop `t[#t] = nil` of the Seq there.
--- @alias FrameWriteKind 'set' | 'push' | 'pop'

--- A write in a loop's body.
--- @class FrameWrite
--- @field path FieldPath
--- @field kind FrameWriteKind

--- What a loop keeps of a Seq that it writes. When `prefix` is set, the body only pushes or only pops,
--- which keeps the elements on entry, or those of them that are left. When `unreached` is set, the
--- elements that the loop's counter hasn't reached are kept: those from the counter on when it moves
--- up, and up to it when down. When `growth` is set, each iteration of a counting loop that goes on to
--- the next pushes that many more elements than it pops, so the length is known from the counter.
--- @class SeqFrame
--- @field path FieldPath the Seq's place, which only has fields
--- @field ty TypeId the Seq's type
--- @field length boolean whether its length is kept
--- @field prefix 'push'|'pop'|nil how the body resizes it, when it does nothing else under it
--- @field fields string[][] the field paths of its elements that are kept
--- @field unreached 'up'|'down'|nil the way the counter moves, when the loop writes only at its index
--- @field growth integer|nil pushes minus pops in each iteration, when every iteration has as many

--- @class Effects
--- @field writes table<NodeId, FieldPath[]> what each loop in marked code writes of the locals declared outside it: what assignments write, then calls
--- @field frames table<NodeId, SeqFrame[]> loop -> what it keeps of each Seq that it writes, unless nothing

local M = {}

--- Returns the nodes from `id` up to the root, as a set.
--- @param idx NodeIndex
--- @param id NodeId
--- @return table<NodeId, boolean>
local function ancestors(idx, id)
    local out = {}
    local p = id
    while p ~= 0 do
        out[p] = true
        p = idx.parent[p]
    end
    return out
end

--- Records the place `w` as a write of each loop around the node `id` that its local is declared outside
--- of. One declared inside a loop starts afresh in each iteration.
--- @param src SrcArena
--- @param idx NodeIndex
--- @param id NodeId the assignment or call
--- @param w FieldPath
--- @param out Effects
--- @param seen table<NodeId, table<string, boolean>> loop -> place -> already recorded
--- @mut out, seen
local function record(src, idx, id, w, out, seen)
    -- the Seq that holds the first index
    local steps = {}
    for _, step in ipairs(w.steps) do
        if type(step) ~= 'string' then
            break
        end
        steps[#steps + 1] = step
    end
    w = { root = w.root, steps = steps }
    local around = ancestors(idx, w.root)
    local key = ('%d.%s'):format(w.root, table.concat(w.steps, '.'))
    -- p: start from the node's parent and walk outwards
    local p = idx.parent[id]
    while p ~= 0 and not around[p] do
        -- not around[p] = loop p is not around the local's original declaration => loop writes to it
        if support.LOOPS[src.nodes[p].tag] then
            seen[p] = seen[p] or {}
            out.writes[p] = out.writes[p] or {}
            if not seen[p][key] then
                seen[p][key] = true
                out.writes[p][#out.writes[p] + 1] = w
            end
        end
        p = idx.parent[p]
    end
end

--- What finding the frames of loops reads.
--- @class FrameState
--- @field src SrcArena
--- @field own Ownership
--- @field res Resolution
--- @field typeinfo TypeInfo
--- @field tt TypeTab

--- Adds the writes under the node `id` to `out`.
--- @param st FrameState
--- @param id NodeId
--- @param out FrameWrite[]
--- @mut out
--- @decrease id
local function body_writes(st, id, out)
    local n = st.src.nodes[id]
    if n.tag == 'Set' then
        for i, t in ipairs(n.targets) do
            local path = st.own.paths[t]
            local idiom = #n.targets == 1 and support.seq_idiom(st.src, t, n.values[i]) or nil
            if path ~= nil and idiom ~= nil then
                out[#out + 1] = { path = { root = path.root, steps = { unpack(path.steps, 1, #path.steps - 1) } }, kind = idiom }
            elseif path ~= nil then
                out[#out + 1] = { path = path, kind = 'set' }
            end
        end
    elseif n.tag == 'Call' then
        -- a `---@mut` argument, which the callee may replace any part of
        for _, a in ipairs(support.call_args(n)) do
            if st.own.paths[a] ~= nil then
                out[#out + 1] = { path = st.own.paths[a], kind = 'set' }
            end
        end
    end
    for _, kid in ipairs(source_nodes.children(n)) do
        body_writes(st, kid, out)
    end
end

--- Works out which field paths of an element's class no write in the loop reaches.
--- @param st FrameState
--- @param ty TypeId element's class, or a field's class when walked into
--- @param reached string[][] field paths that writes reach, relative to `ty`
--- @param prefix string[] path from the element down to `ty`
--- @param out string[][]
--- @mut out
local function kept(st, ty, reached, prefix, out)
    local desc = st.tt.types[ty] --[[@as TypeStruct]]
    for _, f in ipairs(desc.fields) do
        local whole = false
        local below = {}
        for _, r in ipairs(reached) do
            if r[1] == f.name and #r == 1 then
                whole = true
            elseif r[1] == f.name then
                below[#below + 1] = { unpack(r, 2) }
            end
        end
        local path = { unpack(prefix) }
        path[#path + 1] = f.name
        if #below == 0 and not whole then
            out[#out + 1] = path
        elseif not whole and typetab.is_struct(st.tt, f.type) then
            kept(st, f.type, below, path, out)
        end
    end
end

--- Returns whether the places `p` and `w` agree on the steps they both have, so that one holds the
--- other or they are one place.
--- @param p FieldPath
--- @param w FieldPath
--- @return boolean
local function overlaps(p, w)
    if p.root ~= w.root then
        return false
    end
    for i = 1, math.min(#p.steps, #w.steps) do
        if p.steps[i] ~= w.steps[i] then
            return false
        end
    end
    return true
end

--- Returns whether the place `p` is `w`, step by step.
--- @param p FieldPath
--- @param w FieldPath
--- @return boolean
local function same_place(p, w)
    return #p.steps == #w.steps and overlaps(p, w)
end

--- Returns the pushes minus pops on the Seq at `w` of the paths through the statement or block `id` that
--- go on past it: a number when they all have the same, nil when none goes on, as after a `break` or a
--- `return`, and false when they differ or a nested loop resizes the Seq.
--- @param st FrameState
--- @param id NodeId
--- @param w FieldPath
--- @return integer|false|nil
local function growth(st, id, w)
    local n = st.src.nodes[id]
    if n.tag == 'Block' then
        local sum = 0
        for _, s in ipairs(n.statements) do
            local g = growth(st, s, w)
            if g == false or g == nil then
                return g
            end
            sum = sum + g
        end
        return sum
    elseif n.tag == 'Break' or n.tag == 'Return' then
        return nil
    elseif n.tag == 'If' then
        -- the else block, which changes nothing when there is none, then each arm
        --- @type integer|false|nil
        local out = 0
        if n.else_block ~= nil then
            out = growth(st, n.else_block, w)
        end
        for _, arm in ipairs(n.arms) do
            local g = growth(st, (st.src.nodes[arm] --[[@as SrcIfArm]]).body, w)
            if g == false then
                return false
            elseif out == nil then
                out = g
            elseif g ~= nil and g ~= out then
                return false
            end
        end
        return out
    end

    -- a push or pop here, or none, unless a nested loop or block below resizes the Seq
    local writes = {}
    body_writes(st, id, writes)
    local sum = 0
    for _, write in ipairs(writes) do
        if write.kind ~= 'set' and same_place(write.path, w) then
            if n.tag ~= 'Set' then
                return false
            end
            sum = sum + (write.kind == 'push' and 1 or -1)
        end
    end
    return sum
end

--- Returns the Binder of a counting loop's counter and the way it moves: up for an `ipairs` loop and a
--- numeric `for` without a step or with a positive literal one, down with a negative literal one, and
--- nil with a step that isn't a literal. Nil for both for any other loop.
--- @param src SrcArena
--- @param id NodeId the loop
--- @return NodeId|nil counter
--- @return 'up'|'down'|nil way
function M.counter(src, id)
    local n = src.nodes[id]
    if n.tag == 'Forin' then
        return n.names[1], 'up'
    elseif n.tag ~= 'Fornum' then
        return nil, nil
    elseif n.step == nil then
        return n.var, 'up'
    end
    local literal, negative = arena.nonzero_literal(src, n.step)
    if literal == nil then
        return n.var, nil
    end
    return n.var, negative and 'down' or 'up'
end

--- Works out what the loop `id` keeps of the Seq at `w` from the writes of its body. Each write under `w`
--- is one of:
--- - a `set` at `w` or a table above it: the Seq may be replaced, so nothing is kept (nil)
--- - a push or pop at `w`: the length changes
--- - a write below an element: reaches the field path after the element's index, up to the next index
---   (`ps[i].q.on` -> {q, on}, `ps[i].xs[j]` -> {xs}, `ps[i]` -> {} for the whole element)
---
--- Then it keeps the length when nothing resized the Seq (unless it is the `ipairs` loop's own Seq), the
--- elements on entry when every write under `w` was a push, or those left when every one was a pop, the
--- fields that `kept` finds untouched, and the elements the counter hasn't reached when every write
--- under `w` is at the counter's index, `t[i]` or the `ipairs` element. In a counting loop that resizes
--- the Seq, it also keeps its growth when `growth` finds the same for every iteration. Nil when none of
--- these is kept.
--- @param st FrameState
--- @param id NodeId the loop
--- @param w FieldPath the Seq's place, fields only (`ps`, `s.ps`)
--- @param ty TypeId the Seq's type
--- @param body FrameWrite[] writes of the loop's body, and of its condition for `while` and `repeat`
--- @return SeqFrame|nil
local function frame(st, id, w, ty, body)
    local m = #w.steps
    local resized, only_push, only_pop = false, true, true
    local binder, way = M.counter(st.src, id)
    local at_counter = true
    --- @type string[][]
    local reached = {}
    local all_reached = false
    for _, write in ipairs(body) do
        local p = write.path
        local within = overlaps(p, w)
        if within and #p.steps <= m and write.kind == 'set' then
            -- the Seq, or a table holding it, may be replaced
            return nil
        elseif within and #p.steps == m then
            resized = true
            only_push = only_push and write.kind == 'push'
            only_pop = only_pop and write.kind == 'pop'
        elseif within then
            -- an element, or a field path below one, up to the next index
            local rest = {}
            for i = m + 2, #p.steps do
                if type(p.steps[i]) ~= 'string' then
                    break
                end
                rest[#rest + 1] = p.steps[i] --[[@as string]]
            end
            all_reached = all_reached or #rest == 0
            reached[#reached + 1] = rest
            only_push = false
            only_pop = false
            -- the key is the counter itself, or the `ipairs` element's, which is its Binder
            local key = p.steps[m + 1] --[[@as NodeId]]
            local k = st.src.nodes[key]
            local named = k.tag == 'Id' and st.res.decl[key] or (k.tag == 'Binder' and key or nil)
            at_counter = at_counter and named == binder
        end
    end
    local elem = typetab.elem(st.tt, ty)
    --- @type string[][]
    local fields = {}
    if not all_reached and typetab.is_struct(st.tt, elem) then
        kept(st, elem, reached, {}, fields)
    end
    -- an `ipairs` loop's own Seq has its length as a generated invariant already
    local iterated = st.own.iterated[id]
    local own = iterated ~= nil and same_place(iterated, w)
    local length = not resized and not own
    --- @type 'push'|'pop'|nil
    local prefix = nil
    if resized and only_push then
        prefix = 'push'
    elseif resized and only_pop then
        prefix = 'pop'
    end
    local unreached = at_counter and not resized and way or nil
    local grows = nil
    if resized and way ~= nil then
        local loop = st.src.nodes[id] --[[@as SrcFornum|SrcForin]]
        grows = growth(st, loop.body, w) or nil
    end
    if not length and prefix == nil and #fields == 0 and unreached == nil and grows == nil then
        return nil
    end
    return { path = w, ty = ty, length = length, prefix = prefix, fields = fields, unreached = unreached, growth = grows }
end

--- Returns the frames of the Seqs among the places `ws` that the loop `id` writes.
--- @param st FrameState
--- @param id NodeId
--- @param ws FieldPath[]
--- @return SeqFrame[]
local function frames_of(st, id, ws)
    local loop = st.src.nodes[id] --[[@as SrcWhile|SrcRepeat|SrcFornum|SrcForin]]
    local body = {}
    body_writes(st, loop.body, body)
    -- a condition runs in every iteration
    if loop.tag == 'Repeat' or loop.tag == 'While' then
        body_writes(st, loop.cond, body)
    end
    local out = {}
    for _, w in ipairs(ws) do
        -- a written place has only fields
        local ty = st.typeinfo.types[w.root]
        for _, f in ipairs(w.steps) do
            ty = assert(typetab.field(st.tt, ty, f --[[@as string]])).type
        end
        local f = typetab.is_seq(st.tt, ty) and frame(st, id, w, ty, body) or nil
        if f ~= nil then
            out[#out + 1] = f
        end
    end
    return out
end

--- Finds the places that the loops in marked code write: the targets of assignments, and the arguments
--- of `---@mut` parameters. Then finds what each loop keeps of the Seqs among them.
--- @param src SrcArena
--- @param own Ownership
--- @param idx NodeIndex
--- @param res Resolution
--- @param typeinfo TypeInfo
--- @param tt TypeTab
--- @return Effects
function M.run(src, own, idx, res, typeinfo, tt)
    --- @type Effects
    local out = { writes = {}, frames = {} }
    --- @type table<NodeId, table<string, boolean>>
    local seen = {}
    for _, id in ipairs(idx.by_tag.Set or {}) do
        local n = src.nodes[id] --[[@as SrcSet]]
        for _, t in ipairs(n.targets) do
            -- nil for a global, and in unmarked code
            if own.paths[t] ~= nil then
                record(src, idx, id, own.paths[t], out, seen)
            end
        end
    end
    for _, id in ipairs(idx.by_tag.Call or {}) do
        local n = src.nodes[id] --[[@as SrcCall]]
        for _, a in ipairs(support.call_args(n)) do
            if own.paths[a] ~= nil then
                record(src, idx, id, own.paths[a], out, seen)
            end
        end
    end

    --- @type FrameState
    local st = { src = src, own = own, res = res, typeinfo = typeinfo, tt = tt }
    for id = 1, #src.nodes do
        if out.writes[id] ~= nil then
            local frames = frames_of(st, id, out.writes[id])
            out.frames[id] = #frames > 0 and frames or nil
        end
    end
    return out
end

return M
