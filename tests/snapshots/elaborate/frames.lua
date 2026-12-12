-- How a loop keeps what it can't change of each Seq that it writes. It holds the Seq's value on entry,
-- and its generated invariants compare the Seq with it: the length, each element's kept fields, the
-- elements that the counter hasn't reached when the body writes only at its index, and the elements on
-- entry when the body only pushes, or those left when it only pops. They are checked on entry and after each iteration, and assumed at
-- the head.

---@class elaborate.frames.Q
---@field on boolean
---@field n integer

---@class elaborate.frames.P
---@field x integer
---@field q elaborate.frames.Q

---@clavius begin

---@param ps elaborate.frames.P[]
---@mut ps
local function f(ps)
    -- the length, `x` and `q.n`, and the elements from `i` on
    for i = 1, 2 do
        ps[i].q.on = true
    end
    -- the elements on entry
    for i = 1, 2 do
        ps[#ps + 1] = { x = i, q = { on = false, n = 0 } }
    end
    -- the elements on entry that are left, and `x` and `q`
    for i = 1, 2 do
        ps[#ps] = nil
    end
end

---@clavius end
