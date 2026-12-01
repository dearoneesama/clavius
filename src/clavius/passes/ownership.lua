-- The ownership pass: keeps every table that exec code holds at one place in a tree, so that tables
-- can be values. A caller lends each table parameter, which the function writes only when it is
-- `---@mut`, and never stores, returns or replaces. A `---@mut` argument is a place that the caller
-- may write, and shares no table with another argument.
--
--   ---@param a P
--   ---@param b P
--   ---@mut a
--   local function f(a, b)
--       a.x = b.x     -- writes through `a`
--       b.x = 1       -- rejected: `b` is lent read-only
--       a.q = b.q     -- rejected: `b.q` would be in two places
--       return b      -- rejected: the caller still owns `b`
--   end
--
--   f(s, s.q)         -- rejected when `s.q` is a table: `f` writes `s`, which holds it

local arena = require 'clavius.ir.arena'
local diag = require 'clavius.ir.diag'
local typetab = require 'clavius.ir.typetab'

--- A place that holds a table or a value: a local or parameter, and the fields from it to the place.
--- @class FieldPath
--- @field root NodeId the Binder of the local or parameter
--- @field steps string[] the field names from the root, outermost first

--- What a table value is to the rules: a fresh table, from a constructor or a call, or one at a path.
--- @class TableOrigin
--- @field path FieldPath|nil nil for a fresh table
--- @field param boolean whether the path starts at a parameter
--- @field mut boolean whether that parameter is `---@mut`

--- @class Ownership
--- @field paths table<NodeId, FieldPath> the place that each assignment target in marked code names, and each argument of a `---@mut` parameter in exec code

--- @class OwnershipState
--- @field src SrcArena
--- @field idx NodeIndex
--- @field res Resolution
--- @field typeinfo TypeInfo
--- @field tt TypeTab
--- @field out Ownership
--- @field diags Diag[]

local M = {}

