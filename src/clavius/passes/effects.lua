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
-- since the index may differ in each iteration.

--- @class Effects
--- @field writes table<NodeId, FieldPath[]> what each loop in marked code writes of the locals declared outside it: what assignments write, then calls

local M = {}

-- the loops that marked code may have
local LOOPS = { While = true, Repeat = true, Fornum = true }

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
--- @mut out
--- @mut seen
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
        if LOOPS[src.nodes[p].tag] then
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

--- Finds the places that the loops in marked code write: the targets of assignments, and the arguments
--- of `---@mut` parameters.
--- @param src SrcArena
--- @param own Ownership
--- @param idx NodeIndex
--- @return Effects
function M.run(src, own, idx)
    --- @type Effects
    local out = { writes = {} }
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
        for _, a in ipairs(n.args) do
            if own.paths[a] ~= nil then
                record(src, idx, id, own.paths[a], out, seen)
            end
        end
    end
    return out
end

return M
