-- The ownership pass: keeps every table that exec code holds at one place in a tree, so that tables
-- can be values. A caller lends each table parameter, which the function writes only when it is
-- `---@mut`, and never stores, returns or replaces. A `---@mut` argument is a place that the caller
-- may write, and shares no table with another argument. A table local declared with a table at a path
-- is an alias of that path: it reads and writes the table there, and the path keeps naming that table
-- until the alias's last use. Storing or returning a table moves it, so its old place must not hold it
-- afterwards: a local is no longer used, and a field is replaced by the same assignment or its local
-- is no longer used.
--
--   ---@param a P
--   ---@param b P
--   ---@mut a
--   local function f(a, b)
--       a.x = b.x     -- writes through `a`
--       b.x = 1       -- rejected: `b` is lent read-only
--       a.q = b.q     -- rejected: `b.q` would be in two places
--       local q = a.q -- `q` is an alias of `a.q`
--       a.q = { on = true } -- rejected: `q` is read below, and would keep the old table
--       q.on = true   -- writes `a.q.on`
--       a.q, a.r = a.r, a.q -- swaps two tables
--       return b      -- rejected: the caller still owns `b`
--   end
--
--   f(s, s.q)         -- rejected when `s.q` is a table: `f` writes `s`, which holds it
--
-- The body of `for i, v in ipairs(t)` neither replaces nor resizes `t`, nor replaces a table above it,
-- and a table `v` is an alias of `t[i]` for one iteration.
--
-- A frozen table is never written, so it may be at many places, and storing it moves nothing. Every
-- table reached through a `---@frozen` local, parameter, field or function value is frozen, and so is
-- every value of a `---@frozen` class. A frozen table goes only to a place that holds frozen tables,
-- and an owned table that goes there moves in and is frozen from then on:
--
--   ---@class B
--   ---@field src S
--   ---@field n integer
--   ---@frozen src
--
--   ---@param src S
--   ---@param b B
--   ---@frozen src
--   ---@mut b
--   local function g(src, b)
--       b.src = src       -- shares `src`
--       b.src.x = 1       -- rejected: writes a frozen table
--       b.n = 1
--   end
--
-- Two paths through Seqs name one place when their indices are equal, which only the solver can decide.
-- Where a rule needs two such paths apart, it leaves a pending obligation that some pair of indices differs.

local arena = require 'clavius.ir.arena'
local diag = require 'clavius.ir.diag'
local source_nodes = require 'clavius.ir.source_nodes'
local support = require 'clavius.ir.support'
local typetab = require 'clavius.ir.typetab'

--- A step of a path: a field's name, or the key node of an index into a Seq.
--- @alias PathStep string|NodeId

--- A place that holds a table or a value: a local or parameter, and the fields and indices from it to the
--- place.
--- @class FieldPath
--- @field root NodeId the Binder of the local or parameter
--- @field steps PathStep[] from the root, outermost first

--- What a table value is to the rules: a fresh table, from a constructor or a call, or one at a path.
--- @class TableOrigin
--- @field path FieldPath|nil nil for a fresh table
--- @field param boolean whether the path starts at a parameter
--- @field mut boolean whether that parameter is `---@mut`

--- A table value that exec code moves to another place: a value stored in a field or a local, passed to
--- a `---@move` parameter, or returned.
--- @class TableMove
--- @field node NodeId the value
--- @field root NodeId the statement or condition it is in
--- @field returned boolean whether it is the value of a `return`

--- A condition that a checking pass leaves for the solver, checked where its node runs: two paths that a
--- rule needs apart aren't one place, or are but harmlessly. For example:
---
---   f(ps[i], ps[j])     -- differ {{i, j}}: i ~= j
---   t[i], t[j] = x, y   -- differ {{i, j}}, values {x, y}: i ~= j or x == y
---   ps[a], ps[b], ps[c], ps[d] = ps[c], ps[d], ps[a], ps[b]
---                       -- for the moves of ps[c] and ps[d]: differ {{d, c}}, same {{b, a}}: d ~= c or b == a
---
--- When every pair in `same` is equal, the moved tables go to one place, so a table that moves twice
--- still ends up in one. When the `values` are equal, the order of the stores doesn't matter.
--- @class PendingObligation
--- @field id integer its number among those at its node
--- @field kind 'disjoint'
--- @field node NodeId the assignment or call where it is checked
--- @field places NodeId[] the two nodes whose places may be one, the one it is reported at last
--- @field differ NodeId[][] the key pairs where the two paths line up: one must differ
--- @field same NodeId[][]|nil for a move, the key pairs of the two targets: all equal is fine too
--- @field values NodeId[]|nil for two targets, their two values: equal is fine too

--- @class Ownership
--- @field paths table<NodeId, FieldPath> the place that each assignment target in marked code names, and each argument of a `---@mut` parameter in exec code
--- @field aliases table<NodeId, FieldPath> the path that each alias in exec code names, by its Binder
--- @field same table<NodeId, boolean|NodeId[][]> whether the operands of each exec `==` on tables are one table, or the key pairs that decide it
--- @field pending_at table<NodeId, PendingObligation[]> the pending obligations of each assignment and call
--- @field iterated table<NodeId, FieldPath> the place of each exec `ipairs` loop's Seq, unless it is a temporary

