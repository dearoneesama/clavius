-- with: stdlib
-- How string functions lower: each is a call of its shipped spec, in either form, and a method call
-- passes its receiver first. A call takes the declaration with as many parameters, and a negative
-- index goes to the spec as it is.
---@clavius begin

---@param s string
---@return integer
local function second(s)
    return s:byte(2)
end

---@param s string
---@return string
local function last(s)
    return string.sub(s, -3) .. s:sub(1, -2)
end

---@clavius end
