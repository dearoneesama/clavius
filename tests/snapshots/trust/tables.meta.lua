---@meta host

-- Host functions that tables.lua calls, and a class that it uses from here.

host = {}

---@class trust.tables.Vec
---@field x integer

---@extern
---@return trust.tables.Vec
function host.spawn() end

---@extern
---@param v trust.tables.Vec
---@mut v
function host.nudge(v) end

---@extern
---@param v trust.tables.Vec
---@return integer
function host.length(v) end