--- @param st OwnershipState
--- @param code DiagCode
--- @param id NodeId
--- @param key string
--- @param related NodeId[]|nil the other nodes it points at
--- @mut st
local function report(st, code, id, key, related)
    st.diags[#st.diags + 1] = diag.at_node(code, id, { key }, related)
end

--- Returns whether a node is exec code: marked code that isn't ghost code or a contract.
--- @param st OwnershipState
--- @param id NodeId
--- @return boolean
local function is_exec(st, id)
    return st.idx.unit[id] ~= 0 and st.idx.ghost[id] == 0
end

--- Returns whether the value of an expression is a table.
--- @param st OwnershipState
--- @param id NodeId
--- @return boolean
local function is_table(st, id)
    local ty = st.typeinfo.types[id]
    return ty ~= nil and typetab.is_struct(st.tt, ty)
end

--- Returns the path that an expression names, through fields and parentheses, or nil when it names none.
--- @param st OwnershipState
--- @param id NodeId
--- @decrease id
--- @return FieldPath|nil
function M.path_of(st, id)
    local n = st.src.nodes[id]
    if n.tag == 'Paren' then
        return M.path_of(st, n.expr)
    elseif n.tag == 'Id' and st.res.decl[id] ~= nil then
        return { root = st.res.decl[id], steps = {} }
    elseif n.tag == 'Index' then
        local key = st.src.nodes[n.key]
        local base = M.path_of(st, n.obj)
        if base ~= nil and key.tag == 'Literal' and key.kind == 'string' then
            base.steps[#base.steps + 1] = key.text
            return base
        end
    end
    return nil
end

--- Returns whether the Binder `binder` is a parameter of its function, and whether it is a `---@mut` one.
--- @param st OwnershipState
--- @param binder NodeId
--- @return boolean param
--- @return boolean mut
local function param_mode(st, binder)
    local fn = st.src.nodes[st.idx.parent[binder]]
    if fn.tag ~= 'Function' then
        return false, false
    end
    local name = (st.src.nodes[binder] --[[@as SrcBinder]]).name
    for _, d in ipairs(arena.directives(st.src, fn, 'ClvMut')) do
        local m = st.src.nodes[d] --[[@as SrcClvMut]]
        if m.name == name then
            return true, true
        end
    end
    return true, false
end

--- Returns what a table value is: fresh, or at a path, and whether that path starts at a parameter.
--- @param st OwnershipState
--- @param id NodeId
--- @return TableOrigin
local function value_of(st, id)
    local path = M.path_of(st, id)
    if path == nil then
        return { path = nil, param = false, mut = false }
    end
    local param, mut = param_mode(st, path.root)
    return { path = path, param = param, mut = mut }
end

--- Checks a table that a constructor's field or an assignment to a field stores, which must be fresh.
--- @param st OwnershipState
--- @param id NodeId the value
--- @mut st
local function check_store(st, id)
    local v = value_of(st, id)
    if v.param then
        report(st, 'E-ownership', id, 'borrowed-store')
    elseif v.path ~= nil then
        report(st, 'E-unsupported-feature', id, 'table-store')
    end
end

--- Checks an assignment: a field is written only through a local or a `---@mut` parameter, a table
--- parameter is never replaced, and a table local takes only a fresh table.
--- @param st OwnershipState
--- @param id NodeId
--- @mut st
local function check_set(st, id)
    local n = st.src.nodes[id] --[[@as SrcSet]]
    local tables = false
    for i, t in ipairs(n.targets) do
        local target = value_of(st, t)
        local v = n.values[i]
        tables = tables or is_table(st, t) or (v ~= nil and is_table(st, v))
        if st.src.nodes[t].tag == 'Index' and target.param and not target.mut then
            report(st, 'E-ownership', t, 'borrowed-write')
        elseif is_table(st, t) and target.param and #assert(target.path).steps == 0 then
            -- the caller's table would stay as it was, while the function's model of it changed
            report(st, 'E-ownership', t, 'param-assign')
        elseif v ~= nil and is_table(st, v) and st.src.nodes[t].tag == 'Index' then
            check_store(st, v)
        elseif v ~= nil and is_table(st, v) and value_of(st, v).path ~= nil then
            report(st, 'E-unsupported-feature', v, 'table-alias')
        end
    end
    if tables and #n.targets > 1 then
        report(st, 'E-unsupported-feature', id, 'table-multiple')
    end
end

--- Checks a `local`: a table local starts as a fresh table.
--- @param st OwnershipState
--- @param id NodeId
--- @mut st
local function check_local(st, id)
    local n = st.src.nodes[id] --[[@as SrcLocal]]
    local tables = false
    for _, v in ipairs(n.values) do
        if is_table(st, v) then
            tables = true
            if value_of(st, v).path ~= nil then
                report(st, 'E-unsupported-feature', v, 'table-alias')
            end
        end
    end
    if tables and #n.names > 1 then
        report(st, 'E-unsupported-feature', id, 'table-multiple')
    end
end

--- Returns whether one path is a prefix of the other, or both are the same: then they share a table.
--- @param a FieldPath
--- @param b FieldPath
--- @return boolean
local function overlap(a, b)
    if a.root ~= b.root then
        return false
    end
    for i = 1, math.min(#a.steps, #b.steps) do
        if a.steps[i] ~= b.steps[i] then
            return false
        end
    end
    return true
end

--- Checks a call's arguments: each one of a `---@mut` parameter is a place that the caller may write,
--- and shares no table with another argument.
--- @param st OwnershipState
--- @param id NodeId
--- @mut st
local function check_call(st, id)
    local n = st.src.nodes[id] --[[@as SrcCall]]
    local fn = st.src.nodes[assert(st.typeinfo.ops[id].callee)] --[[@as SrcFunction]]
    --- @type (FieldPath|false)[]
    local paths = {}
    --- @type boolean[]
    local muts = {}
    for i, a in ipairs(n.args) do
        local _, mut = param_mode(st, fn.params[i])
        local v = value_of(st, a)
        muts[i] = mut
        paths[i] = is_table(st, a) and v.path or false
        if mut and v.path == nil then
            report(st, 'E-ownership', a, 'mut-arg')
        elseif mut and v.param and not v.mut then
            report(st, 'E-ownership', a, 'borrowed-write')
        elseif mut then
            st.out.paths[a] = v.path
        end
    end

    for j, b in ipairs(paths) do
        for i = 1, j - 1 do
            local a = paths[i]
            if (muts[i] or muts[j]) and a and b and overlap(a, b) then
                report(st, 'E-ownership', n.args[j], 'call-overlap', { n.args[i] })
                break
            end
        end
    end
end

--- Checks the table rules in exec code, and finds the places that marked code writes.
--- @param src SrcArena
--- @param idx NodeIndex
--- @param res Resolution
--- @param typeinfo TypeInfo
--- @param tt TypeTab
--- @return Ownership out
--- @return Diag[] diags
function M.run(src, idx, res, typeinfo, tt)
    --- @type OwnershipState
    local st = { src = src, idx = idx, res = res, typeinfo = typeinfo, tt = tt, out = { paths = {} }, diags = {} }
    for _, id in ipairs(idx.by_tag.Set or {}) do
        local n = src.nodes[id] --[[@as SrcSet]]
        if idx.unit[id] ~= 0 then
            for _, t in ipairs(n.targets) do
                st.out.paths[t] = M.path_of(st, t)
            end
        end
        if is_exec(st, id) and res.defined[id] == nil then
            check_set(st, id)
        end
    end
    for _, id in ipairs(idx.by_tag.Local or {}) do
        if is_exec(st, id) then
            check_local(st, id)
        end
    end
    for _, id in ipairs(idx.by_tag.TableField or {}) do -- constructor fields
        local n = src.nodes[id] --[[@as SrcTableField]]
        if is_exec(st, id) and is_table(st, n.value) then
            check_store(st, n.value)
        end
    end
    for _, id in ipairs(idx.by_tag.Return or {}) do
        local v = (src.nodes[id] --[[@as SrcReturn]]).values[1]
        if is_exec(st, id) and v ~= nil and is_table(st, v) and value_of(st, v).param then
            report(st, 'E-ownership', v, 'borrowed-return')
        end
    end
    for _, id in ipairs(idx.by_tag.Call or {}) do
        local op = typeinfo.ops[id]
        if is_exec(st, id) and op ~= nil and op.op == 'call' then
            check_call(st, id)
        end
    end
    for _, id in ipairs(idx.by_tag.BinOp or {}) do
        local n = src.nodes[id] --[[@as SrcBinOp]]
        if is_exec(st, id) and (n.op == 'eq' or n.op == 'ne') and is_table(st, n.lhs) then
            report(st, 'E-unsupported-feature', id, 'table-eq')
        end
    end
    return st.out, st.diags
end

return M
