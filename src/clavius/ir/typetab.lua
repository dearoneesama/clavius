-- Interned types. A run has one type table, which holds each distinct type once, so passes compare
-- types as integers and side tables hold ids. A class's type is its declaration's (nominal). The scalar
-- types have fixed ids:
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

--- A class's type: a record of named fields.
--- @class TypeStruct
--- @field tag 'struct'
--- @field name string the class's name
--- @field class NodeId its ClvClass
--- @field fields TypeField[] in declaration order

--- @class TypeField
--- @field name string
--- @field type TypeId

--- @alias TypeDesc TypeScalar | TypeStruct

--- @class TypeTab
--- @field types TypeDesc[] each type by its id
--- @field ids table<string, TypeId> the id of each type by its key

local M = {}

M.INT53 = 1
M.INT = 2
M.NAT = 3
M.BOOLEAN = 4

--- The largest `int53`. The type's range is ±2^53 with both bounds included.
M.INT53_MAX = '9007199254740992'
M.INT53_MAX_HEX = '20000000000000'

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
    if desc.tag == 'struct' then
        return ('class %d'):format(desc.class)
    end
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

--- Returns whether a type is a class's.
--- @param tt TypeTab
--- @param id TypeId
--- @return boolean
function M.is_struct(tt, id)
    return tt.types[id].tag == 'struct'
end

--- Returns the field of a class's type that has this name, or nil when it has none.
--- @param tt TypeTab
--- @param id TypeId
--- @param name string
--- @return TypeField|nil
function M.field(tt, id, name)
    local desc = tt.types[id]
    if desc.tag ~= 'struct' then
        return nil
    end
    for _, f in ipairs(desc.fields) do
        if f.name == name then
            return f
        end
    end
end

--- Returns a type as annotations write it, for messages and dumps.
--- @param tt TypeTab
--- @param id TypeId
--- @return string
function M.text(tt, id)
    return tt.types[id].name
end

return M
