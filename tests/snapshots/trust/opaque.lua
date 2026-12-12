-- A value of a type that Clavius doesn't verify is trusted only to be in one place, even as an element
-- of an array that a caller outside verification passes.
---@clavius begin
---@param xs thread[]
---@return integer
local function count(xs)
    return #xs
end
---@clavius end
