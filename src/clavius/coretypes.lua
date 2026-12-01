-- The coretypes stage: the core declarations for the class types in use, and the names and facts that
-- the units use for types. Each class's type is a record with one constructor, which a RecordDecl
-- declares. A type's fact is what it promises about a value beyond its sort, and a class whose fields
-- promise something gets a predicate for that, defined by an axiom:
--
--   ---@class P
--   ---@field x integer
--   ---@field q Q        -- with `---@field on boolean`
--
-- becomes
--
--   (RecordDecl Q$ Q$mk [(VarDecl Q$.on bool)])
--   (RecordDecl P$ P$mk [(VarDecl P$.x int) (VarDecl P$.q Q$)])
--   (FunDecl P$wf [(VarDecl v P$)] bool)
--   (Axiom (Forall [(VarDecl v P$)] [(Trigger [(App P$wf [(Var v)])])]
--     (BinOp == (App P$wf [(Var v)]) (int53 (Field P$.x (Var v))))))
--
-- where `(int53 e)` stands for ranges. Q promises nothing, so it has no predicate.

local arena = require 'clavius.ir.arena'
local typetab = require 'clavius.ir.typetab'

local M = {}

--- Returns the core sort of a type.
--- @param tt TypeTab
--- @param ty TypeId
--- @return string
function M.sort(tt, ty)
    if ty == typetab.BOOLEAN then
        return 'bool'
    elseif typetab.is_struct(tt, ty) then
        return typetab.text(tt, ty) .. '$'
    end
    assert(typetab.INTEGERS[ty], 'coretypes: a type with no sort')
    return 'int'
end

--- Returns the name of a class type's constructor.
--- @param tt TypeTab
--- @param ty TypeId
--- @return string
function M.ctor(tt, ty)
    return typetab.text(tt, ty) .. '$mk'
end

--- Returns the core name of a class type's field.
--- @param tt TypeTab
--- @param ty TypeId
--- @param name string
--- @return string
function M.field(tt, ty, name)
    return ('%s$.%s'):format(typetab.text(tt, ty), name)
end

--- Returns whether a value of type `ty` satisfies a fact that not every value of its sort does, which
--- `fact` gives.
--- @param tt TypeTab
--- @param ty TypeId|nil
--- @return boolean
function M.has_fact(tt, ty)
    if ty == typetab.INT53 or ty == typetab.NAT then
        return true
    elseif ty == nil or not typetab.is_struct(tt, ty) then
        return false
    end
    local desc = tt.types[ty] --[[@as TypeStruct]]
    for _, f in ipairs(desc.fields) do
        if M.has_fact(tt, f.type) then
            return true
        end
    end
    return false
end

--- Returns the term `-2^53 <= t and t <= 2^53`.
--- @param core CoreArena
--- @param t NodeId
--- @param span Span
--- @mut core
--- @return NodeId
function M.is_int53(core, t, span)
    local lo = arena.add_core(core, { tag = 'Int', text = '-' .. typetab.INT53_MAX }, span)
    local hi = arena.add_core(core, { tag = 'Int', text = typetab.INT53_MAX }, span)
    local above = arena.add_core(core, { tag = 'BinOp', op = '<=', lhs = lo, rhs = t }, span)
    local below = arena.add_core(core, { tag = 'BinOp', op = '<=', lhs = t, rhs = hi }, span)
    return arena.add_core(core, { tag = 'BinOp', op = 'and', lhs = above, rhs = below }, span)
end

--- Returns the name of a class type's predicate.
--- @param tt TypeTab
--- @param ty TypeId
--- @return string
local function predicate_name(tt, ty)
    return typetab.text(tt, ty) .. '$wf'
end

