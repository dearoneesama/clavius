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

local diag = require 'clavius.ir.diag'
local source_nodes = require 'clavius.ir.source_nodes'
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

--- @class Ownership
--- @field paths table<NodeId, FieldPath> the place that each assignment target in marked code names, and each argument of a `---@mut` parameter in exec code
--- @field aliases table<NodeId, FieldPath> the path that each alias in exec code names, by its Binder
--- @field same table<NodeId, boolean> whether the operands of each exec `==` and `~=` on tables are one table

--- @class OwnershipState
--- @field src SrcArena
--- @field idx NodeIndex
--- @field res Resolution
--- @field typeinfo TypeInfo
--- @field tt TypeTab
--- @field live Liveness
--- @field aliased NodeId[] the Binders of the aliases, in node order
--- @field moves TableMove[] the tables that exec code moves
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

--- Returns whether two steps of paths may name the same place.
--- @param x PathStep
--- @param y PathStep
--- @return boolean
local function same_step(x, y)
    if type(x) == 'string' or type(y) == 'string' then
        return x == y
    end
    return true
end

--- Returns whether the path `a` may be a prefix of `b`, or the same path when `strict` is false.
--- @param a FieldPath
--- @param b FieldPath
--- @param strict boolean
--- @return boolean
local function is_prefix(a, b, strict)
    if a.root ~= b.root or #a.steps > #b.steps or (strict and #a.steps == #b.steps) then
        return false
    end
    for i, s in ipairs(a.steps) do
        if not same_step(s, b.steps[i]) then
            return false
        end
    end
    return true
end

--- Returns whether two paths may name the same place.
--- @param a FieldPath
--- @param b FieldPath
--- @return boolean
local function same_path(a, b)
    return #a.steps == #b.steps and is_prefix(a, b, false)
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

--- Returns whether one path is a prefix of the other, or both are the same: then they share a table.
--- @param a FieldPath
--- @param b FieldPath
--- @return boolean
local function overlap(a, b)
    return is_prefix(a, b, false) or is_prefix(b, a, false)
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
        for i, a in ipairs(n.args) do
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
        if target ~= nil and is_prefix(target, path, false) then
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
        if read ~= nil and overlap(read, path) then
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

--- Checks the moves of one statement or condition: each table moves once, and nothing in it writes a
--- table that moves.
--- @param st OwnershipState
--- @param root NodeId
--- @param moves TableMove[] its moves
--- @mut st
local function check_moves_together(st, root, moves)
    --- @type FieldPath[]
    local paths = {}
    --- @type NodeId[]
    local moved = {} -- the value of each of `paths`
    for _, m in ipairs(moves) do
        local path = M.path_of(st, m.node)
        if path ~= nil then
            for _, other in ipairs(paths) do
                if overlap(path, other) then
                    report(st, 'E-ownership', m.node, 'moved-twice')
                    break
                end
            end
            paths[#paths + 1] = path
            moved[#moved + 1] = m.node
        end
    end
    local n = st.src.nodes[root]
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
                -- a target that replaces the moved table, or a table holding it, is how a field's table moves
                local replaces = n.tag == 'Set' and st.src.nodes[above].tag == 'Set' and is_prefix(written, path, false)
                -- an argument that shares a table with a moved one of the same call is `call-overlap`'s
                local same_call = st.src.nodes[above].tag == 'Call' and above == st.idx.parent[moved[i]]
                if overlap(written, path) and not replaces and not same_call then
                    report(st, 'E-ownership', w, 'moved-write')
                    break
                end
            end
        end
    end
end

--- Checks that no alias live after the assignment `id` names a path that its target `t` replaces: the
--- alias would keep the table that was there.
--- @param st OwnershipState
--- @param id NodeId
--- @param t NodeId
--- @mut st
local function check_alias_writes(st, id, t)
    local target = st.out.paths[t]
    local after = st.live.after[id]
    for _, binder in ipairs(st.aliased) do
        local alias = st.out.aliases[binder]
        if after[binder] and target ~= nil and is_prefix(target, alias, false) then
            report(st, 'E-ownership', t, 'alias-write', { binder })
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
            if a ~= nil and b ~= nil and same_path(a, b) then
                report(st, 'E-unsupported-feature', t, 'repeated-target')
                break
            elseif a ~= nil and b ~= nil and (is_prefix(a, b, true) or is_prefix(b, a, true)) then
                report(st, 'E-ownership', t, 'target-overlap', { n.targets[i] })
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
                if is_prefix(written, into, true) then
                    report(st, 'E-ownership', a, 'target-call', { t })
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
        if decl ~= nil and st.out.aliases[decl] ~= nil then
            -- the alias's path at a later use would depend on which assignment reached it
            report(st, 'E-ownership', t, 'alias-assign')
        elseif st.src.nodes[t].tag == 'Index' and target.param and not target.mut then
            report(st, 'E-ownership', t, 'borrowed-write')
        elseif is_table(st, t) and target.param and #assert(target.path).steps == 0 then
            -- the caller's table would stay as it was, while the function's model of it changed
            report(st, 'E-ownership', t, 'param-assign')
        elseif v ~= nil then
            add_move(st, v, false)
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
        if path ~= nil and n.names[i] ~= nil then
            st.out.aliases[n.names[i]] = path
            st.aliased[#st.aliased + 1] = n.names[i]
        end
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
    for _, arg in ipairs(call.args) do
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
        if used and is_prefix(path, st.out.aliases[binder], true) then
            report(st, 'E-ownership', a, 'alias-call', { binder })
            return
        end
    end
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
        -- a moved argument is the callee's, so nothing else of the call may share it either
        muts[i] = mut or st.res.move[fn.params[i]] == true
        paths[i] = is_table(st, a) and v.path or false
        if st.res.move[fn.params[i]] then
            add_move(st, a, false)
        end
        if mut and v.path == nil then
            report(st, 'E-ownership', a, 'mut-arg')
        elseif mut and v.param and not v.mut then
            report(st, 'E-ownership', a, 'borrowed-write')
        elseif mut then
            st.out.paths[a] = v.path
            check_alias_calls(st, id, a)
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

--- Decides whether the operands of a table `==` or `~=` are the same table: whether they are at the
--- same path.
--- @param st OwnershipState
--- @param id NodeId
--- @param n SrcBinOp
--- @mut st
local function check_eq(st, id, n)
    local l = value_of(st, n.lhs)
    local r = value_of(st, n.rhs)
    if l.path == nil or r.path == nil then
        st.out.same[id] = false
    elseif l.path.root == r.path.root then
        st.out.same[id] = same_path(l.path, r.path)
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
        out = { paths = {}, aliases = {}, same = {} },
        diags = {},
    }
    -- an alias's value is at a path that names no alias declared after it
    for _, id in ipairs(idx.by_tag.Local or {}) do
        if is_exec(st, id) then
            find_aliases(st, id)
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
        end
    end
    for _, id in ipairs(idx.by_tag.TableField or {}) do -- constructor fields
        local n = src.nodes[id] --[[@as SrcTableField]]
        if is_exec(st, id) then
            add_move(st, n.value, false)
        end
    end
    for _, id in ipairs(idx.by_tag.Return or {}) do
        local v = (src.nodes[id] --[[@as SrcReturn]]).values[1]
        if is_exec(st, id) and v ~= nil then
            add_move(st, v, true)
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
