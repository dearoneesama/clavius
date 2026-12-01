---@meta host

-- Host functions that extern_tables_failures.lua calls, on a class declared here.

host = {}

---@class verify.extern_tables_failures.Vec
---@field x integer
---@field y integer

---@extern
---@return verify.extern_tables_failures.Vec
---@post result.x == 0
function host.spawn() end

---@extern
---@param v verify.extern_tables_failures.Vec
---@mut v
---@pre v.x < 1000 and v.x > -1000
---@post v.x == old(v).x + 1 and v.y == old(v).y
function host.nudge(v) end

---@extern
---@param v verify.extern_tables_failures.Vec
---@return integer
---@post result == v.x
function host.read(v) end
