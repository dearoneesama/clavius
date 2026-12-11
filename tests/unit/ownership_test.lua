local markers = require 'support.markers'

-- the start of each case's one region, with the classes that the cases share
local CLASSES = [=[
    ---@class Q
    ---@field on boolean

    ---@class P
    ---@field x integer
    ---@field q Q
    ---@field r Q

]=]

describe('ownership', function()
    it('writes a table only through a local or a `---@mut` parameter', function()
        markers.expect_diags('ownership', CLASSES .. [=[
            ---@clavius begin
            ---@param a P
            ---@param b P
            ---@mut a
            local function f(a, b)
                a.x = 1
                a.q.on = true
                b.x = 1 --! E-ownership
                b.q.on = true --! E-ownership
                ---@type P
                local c = { x = 1, q = { on = true }, r = { on = true } }
                c.q.on = false
            end
            ---@clavius end
        ]=])
    end)

    it('never replaces a table parameter', function()
        markers.expect_diags('ownership', CLASSES .. [=[
            ---@clavius begin
            ---@return P
            local function make()
                return { x = 1, q = { on = true }, r = { on = true } }
            end

            ---@param a P
            ---@param n integer
            ---@mut a
            local function f(a, n)
                a = make() --! E-ownership
                n = 2
                local c = make()
                c = make()
                c = { x = 1, q = { on = true }, r = { on = true } }
                local x = a.q.on
            end
            ---@clavius end
        ]=])
    end)

    it('reads and writes through an alias the table at its path', function()
        markers.expect_diags('ownership', CLASSES .. [=[
            ---@clavius begin
            ---@param q Q
            ---@mut q
            local function flip(q)
                q.on = not q.on
            end

            ---@param a P
            ---@param b P
            ---@return Q
            ---@mut a
            local function f(a, b)
                local q = a.q
                q.on = true
                flip(q)
                local r = b.q
                local on = r.on
                r.on = on --! E-ownership
                flip(r) --! E-ownership
                local s = r
                if on then
                    return s --! E-ownership
                end
                return q --! E-ownership
            end
            ---@clavius end
        ]=])
    end)

    it('never assigns an alias', function()
        markers.expect_diags('ownership', CLASSES .. [=[
            ---@clavius begin
            ---@param a P
            ---@mut a
            local function f(a)
                local q = a.q
                q = a.r --! E-ownership
                local on = q.on
                q = { on = on } --! E-ownership
                ---@type Q
                local r = { on = true }
                r = { on = false }
            end
            ---@clavius end
        ]=])
    end)

    it("replaces no table that a live alias's path names", function()
        markers.expect_diags('ownership', CLASSES .. [=[
            ---@clavius begin
            ---@param a P
            ---@param n integer
            ---@mut a
            local function f(a, n)
                local q = a.q
                a.q.on = true
                a.r = { on = true }
                a.q = { on = false } --! E-ownership
                q.on = false
                a.q = { on = true }
                ---@type P
                local c = { x = 1, q = { on = true }, r = { on = true } }
                local p = c
                local cq = p.q
                c = { x = 2, q = { on = true }, r = { on = true } } --! E-ownership
                c.q = { on = false } --! E-ownership
                local on = cq.on
                c = { x = 3, q = { on = on }, r = { on = true } }
            end

            ---@param a P
            ---@param n integer
            ---@mut a
            local function g(a, n)
                local q = a.q
                if n > 0 then
                    a.q = { on = true }
                else
                    q.on = true
                end
                local r = a.r
                ---@decrease n
                while n > 0 do
                    r.on = true
                    a.r = { on = false } --! E-ownership
                    n = n - 1
                end
            end
            ---@clavius end
        ]=])
    end)

    it("calls nothing that may replace a table that a live alias's path names", function()
        markers.expect_diags('ownership', CLASSES .. [=[
            ---@clavius begin
            ---@param p P
            ---@mut p
            local function reset(p) end

            ---@param p P
            ---@return boolean
            ---@mut p
            local function check(p)
                return true
            end

            ---@param q Q
            ---@mut q
            local function flip(q) end

            ---@param p P
            ---@param q Q
            ---@mut p
            local function step(p, q) end

            ---@param a P
            ---@param b P
            ---@mut a
            ---@mut b
            local function f(a, b)
                local s = a.q
                step(a, s) --! E-ownership
                local q = a.q
                reset(b)
                reset(a) --! E-ownership
                flip(a.q)
                flip(q)
                local on = check(a) and q.on --! E-ownership
                reset(a)
                local r = a.r
                local x = check(a) --! E-ownership
                ---@assert r.on == r.on
            end
            ---@clavius end
        ]=])
    end)

    it("moves no parameter's table, and one in a field of a `---@mut` one only by replacing the field", function()
        markers.expect_diags('ownership', CLASSES .. [=[
            ---@clavius begin
            ---@param a P
            ---@param b P
            ---@param q Q
            ---@mut a
            local function f(a, b, q)
                a.q = { on = true }
                a.q = q --! E-ownership
                a.r = a.q --! E-ownership
                a.q = a.q
                ---@type Q
                local r = { on = false }
                r = q --! E-ownership
                r = b.q --! E-ownership
                r, a.q = a.q, { on = true }
                r, b.q = b.q, { on = true } --! E-ownership E-ownership
                ---@type P
                local c = { x = 1, q = q, r = { on = true } } --! E-ownership
                local s = q
                local t = a.q
                ---@type P
                local w = { x = 1, q = { on = true }, r = { on = true } }
                w = a --! E-ownership
            end

            ---@param a P
            ---@return P
            ---@mut a
            local function g(a)
                return { x = 1, q = a.q, r = { on = true } } --! E-ownership
            end

            ---@param a P
            ---@mut a
            local function h(a)
                ---@type Q
                local r = { on = false }
                r = a.q --! E-ownership
            end
            ---@clavius end
        ]=])
    end)

    it("moves a local's table only when the local isn't used afterwards", function()
        markers.expect_diags('ownership', CLASSES .. [=[
            ---@clavius begin
            ---@return P
            local function make()
                return { x = 1, q = { on = true }, r = { on = true } }
            end

            ---@param a P
            ---@param n integer
            ---@mut a
            local function f(a, n)
                ---@type Q
                local t = { on = true }
                a.q = t
                ---@type Q
                local u = { on = true }
                a.r = u --! E-ownership
                local on = u.on
                ---@type Q
                local v = { on = true }
                ---@type P
                local c = { x = 1, q = v, r = { on = true } }
                ---@type Q
                local w = { on = true }
                if n > 0 then
                    a.q = w
                else
                    w.on = false
                end
                ---@type Q
                local y = { on = true }
                ---@decrease n
                while n > 0 do
                    a.q = y --! E-ownership
                    n = n - 1
                end
                ---@type Q
                local z = { on = true }
                ---@decrease -n
                while n < 0 do
                    a.q = z
                    z = { on = false }
                    n = n + 1
                end
                local d = make()
                local dq = d.q
                local e = make()
                e = d --! E-ownership
                local off = dq.on
                local s1 = make()
                local s2 = make()
                s1, s2 = s2, s1
                a.x = s1.x + s2.x
            end
            ---@clavius end
        ]=])
    end)

    it("moves a table from a local's field only when the same assignment replaces it, or the local isn't used afterwards", function()
        markers.expect_diags('ownership', CLASSES .. [=[
            ---@clavius begin
            ---@return P
            local function make()
                return { x = 1, q = { on = true }, r = { on = true } }
            end

            ---@param a P
            ---@mut a
            local function f(a)
                local c = make()
                ---@type Q
                local x = { on = true }
                x = c.q --! E-ownership
                x, c.q = c.q, { on = false }
                c.q, c.r = c.r, c.q
                x, c = c.q, make()
                a.q, c.q = c.q, { on = true }
                local p = c.r
                a.r = p --! E-ownership
                ---@type P
                local d = { x = 1, q = c.q, r = { on = true } } --! E-ownership
                c.x = 2
            end

            ---@param a P
            ---@param n integer
            ---@mut a
            local function k(a, n)
                local c = make()
                a.q = c.q
                local d = make()
                local dr = d.r
                a.r = d.q --! E-ownership
                local on = dr.on
                local e = make()
                ---@decrease n
                while n > 0 do
                    a.q = e.q --! E-ownership
                    n = n - 1
                end
            end

            ---@return Q
            local function g()
                local c = make()
                return c.q
            end

            ---@return P
            local function h()
                local c = make()
                return { x = 1, q = c.q, r = c.r }
            end
            ---@clavius end
        ]=])
    end)

    it('moves each table once in a statement, and writes none that it moves', function()
        markers.expect_diags('ownership', CLASSES .. [=[
            ---@clavius begin
            ---@return P
            local function make()
                return { x = 1, q = { on = true }, r = { on = true } }
            end

            ---@param q Q
            ---@return Q
            ---@mut q
            local function touch(q)
                return { on = q.on }
            end

            ---@param a P
            ---@mut a
            local function f(a)
                ---@type Q
                local t = { on = true }
                a.q, a.r = t, t --! E-ownership
                local c = make()
                ---@type Q
                local x = { on = true }
                ---@type Q
                local y = { on = true }
                x, y, c.q = c.q, c.q, { on = true } --! E-ownership
                local e = make()
                local holder = make()
                holder, x, e = e, e.q, make() --! E-ownership
                ---@type Q
                local u = { on = true }
                a.q, u.on = u, false --! E-ownership
                ---@type Q
                local w = { on = true }
                a.r, x = w, touch(w) --! E-ownership
                ---@type Q
                local z = { on = true }
                ---@type P
                local g = { x = 1, q = z, r = touch(a.r) }
            end
            ---@clavius end
        ]=])
    end)

    it('owns a `---@move` parameter, and moves the table that a caller passes it', function()
        markers.expect_diags('ownership', CLASSES .. [=[
            ---@clavius begin
            ---@param q Q
            ---@return Q
            ---@move q
            local function keep(q)
                q.on = true
                return q
            end

            ---@param q Q
            ---@param n integer
            ---@move q
            local function store(q, n)
                ---@type P
                local c = { x = n, q = q, r = { on = true } }
                q = { on = false }
            end

            ---@param q Q
            ---@return boolean
            ---@move q
            local function set(q)
                q.on = true
                return true
            end

            ---@param q Q
            ---@param r Q
            ---@move q
            local function look(q, r) end

            ---@param q Q
            ---@param r Q
            ---@move q
            ---@mut r
            local function give(q, r) end

            ---@param p P
            ---@param o P
            ---@move p
            ---@mut o
            local function take(p, o)
                ---@type Q
                local x = { on = true }
                x = p.r --! E-ownership
                p.x = 1
                o.q = p.q
            end

            ---@param a P
            ---@param b P
            ---@mut a
            local function f(a, b)
                ---@type Q
                local t = { on = true }
                local k = keep(t)
                ---@type Q
                local u = { on = true }
                k = keep(u) --! E-ownership
                local on = u.on
                k = keep({ on = true })
                k = keep(a.q) --! E-ownership
                k = keep(b.q) --! E-ownership
                k, a.q = keep(a.q), { on = false }
                ---@type Q
                local w = { on = true }
                look(w, w) --! E-ownership
                ---@type Q
                local z = { on = true }
                give(z, z) --! E-ownership
                ---@type Q
                local s = { on = false }
                local seen = set(s) and s.on --! E-ownership
                ---@type Q
                local v = { on = true }
                v = keep(v)
                v.on = false
            end
            ---@clavius end
        ]=])
    end)

    it("fixes each target's table before the values: no target is inside another, and no call replaces it", function()
        markers.expect_diags('ownership', CLASSES .. [=[
            ---@clavius begin
            ---@param p P
            ---@return boolean
            ---@mut p
            local function reset(p)
                return true
            end

            ---@param q Q
            ---@return boolean
            ---@mut q
            local function check(q)
                return true
            end

            ---@param a P
            ---@mut a
            local function f(a)
                a.x, a.q.on = 1, true
                a.q, a.q.on = { on = true }, true --! E-ownership
                a.q.on, a.q = true, { on = true } --! E-ownership
                a.x, a.x = 1, 2 --! E-unsupported-feature
                local q = a.q
                q.on, a.q.on = true, false --! E-unsupported-feature
                a.q.on = reset(a) --! E-ownership
                a.q.on, a.r.on = reset(a), true --! E-ownership
                a.q.on = check(a.q)
                a.q = { on = reset(a) }
                local p = a.r
                p.on = reset(a) --! E-ownership
            end
            ---@clavius end
        ]=])
    end)

    it('returns no parameter or table in one', function()
        markers.expect_diags('ownership', CLASSES .. [=[
            ---@clavius begin
            ---@param a P
            ---@param n integer
            ---@return Q
            local function f(a, n)
                if n > 0 then
                    return a.q --! E-ownership
                end
                ---@type P
                local c = { x = 1, q = { on = true }, r = { on = true } }
                if n > 1 then
                    return c.q
                end
                return { on = true }
            end

            ---@param a P
            ---@return P
            local function g(a)
                return a --! E-ownership
            end

            ---@param a P
            ---@return integer
            local function h(a)
                return a.x
            end
            ---@clavius end
        ]=])
    end)

    it('takes a place that the caller may write as each `---@mut` argument', function()
        markers.expect_diags('ownership', CLASSES .. [=[
            ---@clavius begin
            ---@param q Q
            ---@mut q
            local function flip(q)
                q.on = not q.on
            end

            ---@return Q
            local function make()
                return { on = true }
            end

            ---@param a P
            ---@param b P
            ---@mut a
            local function f(a, b)
                flip(a.q)
                flip((a.q))
                flip(b.q) --! E-ownership
                ---@type Q
                local c = { on = true }
                flip(c)
                flip({ on = true }) --! E-ownership
                flip(make()) --! E-ownership
            end
            ---@clavius end
        ]=])
    end)

    it('lets no argument share a table with a `---@mut` one', function()
        markers.expect_diags('ownership', CLASSES .. [=[
            ---@clavius begin
            ---@param a P
            ---@param q Q
            ---@param n integer
            ---@mut a
            local function step(a, q, n) end

            ---@param q Q
            ---@param r Q
            ---@mut q
            ---@mut r
            local function both(q, r) end

            ---@param q Q
            ---@param a P
            ---@mut a
            local function back(q, a) end

            ---@param a P
            ---@param q Q
            local function look(a, q) end

            ---@param a P
            ---@param b P
            ---@mut a
            ---@mut b
            local function f(a, b)
                step(a, b.q, a.x)
                step(a, a.q, 1) --! E-ownership
                back(a.q, a) --! E-ownership
                look(a, a.q)
                both(a.q, b.q)
                both(a.q, a.r)
                both(a.q, a.q) --! E-ownership
                both((a.q), a.q) --! E-ownership
                ---@type P
                local c = { x = 1, q = { on = true }, r = { on = true } }
                step(c, c.q, 1) --! E-ownership
                step(c, a.q, c.x)
            end
            ---@clavius end
        ]=])
    end)

    it('takes tables in assignments of several names, and compares tables in exec code unless both are lent read-only', function()
        markers.expect_diags('ownership', CLASSES .. [=[
            ---@clavius begin
            ---@return Q
            local function make()
                return { on = true }
            end

            ---@param a P
            ---@param b P
            ---@param m P
            ---@post a == b or a ~= b
            ---@mut m
            local function f(a, b, m)
                local c, d = make(), make()
                ---@type Q
                local e = make()
                local g = 1
                e, g = make(), 2
                local h = a == b --! E-ownership
                h = a ~= b --! E-ownership
                h = a.q == b.q --! E-ownership
                h = a.q == a.r
                h = c == d
                h = e == a.q
                h = m == a
                h = make() == a.q
                local i = a.x == b.x
                ---@assert a == b
            end
            ---@clavius end
        ]=])
    end)

    it("takes a place as a host function's `---@mut` argument", function()
        markers.expect_diags(
            'ownership',
            [=[
            ---@clavius begin
            ---@param v V
            ---@mut v
            local function f(v)
                host.nudge(v)
                host.nudge({ x = 1 }) --! E-ownership
            end
            ---@clavius end
            ]=],
            [=[
            ---@meta host
            ---@class V
            ---@field x integer

            ---@extern
            ---@param v V
            ---@mut v
            function host.nudge(v) end
            ]=]
        )
    end)

    it('writes an element of a Seq only through a local or a `---@mut` parameter', function()
        markers.expect_diags(
            'ownership',
            [=[
            ---@clavius begin
            ---@param a integer[]
            ---@param b integer[]
            ---@mut a
            local function f(a, b)
                a[1] = 1
                a[#a + 1] = 2
                b[1] = 1 --! E-ownership
                b[#b] = nil --! E-ownership
            end
            ---@clavius end
        ]=]
        )
    end)

    it('leaves the solver what indices decide: that paths a rule needs apart differ in some index', function()
        local text = CLASSES
            .. [=[
            ---@clavius begin

            ---@param s P
            ---@mut s
            local function g(s) end

            ---@param a P
            ---@param b Q
            ---@mut a
            ---@mut b
            ---@return boolean
            local function two(a, b) return true end

            ---@param ps P[]
            ---@param t integer[]
            ---@param i integer
            ---@param j integer
            ---@mut ps
            ---@mut t
            local function f(ps, t, i, j)
                local p = ps[i].q
                ps[j] = ps[#ps] -- alias-write, and moving `ps[#ps]` replaced by no target is path-move's
                --! E-ownership
                g(ps[j]) -- alias-call
                p.on = true
                local on = two(ps[i], ps[j].q) -- call-overlap
                t[i], t[j] = 1, 2 -- repeated-target, unless the values are equal
                ps[i], ps[j] = ps[j], ps[i] -- repeated-target, and moved-twice unless the targets are one
                ps[i], ps[j].q = { x = 1, q = { on = true }, r = { on = true } }, { on = true } -- target-overlap
                ps[i].q.on = two(ps[j], ps[i].r) -- call-overlap and target-call
                t[i], t[i] = 1, 2 --! E-unsupported-feature
                t[1], t[1] = 1, 2 --! E-unsupported-feature
                on = two(ps[i], ps[i].q) --! E-ownership
                ---@type P[]
                local qs = {}
                ---@type Q
                local x = { on = false }
                x, qs[j].q.on = qs[i].q, true -- moved-write
            end

            ---@clavius end
        ]=]
        local c = markers.expect_diags('ownership', text)
        text = c.files[c.file].text
        local own = assert(c.ownership)
        local found = {}
        local pending = {}
        for id in ipairs(c.src.nodes) do
            for _, p in ipairs(own.pending_at[id] or {}) do
                pending[#pending + 1] = p
            end
        end
        for _, p in ipairs(pending) do
            local span = c.src.spans[p.node]
            local line = text:sub(span.start, span.finish):match '^[^\n]*'
            local parts = {}
            for _, pair in ipairs(p.differ) do
                local a = c.src.spans[pair[1]]
                local b = c.src.spans[pair[2]]
                parts[#parts + 1] = ('%s~=%s'):format(text:sub(a.start, a.finish), text:sub(b.start, b.finish))
            end
            local extra = (p.same and ' or same' or '') .. (p.values and ' or values' or '')
            found[#found + 1] = ('%s: %s%s'):format(line, table.concat(parts, ' '), extra)
        end
        assert.are.same({
            'ps[j] = ps[#ps]: j~=i',
            'g(ps[j]): j~=i',
            'two(ps[i], ps[j].q): i~=j',
            't[i], t[j] = 1, 2: i~=j or values',
            'ps[i], ps[j] = ps[j], ps[i]: i~=j or values',
            'ps[i], ps[j] = ps[j], ps[i]: i~=j or same',
            'ps[i], ps[j].q = { x = 1, q = { on = true }, r = { on = true } }, { on = true }: i~=j',
            'two(ps[j], ps[i].r): j~=i',
            'ps[i].q.on = two(ps[j], ps[i].r): j~=i',
            'x, qs[j].q.on = qs[i].q, true: j~=i',
        }, found)
    end)

    it('decides `==` on elements of one Seq by their indices', function()
        local text = CLASSES
            .. [=[
            ---@clavius begin
            ---@param ps P[]
            ---@param i integer
            ---@param j integer
            local function f(ps, i, j)
                local a = ps[i] == ps[j]
                local b = ps[i] == ps[i]
                local c = ps[i].q == ps[j].r
            end
            ---@clavius end
        ]=]
        local c = markers.expect_diags('ownership', text)
        text = c.files[c.file].text
        local found = {}
        for id, n in ipairs(c.src.nodes) do
            local same = assert(c.ownership).same[id]
            if n.tag == 'BinOp' and same ~= nil then
                local span = c.src.spans[id]
                local pairs = {}
                for _, pair in ipairs(type(same) == 'table' and same or {}) do
                    local x = c.src.spans[pair[1]]
                    local y = c.src.spans[pair[2]]
                    pairs[#pairs + 1] = ('%s==%s'):format(text:sub(x.start, x.finish), text:sub(y.start, y.finish))
                end
                local value = type(same) == 'boolean' and tostring(same) or table.concat(pairs, ' ')
                found[#found + 1] = ('%s: %s'):format(text:sub(span.start, span.finish), value)
            end
        end
        assert.are.same({ 'ps[i] == ps[j]: i==j', 'ps[i] == ps[i]: true', 'ps[i].q == ps[j].r: false' }, found)
    end)

    it('takes a place that the caller may write as the Seq of `table.insert` and `table.remove`', function()
        markers.expect_diags('ownership', CLASSES .. [=[
            ---@clavius begin

            ---@return P[]
            local function make()
                return {}
            end

            ---@param ps P[]
            ---@param qs P[]
            ---@param p P
            ---@mut ps
            ---@move p
            local function f(ps, qs, p)
                table.insert(ps, p)
                table.insert(qs, { x = 1, q = { on = true }, r = { on = true } }) --! E-ownership
                table.insert(ps, ps[1]) --! E-ownership E-ownership
                local n = table.maxn(qs)
                local m = table.remove(make()) --! E-ownership
                local taken = table.remove(ps)
                taken.x = 1
            end

            ---@clavius end
        ]=])
    end)

    it('takes the Seq of `table.insert` and `table.remove` as a `---@mut` argument, past a live alias of an element', function()
        markers.expect_diags('ownership', CLASSES .. [=[
            ---@clavius begin
            ---@param ps P[]
            ---@param i integer
            ---@mut ps
            local function f(ps, i)
                local p = ps[i]
                local n = table.maxn(ps)
                table.insert(ps, { x = n, q = { on = true }, r = { on = true } }) --! E-ownership
                local q = table.remove(ps, 1) --! E-ownership
                p.x = q.x
                -- no alias is used after this one
                table.remove(ps)
            end
            ---@clavius end
            ]=])
    end)
end)
