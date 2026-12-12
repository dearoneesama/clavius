-- An array that a trusted function returns crosses the boundary.
---@clavius begin

---@unsafe
---@return integer[]
local function load()
    return {}
end

---@return integer
local function count()
    local t = load()
    return #t
end

---@clavius end
