-- Interned types. A run has one type table, which holds each distinct type once, so passes compare
-- types as integers and side tables hold ids. The scalar types have fixed ids:
--
--   local tt = typetab.new()
--   typetab.text(tt, typetab.INT53) -- 'int53'

--- An index into a type table.
--- @alias TypeId integer

--- A number or boolean type. `Int` and `Nat` are mathematical integers, which only spec and proof code
--- hold.
--- @class TypeScalar
--- @field tag 'scalar'
--- @field name 'int53' | 'Int' | 'Nat' | 'boolean'

--- @alias TypeDesc TypeScalar

--- @class TypeTab
--- @field types TypeDesc[] each type by its id
--- @field ids table<string, TypeId> the id of each type by its key

local M = {}

M.INT53 = 1
M.INT = 2
M.NAT = 3
M.BOOLEAN = 4

--- The integer types.
--- @type table<TypeId, boolean>
M.INTEGERS = { [M.INT53] = true, [M.INT] = true, [M.NAT] = true }

--- The types that only spec and proof code may hold.
--- @type table<TypeId, boolean>
M.GHOST = { [M.INT] = true, [M.NAT] = true }

--- Returns the key that tells a type apart from every other.
--- @param desc TypeDesc
--- @return string
local function key(desc)
    return desc.name
end

--- Returns the id of a type, adding it to the table the first time.
--- @param tt TypeTab
--- @param desc TypeDesc
--- @mut tt
--- @return TypeId
function M.intern(tt, desc)
    local k = key(desc)
    local id = tt.ids[k]
    if id == nil then
        id = #tt.types + 1
        tt.types[id] = desc
        tt.ids[k] = id
    end
    return id
end

--- Makes a type table that holds the scalar types at their fixed ids.
--- @return TypeTab
function M.new()
    --- @type TypeTab
    local tt = { types = {}, ids = {} }
    for _, name in ipairs { 'int53', 'Int', 'Nat', 'boolean' } do
        M.intern(tt, { tag = 'scalar', name = name })
    end
    return tt
end

--- Returns the id of the scalar type with this name, or nil when no scalar type has it.
--- @param tt TypeTab
--- @param name string
--- @return TypeId|nil
function M.scalar(tt, name)
    return tt.ids[name]
end

--- Returns a type as annotations write it, for messages and dumps.
--- @param tt TypeTab
--- @param id TypeId
--- @return string
function M.text(tt, id)
    return tt.types[id].name
end

return M
