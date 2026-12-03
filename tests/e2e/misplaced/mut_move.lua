---@class misplaced.mut_move.P
---@field x integer
---@field q misplaced.mut_move.Q
---@field r misplaced.mut_move.Q

---@class misplaced.mut_move.Q
---@field on boolean

---@clavius begin
---@param p misplaced.mut_move.P
---@mut p
---@move p
--! E-misplaced-directive
local function f(p) end
---@clavius end