--- @class OwnershipState
--- @field src SrcArena
--- @field idx NodeIndex
--- @field res Resolution
--- @field typeinfo TypeInfo
--- @field tt TypeTab
--- @field live Liveness
--- @field aliased NodeId[] the Binders of the aliases, in node order
--- @field moves TableMove[] the tables that exec code moves
--- @field frozen_tables table<NodeId, boolean> the constructors whose tables go to frozen places
--- @field frozen_elems table<NodeId, boolean> the elements of `ipairs` loops over frozen temporaries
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
    return ty ~= nil and typetab.is_table(st.tt, ty)
end

--- Returns the path that an expression names, through fields, parentheses and aliases, or nil when it
--- names none.
--- @param st OwnershipState
--- @param id NodeId
--- @decrease id
--- @return FieldPath|nil
function M.path_of(st, id)
    local n = st.src.nodes[id]
    if n.tag == 'Paren' then
        return M.path_of(st, n.expr)
    elseif n.tag == 'Id' and st.res.decl[id] ~= nil then
        local decl = st.res.decl[id]
        local alias = st.out.aliases[decl]
        if alias == nil then
            return { root = decl, steps = {} }
        end
        local steps = {}
        for i, s in ipairs(alias.steps) do
            steps[i] = s
        end
        return { root = alias.root, steps = steps }
    elseif n.tag == 'Index' then
        local key = st.src.nodes[n.key]
        local base = M.path_of(st, n.obj)
        if base ~= nil and key.tag == 'Literal' and key.kind == 'string' then
            base.steps[#base.steps + 1] = key.text
            return base
        elseif base ~= nil then
            base.steps[#base.steps + 1] = n.key
            return base
        end
    end
    return nil
end

--- Returns the local that a key names: an Id's Binder, or the Binder of an `ipairs` loop's counter,
--- which is the key of its element alias.
--- @param st OwnershipState
--- @param id NodeId
--- @return NodeId|nil
local function key_local(st, id)
    local n = st.src.nodes[id]
    if n.tag == 'Id' then
        return st.res.decl[id]
    end
    return n.tag == 'Binder' and id or nil
end

--- Returns whether two keys are surely equal: the same number, or the same local. With `within`, both
--- are evaluated in one statement; otherwise the local must be one that no assignment changes.
--- @param st OwnershipState
--- @param a NodeId
--- @param b NodeId
--- @param within boolean
--- @return boolean
local function same_key(st, a, b, within)
    local x = st.src.nodes[a]
    local y = st.src.nodes[b]
    if x.tag == 'Literal' and y.tag == 'Literal' then
        return x.kind == 'number' and x.text == y.text
    end
    local decl = key_local(st, a)
    return decl ~= nil and decl == key_local(st, b) and (within or not st.res.assigned[decl])
end

--- Compares the first `n` steps of two paths. Returns nil when they name different places there, and
--- otherwise the pairs of index keys that must all be equal for them to name one. Surely equal keys pair
--- nothing, and `within` says both paths are evaluated in one statement.
--- @param st OwnershipState
--- @param a FieldPath
--- @param b FieldPath
--- @param n integer
--- @param within boolean
--- @return NodeId[][]|nil
local function pairs_to(st, a, b, n, within)
    if a.root ~= b.root then
        return nil
    end
    local out = {}
    for i = 1, n do
        local x = a.steps[i]
        local y = b.steps[i]
        if type(x) == 'string' or type(y) == 'string' then
            if x ~= y then
                return nil
            end
        elseif not same_key(st, x, y, within) then
            out[#out + 1] = { x, y }
        end
    end
    return out
end

--- Returns the pairs of index keys that must all be equal for the path `a` to be a prefix of `b`, or the
--- same path when `strict` is false, or nil when it never is.
--- @param st OwnershipState
--- @param a FieldPath
--- @param b FieldPath
--- @param strict boolean
--- @param within boolean
--- @return NodeId[][]|nil
local function prefix_pairs(st, a, b, strict, within)
    if #a.steps > #b.steps or (strict and #a.steps == #b.steps) then
        return nil
    end
    return pairs_to(st, a, b, #a.steps, within)
end

--- Returns the pairs of index keys that must all be equal for one path to be a prefix of the other, or
--- the same, so that they share a table, or nil when they never do.
--- @param st OwnershipState
--- @param a FieldPath
--- @param b FieldPath
--- @param within boolean
--- @return NodeId[][]|nil
local function overlap_pairs(st, a, b, within)
    return pairs_to(st, a, b, math.min(#a.steps, #b.steps), within)
end

--- Leaves the pending obligation `p` at its node, numbered among those there.
--- @param st OwnershipState
--- @param p PendingObligation
--- @mut st
local function leave(st, p)
    local at = st.out.pending_at[p.node] or {}
    st.out.pending_at[p.node] = at
    p.id = #at + 1
    at[#at + 1] = p
end

--- Returns whether the places of `id` and `other` clash, given the key `pairs` that would make them one,
--- and reports the error `key` if so: when they surely are one, or when no `node` takes a pending
--- obligation. Otherwise leaves one there.
--- @param st OwnershipState
--- @param pairs NodeId[][]|nil
--- @param id NodeId
--- @param key string
--- @param other NodeId
--- @param node NodeId|nil
--- @param same NodeId[][]|nil
--- @param values NodeId[]|nil
--- @mut st
--- @return boolean
local function clash(st, pairs, id, key, other, node, same, values)
    if pairs == nil then
        return false
    elseif #pairs == 0 or node == nil then
        report(st, 'E-ownership', id, key, { other })
        return true
    end
    leave(st, { id = 0, kind = 'disjoint', node = node, places = { other, id }, differ = pairs, same = same, values = values })
    return false
end

--- Returns whether the Binder `binder` is a parameter that its function is lent, and whether it is a
--- `---@mut` one. A `---@move` parameter isn't lent.
--- @param st OwnershipState
--- @param binder NodeId
--- @return boolean param
--- @return boolean mut
local function param_mode(st, binder)
    local fn = st.src.nodes[st.idx.parent[binder]]
    if fn.tag ~= 'Function' or st.res.move[binder] then
        return false, false
    end
    return true, st.res.mut[binder] == true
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

--- Returns whether a place in a table of type `ty` holds only frozen tables: any place in a value
--- of a frozen class, an element of a Seq of one, or a field that is frozen or of a frozen class.
--- @param st OwnershipState
--- @param ty TypeId
--- @param name string|nil the field's name, or nil for an element.
--- @return boolean
local function frozen_slot(st, ty, name)
    if typetab.is_frozen(st.tt, ty) then
        return true
    elseif name == nil then
        return typetab.is_seq(st.tt, ty) and typetab.is_frozen(st.tt, typetab.elem(st.tt, ty))
    end
    local field = typetab.field(st.tt, ty, name)
    return field ~= nil and (field.frozen or typetab.is_frozen(st.tt, field.type))
end

--- Returns whether the local or parameter `binder` holds only frozen tables: it is `---@frozen`, of
--- a frozen class, or the element of an `ipairs` loop over a frozen temporary.
--- @param st OwnershipState
--- @param binder NodeId
--- @return boolean
local function frozen_binder(st, binder)
    local ty = st.typeinfo.types[binder]
    local frozen = st.res.frozen[binder] or st.frozen_elems[binder]
    return frozen == true or (ty ~= nil and typetab.is_frozen(st.tt, ty))
end

--- Returns whether the table at `path` is frozen: its root holds only frozen tables, or a frozen
--- field or a value of a frozen class is on the way to it.
--- @param st OwnershipState
--- @param path FieldPath
--- @return boolean
local function frozen_path(st, path)
    local ty = st.typeinfo.types[path.root]
    if frozen_binder(st, path.root) then
        return true
    end
    for _, step in ipairs(path.steps) do
        local field = (ty ~= nil and type(step) == 'string') and typetab.field(st.tt, ty, step) or nil
        if field ~= nil and field.frozen then
            return true
        elseif field ~= nil then
            ty = field.type
        elseif ty ~= nil and typetab.is_seq(st.tt, ty) then
            ty = typetab.elem(st.tt, ty)
        else
            return false
        end
        if typetab.is_frozen(st.tt, ty) then
            return true
        end
    end
    return false
end

--- Returns whether the table value `id` is frozen: one at a frozen path, a value of a frozen class,
--- the value of a call whose callee's value is `---@frozen`, or a table in a frozen one.
--- @param st OwnershipState
--- @param id NodeId
--- @decrease id
--- @return boolean
local function frozen_value(st, id)
    local n = st.src.nodes[id]
    local path = M.path_of(st, id)
    local ty = st.typeinfo.types[id]
    local op = st.typeinfo.ops[id]
    if path ~= nil then
        return frozen_path(st, path)
    elseif ty ~= nil and typetab.is_frozen(st.tt, ty) then
        return true
    elseif n.tag == 'Paren' then
        return frozen_value(st, n.expr)
    elseif n.tag == 'Index' then
        -- in a table at no path, such as a call's value
        local key = st.src.nodes[n.key]
        local name = (key.tag == 'Literal' and key.kind == 'string') and key.text or nil
        local obj = st.typeinfo.types[n.obj]
        return frozen_value(st, n.obj) or (obj ~= nil and frozen_slot(st, obj, name))
    elseif n.tag == 'Call' and op ~= nil and op.op == 'call' then
        local fn = st.src.nodes[assert(op.callee)] --[[@as SrcFunction]]
        local r = arena.directives(st.src, fn, 'ClvReturn')[1]
        return r ~= nil and st.res.frozen[r] == true
    end
    return false
end

--- Forward declaration.
local frozen_item

--- Returns whether the table that the constructor `id` builds goes to a place that holds frozen
--- tables, or into one that does: everything in it is frozen then.
--- @param st OwnershipState
--- @param id NodeId
--- @return boolean
local function frozen_built(st, id)
    local up = st.idx.parent[id]
    if st.frozen_tables[id] then
        return true
    elseif st.src.nodes[up].tag == 'Paren' then
        return frozen_built(st, up)
    elseif st.src.nodes[up].tag == 'TableField' then
        return frozen_item(st, up)
    end
    return false
end

--- Returns whether the item `id` of a table constructor goes to a place that holds frozen tables.
--- @param st OwnershipState
--- @param id NodeId
--- @return boolean
function frozen_item(st, id)
    local n = st.src.nodes[id] --[[@as SrcTableField]]
    local key = n.key and st.src.nodes[n.key]
    local name = (key and key.tag == 'Literal' and key.kind == 'string') and key.text or nil
    local within = st.idx.parent[id]
    local ty = st.typeinfo.types[within]
    -- either the slot is frozen, or the whole constructor is bound for a frozen place
    return (ty ~= nil and frozen_slot(st, ty, name)) or frozen_built(st, within)
end

--- Returns the ClvReturn of the function that the `return` `id` is in.
--- @param st OwnershipState
--- @param id NodeId
--- @return NodeId
local function returned_to(st, id)
    local up = st.idx.parent[id]
    while st.src.nodes[up].tag ~= 'Function' do
        up = st.idx.parent[up]
    end
    local fn = st.src.nodes[up] --[[@as SrcFunction]]
    return assert(arena.directives(st.src, fn, 'ClvReturn')[1], 'ownership: a value returned from a function without one')
end

--- Returns the node whose liveness covers `id`: the statement it is in, or the condition or bound of a
--- loop or `if`.
--- @param st OwnershipState
--- @param id NodeId
--- @return NodeId
local function live_root(st, id)
    local up = id
    while st.live.after[up] == nil do
        up = st.idx.parent[up]
        assert(up ~= 0, 'ownership: exec code outside every statement')
    end
    return up
end

--- Returns whether the code under `id` reads the Binder `binder`, leaving out the subtrees in `skip`.
--- @param st OwnershipState
--- @param id NodeId
--- @param binder NodeId
--- @param skip table<NodeId, boolean>
--- @decrease id
--- @return boolean
local function reads_binder(st, id, binder, skip)
    if skip[id] then
        return false
    end
    local n = st.src.nodes[id]
    if n.tag == 'Id' and st.res.decl[id] == binder then
        return true
    end
    for _, kid in ipairs(source_nodes.children(n)) do
        if reads_binder(st, kid, binder, skip) then
            return true
        end
    end
    return false
end

--- Adds the calls under `id` that pass a `---@mut` argument to `out`, as their arguments' nodes.
--- @param st OwnershipState
--- @param id NodeId
--- @param out NodeId[]
--- @mut out
--- @decrease id
local function mut_args(st, id, out)
    local n = st.src.nodes[id]
    local op = st.typeinfo.ops[id]
    if n.tag == 'Call' and op ~= nil and op.op == 'call' then
        local fn = st.src.nodes[assert(op.callee)] --[[@as SrcFunction]]
        for i, a in ipairs(support.call_args(n)) do
            local _, mut = param_mode(st, fn.params[i])
            if mut then
                out[#out + 1] = a
            end
        end
    end
    for _, kid in ipairs(source_nodes.children(n)) do
        mut_args(st, kid, out)
    end
end

--- Records a table that exec code moves, if the value is one.
--- @param st OwnershipState
--- @param id NodeId the value
--- @param returned boolean
--- @mut st
local function add_move(st, id, returned)
    if is_table(st, id) then
        st.moves[#st.moves + 1] = { node = id, root = live_root(st, id), returned = returned }
    end
end

--- Checks a value that exec code stores in a place, returns or passes to a `---@move` parameter. A
--- frozen table goes only to a place that holds frozen tables, and stays where it was. Any other table
--- moves.
--- @param st OwnershipState
--- @param id NodeId the value
--- @param frozen boolean whether the place holds frozen tables
--- @param returned boolean
--- @mut st
local function store(st, id, frozen, returned)
    local built = id
    while st.src.nodes[built].tag == 'Paren' do
        built = (st.src.nodes[built] --[[@as SrcParen]]).expr
    end
    if frozen and st.src.nodes[built].tag == 'Table' then
        st.frozen_tables[built] = true
    end
    if not is_table(st, id) then
        return
    elseif not frozen_value(st, id) then
        add_move(st, id, returned)
    elseif not frozen then
        report(st, 'E-ownership', id, 'frozen-store')
    end
end

--- Returns whether the assignment `root` replaces the place at `path`, or a table that holds it.
--- @param st OwnershipState
--- @param root NodeId
--- @param path FieldPath
--- @return boolean
local function overwrites(st, root, path)
    local n = st.src.nodes[root]
    if n.tag ~= 'Set' then
        return false
    end
    for _, t in ipairs(n.targets) do
        local target = st.out.paths[t]
        local pairs = target and prefix_pairs(st, target, path, false, true)
        if pairs ~= nil and #pairs == 0 then
            return true
        end
    end
    return false
end

--- Returns whether code after a node may still use the table of the local `binder`: through the
--- local, or through an alias of a path from it.
--- @param st OwnershipState
--- @param after LiveSet what is live after the node
--- @param binder NodeId
--- @return boolean
local function table_used(st, after, binder)
    if after[binder] then
        return true
    end
    for _, alias in ipairs(st.aliased) do
        if after[alias] and st.out.aliases[alias].root == binder then
            return true
        end
    end
    return false
end

--- Returns whether the code under `id` reads a place that shares a table with the one at `path`,
--- leaving out the subtrees in `skip`.
--- @param st OwnershipState
--- @param id NodeId
--- @param path FieldPath
--- @param skip table<NodeId, boolean>
--- @decrease id
--- @return boolean
local function reads_place(st, id, path, skip)
    if skip[id] then
        return false
    end
    local n = st.src.nodes[id]
    if n.tag == 'Id' then
        -- the whole place that the read names, as in `t.q.on`
        local top = id
        local up = st.idx.parent[top]
        while up ~= 0 and (st.src.nodes[up].tag == 'Paren' or (st.src.nodes[up].tag == 'Index' and M.path_of(st, up) ~= nil)) do
            top = up
            up = st.idx.parent[top]
        end
        local read = M.path_of(st, top)
        if read ~= nil and overlap_pairs(st, read, path, true) ~= nil then
            return true
        end
    end
    for _, kid in ipairs(source_nodes.children(n)) do
        if reads_place(st, kid, path, skip) then
            return true
        end
    end
    return false
end

--- Checks that a table that exec code moves leaves its old place: the local isn't used afterwards, and
--- a field is replaced by the same assignment or its local isn't used afterwards. A parameter's caller
--- still uses it.
--- @param st OwnershipState
--- @param m TableMove
--- @mut st
local function check_move(st, m)
    local v = value_of(st, m.node)
    local path = v.path
    local returning = st.src.nodes[m.root].tag == 'Return'
    if path == nil then
        return
    elseif v.param and m.returned then
        report(st, 'E-ownership', m.node, 'borrowed-return')
    elseif v.param and (#path.steps == 0 or not v.mut or returning) then
        report(st, 'E-ownership', m.node, 'borrowed-store')
    elseif #path.steps == 0 and table_used(st, st.live.after[m.root], path.root) and not overwrites(st, m.root, path) then
        report(st, 'E-ownership', m.node, 'use-after-move')
    elseif #path.steps > 0 and (v.param or table_used(st, st.live.after[m.root], path.root)) and not overwrites(st, m.root, path) then
        report(st, 'E-ownership', m.node, 'path-move')
    elseif st.src.nodes[st.idx.parent[m.node]].tag == 'Call' then
        -- the callee may write the table before the rest of the statement reads it, but after the
        -- call's own arguments; Set's targets are not reads
        -- conservative: a read before the call counts too, as in `q.on and f(q)`
        local call = st.src.nodes[st.idx.parent[m.node]] --[[@as SrcCall]]
        --- @type table<NodeId, boolean>
        local skip = {}
        for _, a in ipairs(call.args) do
            skip[a] = true
        end
        local around = st.src.nodes[m.root]
        if around.tag == 'Set' then
            for _, t in ipairs(around.targets) do
                skip[t] = true
            end
        end
        if reads_place(st, m.root, path, skip) then
            report(st, 'E-ownership', m.node, 'use-after-move')
        end
    end
end

--- Returns the place that a value of the assignment `root` goes to, when the value is one of its values
--- rather than inside one.
--- @param st OwnershipState
--- @param root NodeId
--- @param value NodeId
--- @return FieldPath|nil
local function target_of(st, root, value)
    local n = st.src.nodes[root]
    if n.tag ~= 'Set' then
        return nil
    end
    for i, v in ipairs(n.values) do
        if v == value then
            return st.out.paths[n.targets[i]]
        end
    end
    return nil
end

--- Checks the moves of one statement or condition: each table moves once, and nothing in it writes a
--- table that moves. Two moved tables of an assignment whose indices may be equal are apart, or go to
--- the same place, as in a swap.
--- @param st OwnershipState
--- @param root NodeId
--- @param moves TableMove[] its moves
--- @mut st
local function check_moves_together(st, root, moves)
    local n = st.src.nodes[root]
    local pending = n.tag == 'Set' and root or nil
    --- @type FieldPath[]
    local paths = {}
    --- @type NodeId[]
    local moved = {} -- the value of each of `paths`
    for _, m in ipairs(moves) do
        local path = M.path_of(st, m.node)
        if path ~= nil then
            local to = target_of(st, root, m.node)
            for i, other in ipairs(paths) do
                local other_to = target_of(st, root, moved[i])
                local same = nil
                if to ~= nil and other_to ~= nil and #to.steps == #other_to.steps then
                    same = pairs_to(st, to, other_to, #to.steps, true)
                end
                if clash(st, overlap_pairs(st, path, other, true), m.node, 'moved-twice', moved[i], pending, same) then
                    break
                end
            end
            paths[#paths + 1] = path
            moved[#moved + 1] = m.node
        end
    end
    --- @type NodeId[]
    local writes = {}
    if n.tag == 'Set' then
        for _, t in ipairs(n.targets) do
            writes[#writes + 1] = t
        end
    end
    mut_args(st, root, writes)
    for _, w in ipairs(writes) do
        local written = M.path_of(st, w)
        local above = st.idx.parent[w]
        if written ~= nil then
            for i, path in ipairs(paths) do
                -- a target that replaces the moved table, or a table holding it, is how a field's table moves;
                -- one that may only by its indices replaces it when they are equal, and is apart otherwise
                local covers = prefix_pairs(st, written, path, false, true)
                local replaces = n.tag == 'Set' and st.src.nodes[above].tag == 'Set' and covers ~= nil
                -- an argument that shares a table with a moved one of the same call is `call-overlap`'s
                local same_call = st.src.nodes[above].tag == 'Call' and above == st.idx.parent[moved[i]]
                if not replaces and not same_call and clash(st, overlap_pairs(st, written, path, true), w, 'moved-write', moved[i], pending) then
                    break
                end
            end
        end
    end
end

--- Returns the `ipairs` loops around a node that iterate a Seq at a place.
--- @param st OwnershipState
--- @param id NodeId
--- @return NodeId[]
local function iterated_around(st, id)
    local out = {}
    local p = st.idx.parent[id]
    while p ~= 0 do
        if st.out.iterated[p] ~= nil then
            out[#out + 1] = p
        end
        p = st.idx.parent[p]
    end
    return out
end

--- Checks that the place `path`, which the assignment or call `node` writes at `at`, is neither the Seq
--- of an `ipairs` loop around it nor above it. Reports `same` or `above`, or leaves a pending obligation
--- when only indices decide it. Without `above`, a place above the Seq is fine.
--- @param st OwnershipState
--- @param at NodeId
--- @param path FieldPath
--- @param node NodeId
--- @param same string
--- @param above string|nil
--- @mut st
local function keep_iterated(st, at, path, node, same, above)
    for _, loop in ipairs(iterated_around(st, at)) do
        local seq = st.out.iterated[loop]
        local key = #path.steps == #seq.steps and same or above
        if key ~= nil then
            -- the Seq's keys are as they were when the loop started
            local pairs = prefix_pairs(st, path, seq, false, false)
            if clash(st, pairs, at, key, assert(st.res.ipairs[loop]), node) then
                return
            end
        end
    end
end

--- Checks that the target `t` of the assignment `id` neither replaces nor resizes the Seq of an
--- `ipairs` loop around it. A push or a pop on a Seq above it is a write of the element it adds or
--- removes.
--- @param st OwnershipState
--- @param id NodeId
--- @param t NodeId
--- @param target FieldPath|nil
--- @mut st
local function check_iterated(st, id, t, target)
    if target == nil then
        return
    end
    local n = st.src.nodes[id] --[[@as SrcSet]]
    if #n.targets == 1 and support.seq_idiom(st.src, t, n.values[1]) ~= nil then
        local seq = { root = target.root, steps = { unpack(target.steps, 1, #target.steps - 1) } }
        local resized = (st.src.nodes[t] --[[@as SrcIndex]]).obj
        keep_iterated(st, resized, seq, id, 'frozen-length', nil)
    end
    keep_iterated(st, t, target, id, 'iterated-write', 'iterated-write')
end

--- Checks that no alias live after the assignment `id` names a path that its target `t` replaces: the
--- alias would keep the table that was there.
--- @param st OwnershipState
--- @param id NodeId
--- @param t NodeId
--- @mut st
local function check_alias_writes(st, id, t)
    local target = st.out.paths[t]
    check_iterated(st, id, t, target)
    local after = st.live.after[id]
    for _, binder in ipairs(st.aliased) do
        local alias = st.out.aliases[binder]
        -- the alias's keys were evaluated when it was declared, so the same local here may hold another value
        local pairs = (after[binder] and target ~= nil) and prefix_pairs(st, target, alias, false, false) or nil
        if clash(st, pairs, t, 'alias-write', binder, id) then
            return
        end
    end
end

--- Checks the targets of an assignment against each other and against the calls among its values. Lua
--- fixes the table that each target writes into before it evaluates the values, so no call there may
--- replace that table, and no target may be inside another, which would replace it.
--- @param st OwnershipState
--- @param id NodeId
--- @mut st
local function check_targets(st, id)
    local n = st.src.nodes[id] --[[@as SrcSet]]
    for j, t in ipairs(n.targets) do
        local b = st.out.paths[t]
        for i = 1, j - 1 do
            local a = st.out.paths[n.targets[i]]
            local same = (a ~= nil and b ~= nil and #a.steps == #b.steps) and pairs_to(st, a, b, #a.steps, true) or nil
            local inside = nil
            if a ~= nil and b ~= nil then
                inside = prefix_pairs(st, a, b, true, true) or prefix_pairs(st, b, a, true, true)
            end
            if same ~= nil and #same == 0 then
                report(st, 'E-unsupported-feature', t, 'repeated-target')
                break
            elseif same ~= nil then
                -- one place may get both values, which must then be equal
                clash(st, same, t, 'repeated-target', n.targets[i], id, nil, { n.values[i], n.values[j] })
            elseif clash(st, inside, t, 'target-overlap', n.targets[i], id) then
                break
            end
        end
    end
    --- @type NodeId[]
    local args = {}
    for _, v in ipairs(n.values) do
        mut_args(st, v, args)
    end
    for _, a in ipairs(args) do
        local written = M.path_of(st, a)
        for _, t in ipairs(n.targets) do
            local target = st.out.paths[t]
            if written ~= nil and target ~= nil and #target.steps > 0 then
                local into = { root = target.root, steps = { unpack(target.steps, 1, #target.steps - 1) } }
                if clash(st, prefix_pairs(st, written, into, true, true), a, 'target-call', t, id) then
                    break
                end
            end
        end
    end
end

--- Checks an assignment: a field is written only through a local or a `---@mut` parameter, a table
--- parameter is never replaced, and an alias is never assigned. Records the tables that it moves.
--- @param st OwnershipState
--- @param id NodeId
--- @mut st
local function check_set(st, id)
    local n = st.src.nodes[id] --[[@as SrcSet]]
    for i, t in ipairs(n.targets) do
        local target = value_of(st, t)
        local v = n.values[i]
        local decl = st.src.nodes[t].tag == 'Id' and st.res.decl[t] or nil
        local index = st.src.nodes[t].tag == 'Index' and st.src.nodes[t] --[[@as SrcIndex]] or nil
        -- the table written into: replacing a frozen field writes its holder
        local within = index and M.path_of(st, index.obj)
        if decl ~= nil and st.out.aliases[decl] ~= nil then
            -- the alias's path at a later use would depend on which assignment reached it
            report(st, 'E-ownership', t, 'alias-assign')
        elseif within ~= nil and frozen_path(st, within) then
            report(st, 'E-ownership', t, 'frozen-write')
        elseif index ~= nil and target.param and not target.mut then
            report(st, 'E-ownership', t, 'borrowed-write')
        elseif is_table(st, t) and target.param and #assert(target.path).steps == 0 then
            -- the caller's table would stay as it was, while the function's model of it changed
            report(st, 'E-ownership', t, 'param-assign')
        elseif v ~= nil and index ~= nil then
            local key = st.src.nodes[index.key]
            local name = key.tag == 'Literal' and key.kind == 'string' and key.text or nil
            store(st, v, frozen_slot(st, st.typeinfo.types[index.obj], name), false)
        elseif v ~= nil then
            store(st, v, frozen_binder(st, assert(decl)), false)
        end
        if decl == nil or st.out.aliases[decl] == nil then
            check_alias_writes(st, id, t)
        end
    end
    check_targets(st, id)
end

--- Records the aliases that a `local` declares: each table local whose value is at a path.
--- @param st OwnershipState
--- @param id NodeId
--- @mut st
local function find_aliases(st, id)
    local n = st.src.nodes[id] --[[@as SrcLocal]]
    for i, v in ipairs(n.values) do
        local path = is_table(st, v) and M.path_of(st, v) or nil
        -- a frozen local holds its own table, which is never written
        if path ~= nil and n.names[i] ~= nil and not st.res.frozen[n.names[i]] then
            st.out.aliases[n.names[i]] = path
            st.aliased[#st.aliased + 1] = n.names[i]
        end
    end
end

--- Checks the values of a `local` that aren't aliases: a frozen local takes a frozen table, or an
--- owned one that moves in, and another local takes a frozen table only when it is of a frozen
--- class.
--- @param st OwnershipState
--- @param id NodeId
--- @mut st
local function check_local(st, id)
    local n = st.src.nodes[id] --[[@as SrcLocal]]
    for i, v in ipairs(n.values) do
        local b = n.names[i]
        if b ~= nil and (st.res.frozen[b] or M.path_of(st, v) == nil) then
            store(st, v, frozen_binder(st, b), false)
        end
    end
end

--- Records the place of the `ipairs` loop `id`'s Seq and, for table elements, its element variable as
--- an alias of `t[i]`. A temporary Seq has no place, so its element variable holds the element.
--- @param st OwnershipState
--- @param id NodeId
--- @mut st
local function find_iterated(st, id)
    local n = st.src.nodes[id] --[[@as SrcForin]]
    local source = assert(st.res.ipairs[id])
    local path = M.path_of(st, source)
    local v = n.names[2]
    if path == nil and v ~= nil and is_table(st, v) and frozen_value(st, source) then
        st.frozen_elems[v] = true
    end
    if path == nil then
        return
    end
    st.out.iterated[id] = path
    if v ~= nil and is_table(st, v) then
        local steps = { unpack(path.steps) }
        steps[#steps + 1] = n.names[1]
        st.out.aliases[v] = { root = path.root, steps = steps }
        st.aliased[#st.aliased + 1] = v
    end
end

--- Checks that the `---@mut` argument `a` of the call `id` replaces no table that a live alias names: one
--- at a path below the argument's. The callee may write the argument's fields, but not replace it.
--- @param st OwnershipState
--- @param id NodeId
--- @param a NodeId
--- @mut st
local function check_alias_calls(st, id, a)
    local path = st.out.paths[a]
    local root = live_root(st, id)
    local after = st.live.after[root]
    --- @type table<NodeId, boolean>
    local args = {}
    local call = st.src.nodes[id] --[[@as SrcCall]]
    for _, arg in ipairs(support.call_args(call)) do
        args[arg] = true
    end
    local around = st.src.nodes[root]
    if around.tag == 'Set' then
        -- a target's own table is `target-call`'s
        for _, t in ipairs(around.targets) do
            args[t] = true
        end
    end
    for _, binder in ipairs(st.aliased) do
        -- the call's own args are read before the callee runs
        -- conservative: a read before the call counts too, as in `q.on and f(p)`
        local used = after[binder] or reads_binder(st, root, binder, args)
        local pairs = used and prefix_pairs(st, path, st.out.aliases[binder], true, false) or nil
        if clash(st, pairs, a, 'alias-call', binder, id) then
            return
        end
    end
end

--- Checks a call of a built-in `table` function as its spec in the shipped `---@meta` file of `table`
--- would be checked: `table.insert` and `table.remove` take their Seq as a `---@mut` argument, and
--- `table.insert` moves the value it inserts. `table.maxn` and `table.concat` only read their Seq.
--- @param st OwnershipState
--- @param id NodeId
--- @param name string
--- @mut st
local function check_table_call(st, id, name)
    local n = st.src.nodes[id] --[[@as SrcCall]]
    if name == 'table.maxn' or name == 'table.concat' then
        return
    end
    local a = n.args[1]
    local v = value_of(st, a)
    if v.path == nil then
        report(st, 'E-ownership', a, 'mut-arg')
        return
    elseif frozen_path(st, v.path) then
        report(st, 'E-ownership', a, 'frozen-write')
        return
    elseif v.param and not v.mut then
        report(st, 'E-ownership', a, 'borrowed-write')
        return
    end
    local seq = assert(v.path)
    st.out.paths[a] = seq
    keep_iterated(st, a, seq, id, 'iterated-call', 'iterated-call')
    local inserted = name == 'table.insert' and n.args[#n.args] or nil
    if inserted ~= nil then
        store(st, inserted, frozen_slot(st, st.typeinfo.types[a], nil), false)
        -- a frozen element isn't written, wherever it is
        local into = (is_table(st, inserted) and not frozen_value(st, inserted)) and M.path_of(st, inserted) or nil
        if into ~= nil then
            clash(st, overlap_pairs(st, seq, into, true), inserted, 'call-overlap', a, id)
        end
    end
    check_alias_calls(st, id, a)
end

--- Checks a call's arguments: each one of a `---@mut` parameter is a place that the caller may write,
--- and shares no table with another argument but a frozen one. One of a `---@frozen` parameter is a
--- frozen table or a new one, which nothing else holds.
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
    --- @type boolean[]
    local frozen = {}
    local args = support.call_args(n)
    for i, a in ipairs(args) do
        local p = fn.params[i]
        local _, mut = param_mode(st, p)
        local v = value_of(st, a)
        -- a moved argument is the callee's, so nothing else of the call may share it either
        muts[i] = mut or st.res.move[p] == true
        paths[i] = is_table(st, a) and v.path or false
        frozen[i] = is_table(st, a) and frozen_value(st, a)
        if st.res.move[p] then
            store(st, a, frozen_binder(st, p), false)
        elseif st.res.frozen[p] and v.path == nil then
            -- a new table is frozen from here on
            store(st, a, true, false)
        end
        if st.res.frozen[p] and v.path ~= nil and not frozen[i] then
            -- the callee may keep it, while the caller still writes it
            report(st, 'E-ownership', a, 'frozen-arg')
        elseif mut and v.path == nil then
            report(st, 'E-ownership', a, 'mut-arg')
        elseif mut and frozen_path(st, assert(v.path)) then
            report(st, 'E-ownership', a, 'frozen-write')
        elseif mut and v.param and not v.mut then
            report(st, 'E-ownership', a, 'borrowed-write')
        elseif mut then
            st.out.paths[a] = v.path
            check_alias_calls(st, id, a)
            -- the callee may replace or resize what is below its argument
            keep_iterated(st, a, assert(v.path), id, 'iterated-call', 'iterated-call')
        end
    end

    for j, b in ipairs(paths) do
        for i = 1, j - 1 do
            local a = paths[i]
            local apart = frozen[i] or frozen[j]
            local pairs = ((muts[i] or muts[j]) and a and b and not apart) and overlap_pairs(st, a, b, true) or nil
            if clash(st, pairs, args[j], 'call-overlap', args[i], id) then
                break
            end
        end
    end
end

--- Decides whether the operands of a table `==` or `~=` are the same table: whether they are at the
--- same path.
--- @param st OwnershipState
--- @param id NodeId
--- @param n SrcBinOp
--- @mut st
local function check_eq(st, id, n)
    local l = value_of(st, n.lhs)
    local r = value_of(st, n.rhs)
    if frozen_value(st, n.lhs) or frozen_value(st, n.rhs) then
        -- one may be at many paths
        report(st, 'E-ownership', id, 'frozen-eq')
    elseif l.path == nil or r.path == nil then
        st.out.same[id] = false
    elseif l.path.root == r.path.root then
        -- one table when every pair of indices is equal
        local pairs = #l.path.steps == #r.path.steps and pairs_to(st, l.path, r.path, #l.path.steps, true) or nil
        if pairs == nil then
            st.out.same[id] = false
        else
            st.out.same[id] = #pairs == 0 or pairs
        end
    elseif l.param and not l.mut and r.param and not r.mut then
        -- a caller may pass one table as both
        report(st, 'E-ownership', id, 'borrowed-eq')
    else
        st.out.same[id] = false
    end
end

--- Checks the table rules in exec code, and finds the places that marked code writes.
--- @param src SrcArena
--- @param idx NodeIndex
--- @param res Resolution
--- @param typeinfo TypeInfo
--- @param tt TypeTab
--- @param live Liveness
--- @return Ownership out
--- @return Diag[] diags
function M.run(src, idx, res, typeinfo, tt, live)
    --- @type OwnershipState
    local st = {
        src = src,
        idx = idx,
        res = res,
        typeinfo = typeinfo,
        tt = tt,
        live = live,
        aliased = {},
        moves = {},
        frozen_tables = {},
        frozen_elems = {},
        out = { paths = {}, aliases = {}, same = {}, pending_at = {}, iterated = {} },
        diags = {},
    }
    -- an alias's value is at a path that names no alias declared after it
    for _, id in ipairs(idx.by_tag.Local or {}) do
        if is_exec(st, id) then
            find_aliases(st, id)
        end
    end
    for _, id in ipairs(idx.by_tag.Forin or {}) do
        if is_exec(st, id) then
            find_iterated(st, id)
        end
    end
    for _, id in ipairs(idx.by_tag.Local or {}) do
        if is_exec(st, id) then
            check_local(st, id)
        end
    end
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
    for _, id in ipairs(idx.by_tag.Call or {}) do
        local op = typeinfo.ops[id]
        if is_exec(st, id) and op ~= nil and op.op == 'call' then
            check_call(st, id)
        elseif is_exec(st, id) and res.table_calls[id] ~= nil and op ~= nil then
            check_table_call(st, id, res.table_calls[id])
        end
    end
    for _, id in ipairs(idx.by_tag.Return or {}) do
        local v = (src.nodes[id] --[[@as SrcReturn]]).values[1]
        if is_exec(st, id) and v ~= nil then
            store(st, v, frozen_binder(st, returned_to(st, id)), true)
        end
    end
    -- after every other store, which says which constructors build frozen tables
    for _, id in ipairs(idx.by_tag.TableField or {}) do
        local n = src.nodes[id] --[[@as SrcTableField]]
        if is_exec(st, id) then
            store(st, n.value, frozen_item(st, id), false)
        end
    end
    --- @type table<NodeId, TableMove[]>
    local by_root = {}
    --- @type NodeId[]
    local roots_moved = {}
    for _, m in ipairs(st.moves) do
        check_move(st, m)
        if by_root[m.root] == nil then
            by_root[m.root] = {}
            roots_moved[#roots_moved + 1] = m.root
        end
        local list = by_root[m.root]
        list[#list + 1] = m
    end
    for _, root in ipairs(roots_moved) do
        check_moves_together(st, root, by_root[root])
    end
    for _, id in ipairs(idx.by_tag.BinOp or {}) do
        local n = src.nodes[id] --[[@as SrcBinOp]]
        if is_exec(st, id) and (n.op == 'eq' or n.op == 'ne') and is_table(st, n.lhs) then
            check_eq(st, id, n)
        end
    end
    return st.out, st.diags
end

return M
