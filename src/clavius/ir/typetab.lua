-- Interned types. A run has one type table, which holds each distinct type once, so passes compare
-- types as integers and side tables hold ids. A class's type is its declaration's (nominal), and a Seq's
-- is its element type's. A type that Clavius can't verify is opaque: its values may be held and passed,
-- but nothing about them is known. The scalar types have fixed ids:
--
--   local tt = typetab.new()
--   typetab.text(tt, typetab.INT53) -- 'int53'
--   typetab.text(tt, typetab.seq(tt, typetab.INT53, node)) -- 'int53[]'

--- An index into a type table.
--- @alias TypeId integer

--- A number, boolean or string type. `Int` and `Nat` are mathematical integers, and `uint8` a byte,
--- which only spec and proof code hold.
--- @class TypeScalar
--- @field tag 'scalar'
--- @field name 'int53' | 'Int' | 'Nat' | 'boolean' | 'string' | 'uint8'

--- A class's type: a record of named fields. Every value of a frozen class is frozen, and so is
--- every value in a frozen field.
--- @class TypeStruct
--- @field tag 'struct'
--- @field name string the class's name
--- @field class NodeId its ClvClass
--- @field fields TypeField[] in declaration order
--- @field frozen boolean whether the class is `---@frozen`

--- @class TypeField
--- @field name string
--- @field type TypeId
--- @field frozen boolean whether the class names it in a `---@frozen`

--- A Seq's type: a dense array of elements of one type, indexed from 1.
--- @class TypeSeq
--- @field tag 'seq'
--- @field name string as messages write it, such as `int53[]`
--- @field elem TypeId
--- @field node NodeId the type expression that first named it, where its declarations point

--- A type whose values verified code holds without knowing anything about them, such as `thread`. A
--- class is opaque by its declaration, and any other type by how it is written. An opaque class's
--- `feature` is the `E-unsupported-feature` key of what makes it opaque.
--- @class TypeOpaque
--- @field tag 'opaque'
--- @field name string as messages write it
--- @field class NodeId|nil the ClvClass of an opaque class
--- @field node NodeId the ClvClass, or the type expression or literal that first named it
--- @field feature string|nil for a class, why it is opaque
--- @field at NodeId|nil for a class, the node that has that feature
--- @field frozen boolean whether it is a `---@frozen` class

--- @alias TypeDesc TypeScalar | TypeStruct | TypeSeq | TypeOpaque

--- @class TypeTab
--- @field types TypeDesc[] each type by its id
--- @field ids table<string, TypeId> the id of each type by its key

local M = {}

M.INT53 = 1
M.INT = 2
M.NAT = 3
M.BOOLEAN = 4
M.STRING = 5
M.UINT8 = 6

--- The largest `int53`. The type's range is ±2^53 with both bounds included.
M.INT53_MAX = '9007199254740992'
M.INT53_MAX_HEX = '20000000000000'

--- The largest length of a Seq that exec code holds.
M.SEQ_LEN_MAX = '201326592' -- 2^27 + 2^26 or LJ_MAX_ASIZE - 1 + 2^LJ_MAX_HBITS

--- The largest length of a string that exec code holds.
M.STRING_LEN_MAX = '2147483391' -- 2^31 - 257 or LJ_MAX_STR - 1

--- The largest `uint8`.
M.UINT8_MAX = '255'

--- The smallest and largest 32-bit integers.
M.INT32_MIN = '-2147483648'
M.INT32_MAX = '2147483647'

--- The integer types.
--- @type table<TypeId, boolean>
M.INTEGERS = { [M.INT53] = true, [M.INT] = true, [M.NAT] = true, [M.UINT8] = true }

--- The types that only spec and proof code may hold.
--- @type table<TypeId, boolean>
M.GHOST = { [M.INT] = true, [M.NAT] = true, [M.UINT8] = true }

--- Returns the key that tells a type apart from every other.
--- @param desc TypeDesc
--- @return string
local function key(desc)
    if desc.tag == 'struct' then
        return ('class %d'):format(desc.class)
    elseif desc.tag == 'seq' then
        return ('seq %d'):format(desc.elem)
    elseif desc.tag == 'opaque' and desc.class ~= nil then
        return ('opaque class %d'):format(desc.class)
    elseif desc.tag == 'opaque' then
        return 'opaque ' .. desc.name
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
    for _, name in ipairs { 'int53', 'Int', 'Nat', 'boolean', 'string', 'uint8' } do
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

--- Returns whether a type is a Seq's.
--- @param tt TypeTab
--- @param id TypeId
--- @return boolean
function M.is_seq(tt, id)
    return tt.types[id].tag == 'seq'
end

