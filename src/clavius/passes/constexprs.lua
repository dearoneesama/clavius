-- The constexprs pass: the value of each constant, which marked code and contracts may read from any
-- unit, and which other passes use to tell which way a condition goes.
--
--   local N = 10
--   local M = N * 2 + 1      -- 21
--   local ON = M > N         -- true
--   local LIMIT = 1
--   LIMIT = 2                -- LIMIT is no constant, since an assignment targets it
--
-- A constant is a local outside spec functions, at any depth, that no assignment targets, and whose
-- initializer is a constant expression: an integer or boolean literal, a constant declared above it,
-- or `-`, `+`, `*`, a comparison, `not`, `and` or `or` of constant expressions. Its value is the one
-- LuaJIT computes, so an expression with a step that reaches ±2^53, where doubles stop being exact,
-- has none. Within that bound it is also the exact value that ghost code means.

local diag = require 'clavius.ir.diag'
local source_nodes = require 'clavius.ir.source_nodes'
local typetab = require 'clavius.ir.typetab'
local types = require 'clavius.passes.types'

--- The value of a constant expression: an integer or a boolean.
--- @alias ConstValue number|boolean

--- @class Constexprs
--- @field values table<NodeId, ConstValue> the value of each constant, by its Binder

local M = {}

-- every integer strictly within this bound is exact in a double, and so is each sum, difference or
-- product of two of them that stays within it
local INT53_BOUND = assert(tonumber(typetab.INT53_MAX))

--- Returns an integer if it is strictly within ±2^53, or nil.
--- @param v number
--- @return number|nil
local function exact(v)
    if -INT53_BOUND < v and v < INT53_BOUND then
        return v
    end
    return nil
end

--- @type table<string, fun(a: number, b: number): ConstValue|nil>
local NUMBER_OPS = {
    add = function(a, b)
        return exact(a + b)
    end,
    sub = function(a, b)
        return exact(a - b)
    end,
    mul = function(a, b)
        return exact(a * b)
    end,
    lt = function(a, b)
        return a < b
    end,
    le = function(a, b)
        return a <= b
    end,
    gt = function(a, b)
        return a > b
    end,
    ge = function(a, b)
        return a >= b
    end,
}

--- Returns the value of a constant expression, or nil when `id` is no constant expression.
--- @param src SrcArena
--- @param res Resolution
--- @param values table<NodeId, ConstValue> the constants' values
--- @param id NodeId
--- @decrease id
--- @return ConstValue|nil
function M.eval(src, res, values, id)
    local n = src.nodes[id]
    if n.tag == 'Literal' and n.kind == 'number' and types.number_type(n.text) == 'int53' then
        return assert(tonumber(n.text))
    elseif n.tag == 'Literal' and (n.kind == 'true' or n.kind == 'false') then
        return n.kind == 'true'
    elseif n.tag == 'Id' then
        return values[res.decl[id] or 0]
    elseif n.tag == 'Paren' then
        return M.eval(src, res, values, n.expr)
    elseif n.tag == 'UnOp' then
        local v = M.eval(src, res, values, n.arg)
        if n.op == 'unm' and type(v) == 'number' then
            return -v
        elseif n.op == 'not' and type(v) == 'boolean' then
            return not v
        end
        return nil
    elseif n.tag ~= 'BinOp' then
        return nil
    end
    local a = M.eval(src, res, values, n.lhs)
    local b = M.eval(src, res, values, n.rhs)
    if a == nil or b == nil or type(a) ~= type(b) then
        return nil
    elseif n.op == 'eq' or n.op == 'ne' then
        return (a == b) == (n.op == 'eq')
    elseif type(a) == 'boolean' and n.op == 'and' then
        return a and b
    elseif type(a) == 'boolean' and n.op == 'or' then
        return a or b
    elseif type(a) == 'number' and NUMBER_OPS[n.op] then
        return NUMBER_OPS[n.op](a --[[@as number]], b --[[@as number]])
    end
    return nil
end

--- Folds the constants among the `local`s at or below a node, in evaluation order, so that each
--- initializer sees the constants declared above it.
--- @param src SrcArena
--- @param res Resolution
--- @param values table<NodeId, ConstValue>
--- @param id NodeId
--- @decrease id
--- @mut values
local function fold(src, res, values, id)
    local n = src.nodes[id]
    -- every local of a spec function has a value, so its constants would decide nothing
    if n.tag == 'ClvSpec' then
        return
    elseif n.tag == 'Local' then
        for i, b in ipairs(n.names) do
            local v = n.values[i]
            if v ~= nil and not res.assigned[b] then
                values[b] = M.eval(src, res, values, v)
            end
        end
    end
    for _, kid in ipairs(source_nodes.children(n)) do
        fold(src, res, values, kid)
    end
end

--- Finds the constants of a resolved file, and reports each read in marked code of a local from outside
--- its unit that is not constant.
--- @param src SrcArena
--- @param root NodeId
--- @param res Resolution
--- @return Constexprs
--- @return Diag[] diags
function M.run(src, root, res)
    --- @type Constexprs
    local out = { values = {} }
    local diags = {}
    fold(src, res, out.values, root)
    for _, r in ipairs(res.outer_reads) do
        if out.values[r.binder] == nil then
            diags[#diags + 1] = diag.at_node('E-unsupported-feature', r.id, { 'outer-local' })
        end
    end
    return out, diags
end

return M