--- Returns the fact that the value `t` of type `ty` satisfies, or nil when every value of its sort does:
--- an `int53` is within ±2^53, a `Nat` is non-negative, and a class's value satisfies its predicate.
--- @param core CoreArena
--- @param tt TypeTab
--- @param ty TypeId|nil
--- @param t NodeId
--- @param span Span
--- @mut core
--- @return NodeId|nil
function M.fact(core, tt, ty, t, span)
    if not M.has_fact(tt, ty) then
        return nil
    end
    --- @cast ty TypeId
    if ty == typetab.INT53 then
        return M.is_int53(core, t, span)
    elseif ty == typetab.NAT then
        local zero = arena.add_core(core, { tag = 'Int', text = '0' }, span)
        return arena.add_core(core, { tag = 'BinOp', op = '<=', lhs = zero, rhs = t }, span)
    end
    return arena.add_core(core, { tag = 'App', fn = predicate_name(tt, ty), args = { t } }, span)
end

--- Adds the predicate of a class type whose fields promise something: a FunDecl, and the axiom that it
--- holds exactly when the fact of each field's type holds of the field.
--- @param core CoreArena
--- @param decls NodeId[]
--- @param tt TypeTab
--- @param ty TypeId
--- @param span Span
--- @mut core
--- @mut decls
local function predicate(core, decls, tt, ty, span)
    local sort = M.sort(tt, ty)
    local name = predicate_name(tt, ty)
    local param = arena.add_core(core, { tag = 'VarDecl', name = 'v', sort = sort }, span)
    decls[#decls + 1] = arena.add_core(core, { tag = 'FunDecl', name = name, params = { param }, sort = 'bool' }, span)
    local v = arena.add_core(core, { tag = 'Var', name = 'v' }, span)
    local body = nil
    local desc = tt.types[ty] --[[@as TypeStruct]]
    for _, f in ipairs(desc.fields) do
        local value = arena.add_core(core, { tag = 'Field', name = M.field(tt, ty, f.name), record = v }, span)
        local fact = M.fact(core, tt, f.type, value, span)
        if fact ~= nil and body ~= nil then
            body = arena.add_core(core, { tag = 'BinOp', op = 'and', lhs = body, rhs = fact }, span)
        elseif fact ~= nil then
            body = fact
        end
    end
    local app = arena.add_core(core, { tag = 'App', fn = name, args = { v } }, span)
    local defined = arena.add_core(core, { tag = 'BinOp', op = '==', lhs = app, rhs = assert(body) }, span)
    local trigger = arena.add_core(core, { tag = 'Trigger', terms = { app } }, span)
    local bound = arena.add_core(core, { tag = 'VarDecl', name = 'v', sort = sort }, span)
    local for_all = arena.add_core(core, { tag = 'Forall', vars = { bound }, triggers = { trigger }, body = defined }, span)
    decls[#decls + 1] = arena.add_core(core, { tag = 'Axiom', cond = for_all }, span)
end

--- Declares the class types of the run's type table in the run's core arena, each where its class is: a
--- RecordDecl for each, then the predicates. Returns the RecordDecl, FunDecl and Axiom nodes.
--- @param src SrcArena
--- @param tt TypeTab
--- @param core CoreArena
--- @mut core
--- @return NodeId[] decls
function M.run(src, tt, core)
    --- @type NodeId[]
    local decls = {}
    local structs = {}
    for ty, desc in ipairs(tt.types) do
        if desc.tag == 'struct' then
            structs[#structs + 1] = ty
            local span = src.spans[desc.class]
            local fields = {}
            for i, f in ipairs(desc.fields) do
                fields[i] = arena.add_core(core, { tag = 'VarDecl', name = M.field(tt, ty, f.name), sort = M.sort(tt, f.type) }, span)
            end
            local record = { tag = 'RecordDecl', name = M.sort(tt, ty), ctor = M.ctor(tt, ty), fields = fields }
            decls[#decls + 1] = arena.add_core(core, record, span)
        end
    end
    for _, ty in ipairs(structs) do
        if M.has_fact(tt, ty) then
            local desc = tt.types[ty] --[[@as TypeStruct]]
            predicate(core, decls, tt, ty, src.spans[desc.class])
        end
    end
    return decls
end

return M