--- Returns whether a type's values are sequences of elements. A Seq's are, and a string's elements
--- are its bytes.
--- @param tt TypeTab
--- @param id TypeId
--- @return boolean
function M.has_elems(tt, id)
    return id == M.STRING or tt.types[id].tag == 'seq'
end

--- Returns whether a type is a Seq's or a string's, or holds one in a field or element: whether the
--- platform's length bound is part of what its exec values promise.
--- @param tt TypeTab
--- @param id TypeId
--- @return boolean
function M.holds_length(tt, id)
    return M.holds(tt, id, 'seq') or M.holds(tt, id, 'string')
end

--- Returns whether a type is of the kind `tag`, such as `seq`, or holds one in a field or element.
--- @param tt TypeTab
--- @param id TypeId
--- @param tag 'seq' | 'opaque' | 'string'
--- @return boolean
function M.holds(tt, id, tag)
    local desc = tt.types[id]
    if desc.tag == tag or (tag == 'string' and id == M.STRING) then
        return true
    elseif desc.tag == 'seq' then
        return M.holds(tt, desc.elem, tag)
    elseif desc.tag ~= 'struct' then
        return false
    end
    for _, f in ipairs(desc.fields) do
        if M.holds(tt, f.type, tag) then
            return true
        end
    end
    return false
end

--- Returns whether a value of a type may hold a frozen table: it is a frozen class's, or has a frozen
--- field, or holds a value that does.
--- @param tt TypeTab
--- @param id TypeId
--- @return boolean
function M.holds_frozen(tt, id)
    local desc = tt.types[id]
    if M.is_frozen(tt, id) then
        return true
    elseif desc.tag == 'seq' then
        return M.holds_frozen(tt, desc.elem)
    elseif desc.tag ~= 'struct' then
        return false
    end
    for _, f in ipairs(desc.fields) do
        if f.frozen or M.holds_frozen(tt, f.type) then
            return true
        end
    end
    return false
end

--- Returns whether a type is opaque.
--- @param tt TypeTab
--- @param id TypeId
--- @return boolean
function M.is_opaque(tt, id)
    return tt.types[id].tag == 'opaque'
end

--- Returns whether a type's values may be tables: a class's, a Seq's, or an opaque type's.
--- @param tt TypeTab
--- @param id TypeId
--- @return boolean
function M.is_table(tt, id)
    local tag = tt.types[id].tag
    return tag == 'struct' or tag == 'seq' or tag == 'opaque'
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

--- Returns the type of a Seq of `elem`, adding it to the table the first time. `node` is the type
--- expression that names it.
--- @param tt TypeTab
--- @param elem TypeId
--- @param node NodeId
--- @mut tt
--- @return TypeId
function M.seq(tt, elem, node)
    local name = M.text(tt, elem) .. '[]'
    return M.intern(tt, { tag = 'seq', name = name, elem = elem, node = node })
end

--- Returns the opaque type written `name`, adding it to the table the first time. `node` is the type
--- expression or literal that names it.
--- @param tt TypeTab
--- @param name string
--- @param node NodeId
--- @mut tt
--- @return TypeId
function M.opaque(tt, name, node)
    return M.intern(tt, { tag = 'opaque', name = name, node = node, frozen = false })
end

--- Returns the opaque type of the class `class`, named `name`, adding it to the table the first time with
--- the `feature` of the node `at` that makes it opaque, and whether the class is `frozen`.
--- @param tt TypeTab
--- @param class NodeId
--- @param name string
--- @param feature string
--- @param at NodeId
--- @param frozen boolean
--- @mut tt
--- @return TypeId
function M.opaque_class(tt, class, name, feature, at, frozen)
    local desc = { tag = 'opaque', name = name, class = class, node = class, feature = feature, at = at, frozen = frozen }
    return M.intern(tt, desc)
end

--- Returns whether every value of a type is frozen: whether it is a `---@frozen` class's.
--- @param tt TypeTab
--- @param id TypeId
--- @return boolean
function M.is_frozen(tt, id)
    local desc = tt.types[id]
    return (desc.tag == 'struct' or desc.tag == 'opaque') and desc.frozen == true
end

--- Returns the element type of a Seq's type, or `uint8` for a string.
--- @param tt TypeTab
--- @param id TypeId
--- @return TypeId
function M.elem(tt, id)
    if id == M.STRING then
        return M.UINT8
    end
    local desc = tt.types[id] --[[@as TypeSeq]]
    return assert(desc.elem, 'typetab: no Seq type')
end

--- Returns a type as annotations write it, for messages and dumps.
--- @param tt TypeTab
--- @param id TypeId
--- @return string
function M.text(tt, id)
    return tt.types[id].name
end

return M
