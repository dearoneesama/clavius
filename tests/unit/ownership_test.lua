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

-- the classes that the cases about frozen tables share
local FROZEN = [=[
    ---@class S
    ---@field x integer

    ---@class B
    ---@field f_src S
    ---@field own S
    ---@field n integer
    ---@field f_all S[]
    ---@frozen f_src, f_all

    ---@class FSpan
    ---@frozen
    ---@field lo integer
    ---@field inner S

    ---@class H
    ---@field sp FSpan

    ---@class L
    ---@field spans FSpan[]
    ---@field list S[]

    ---@class Box
    ---@field inner S

    ---@class Outer
    ---@field box Box

    ---@class FOdd-name
    ---@frozen
    ---@field x integer

    ---@class FRec
    ---@frozen
    ---@field next FRec

    ---@class Opaques
    ---@field g FOdd-name
    ---@field r FRec

]=]

--- Returns each pending obligation of a run as the first line of its node, then the key pairs that must
--- differ and what else would do.
--- @param c CompilerContext
--- @return string[]
local function pending_lines(c)
    local text = c.files[c.file].text
    local own = assert(c.ownership)
    local found = {}
    for id in ipairs(c.src.nodes) do
        for _, p in ipairs(own.pending_at[id] or {}) do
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
    end
    return found
end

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

    it('treats an opaque value as a table that the caller lends', function()
        markers.expect_diags(
            'ownership',
            [=[
            ---@clavius begin
            ---@param s thread
            ---@mut s
            local function poke(s) end

            ---@param s thread
            ---@param t thread
            ---@return thread
            local function f(s, t)
                poke(s) --! E-ownership
                local u = s
                return t --! E-ownership
            end

            ---@param s thread
            ---@mut s
            ---@return thread
            local function g(s)
                poke(s)
                return s --! E-ownership
            end
            ---@clavius end
            ]=]
        )
    end)

    it('never writes a frozen table: through a frozen local, parameter or field, or a value of a frozen class', function()
        markers.expect_diags('ownership', FROZEN .. [=[
            ---@clavius begin
            ---@param s S
            ---@mut s
            local function poke(s) end

            ---@param src S
            ---@param b B
            ---@param sp FSpan
            ---@param l L
            ---@param fs S[]
            ---@frozen src, fs
            ---@mut b, l
            local function f(src, b, sp, l, fs)
                src.x = 1 --! E-ownership
                b.f_src.x = 1 --! E-ownership
                b.own.x = 1
                b.f_src = src
                sp.lo = 1 --! E-ownership
                sp.inner.x = 1 --! E-ownership
                l.spans[1].inner.x = 1 --! E-ownership
                l.list[1].x = 1
                poke(src) --! E-ownership
                poke(b.f_src) --! E-ownership
                poke(b.own)
                table.insert(fs, { x = 1 }) --! E-ownership
                table.insert(b.f_all, { x = 1 }) --! E-ownership
                local t = b.f_src
                t.x = 1 --! E-ownership
                for _, e in ipairs(fs) do
                    e.x = 1 --! E-ownership
                end
                ---@type S
                ---@frozen
                local u = { x = 1 }
                u.x = 2 --! E-ownership
                u = { x = 2 }
            end
            ---@clavius end
        ]=], nil, true)
    end)

    it('stores a frozen table only in a place that holds frozen ones, where an owned one moves in', function()
        markers.expect_diags('ownership', FROZEN .. [=[
            ---@clavius begin
            ---@param src S
            ---@param b B
            ---@param l L
            ---@param sp FSpan
            ---@frozen src
            ---@mut b, l
            ---@return S
            local function f(src, b, l, sp)
                b.own = src --! E-ownership
                b.f_src = src
                ---@type S
                local x = { x = 1 }
                x = src --! E-ownership
                ---@frozen
                local y = src
                ---@type B
                local w = { f_src = src, own = { x = 1 }, n = 1, f_all = {} }
                ---@type B
                local v = { f_src = src, own = src, n = 1, f_all = {} } --! E-ownership
                ---@type H
                local hd = { sp = sp }
                table.insert(l.list, src) --! E-ownership
                table.insert(l.spans, sp)
                table.insert(l.spans, l.spans[1])
                ---@type FSpan
                local sp2 = { lo = 1, inner = src }
                ---@type S
                local o = { x = 1 }
                ---@frozen
                local m = o --! E-ownership
                o.x = 2
                return src --! E-ownership
            end

            ---@param src S
            ---@frozen src
            ---@return S
            ---@frozen result
            local function g(src)
                return src
            end

            ---@param s S
            ---@move s
            local function keep(s) end

            ---@param sp FSpan
            ---@move sp
            ---@return FSpan
            local function pass(sp)
                return sp
            end

            ---@param b Box
            ---@frozen b
            ---@return Box
            ---@frozen result
            local function same_box(b)
                return b
            end

            ---@param fs S[]
            ---@frozen fs
            ---@return S[]
            ---@frozen result
            local function same_list(fs)
                return fs
            end

            ---@return B
            local function make() end

            ---@param src S
            ---@return Box
            ---@frozen src, result
            local function wrap(src)
                return { inner = src }
            end

            ---@param src S
            ---@param bx Box
            ---@param fs S[]
            ---@param g FOdd-name
            ---@param r FRec
            ---@frozen src, bx, fs
            local function k(src, bx, fs, g, r)
                local q = same_box(bx).inner --! E-ownership
                local d = make().f_src --! E-ownership
                for _, e in ipairs(same_list(fs)) do
                    e.x = 2 --! E-ownership
                end
                ---@type Outer
                ---@frozen
                local o = { box = { inner = src } }
                ---@type Outer
                ---@frozen
                local o3 = { box = ({ inner = src }) }
                ---@type Box
                ---@frozen
                local b3 = ({ inner = src })
                ---@type Outer
                local o2 = { box = { inner = src } } --! E-ownership
                ---@type Opaques
                local ops = { g = g, r = r }
            end

            ---@param src S
            ---@param sp FSpan
            ---@frozen src
            local function h(src, sp)
                keep(src) --! E-ownership
                local kept = pass(sp)
                local same = pass(sp) == pass(sp) --! E-ownership
                local a = g(src) --! E-ownership
                local a2 = (g(src)) --! E-ownership
                ---@frozen
                local c = g(src)
                c.x = 1 --! E-ownership
            end
            ---@clavius end
        ]=], nil, true)
    end)

    it('passes a `---@frozen` parameter a frozen table or a new one', function()
        markers.expect_diags('ownership', FROZEN .. [=[
            ---@clavius begin
            ---@param src S
            ---@frozen src
            local function use(src) end

            ---@param bx Box
            ---@frozen bx
            local function use_box(bx) end

            ---@param src S
            ---@param s S
            ---@param b B
            ---@frozen src
            ---@mut b
            local function f(src, s, b)
                use(src)
                use(b.f_src)
                use({ x = 1 })
                use_box({ inner = src })
                use(s) --! E-ownership
                use(b.own) --! E-ownership
                ---@type S
                local t = { x = 1 }
                use(t) --! E-ownership
            end
            ---@clavius end
        ]=])
    end)

    it('lets a frozen argument share a table with a `---@mut` one, and never compares a frozen table', function()
        markers.expect_diags('ownership', FROZEN .. [=[
            ---@clavius begin
            ---@param b B
            ---@param s S
            ---@mut b
            local function update(b, s) end

            ---@param b B
            ---@param src S
            ---@mut b
            ---@frozen src
            ---@return boolean
            local function f(b, src)
                update(b, b.f_src)
                update(b, b.own) --! E-ownership
                -- not an alias, so `b.f_src` may be replaced while it is used
                ---@frozen
                local d = b.f_src
                b.f_src = src
                local e = d.x
                return b.f_src == src --! E-ownership
            end
            ---@clavius end
        ]=])
    end)

    it('reads `---@frozen` in a `---@meta` file', function()
        markers.expect_diags(
            'ownership',
            [=[
            ---@clavius begin
            ---@param src S
            ---@frozen src
            local function f(src)
                local a = host.get(src) --! E-ownership
                ---@frozen
                local b = host.get(src)
            end
            ---@clavius end
            ]=],
            [=[
            ---@meta
            ---@class S
            ---@field x integer

            ---@extern
            ---@param s S
            ---@frozen s
            ---@return S
            ---@frozen result
            function host.get(s) end
            ]=]
        )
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
            ---@mut a, b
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
            ---@mut q, r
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
            ---@mut a, b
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
            ---@mut a, b
            ---@return boolean
            local function two(a, b) return true end

            ---@param ps P[]
            ---@param t integer[]
            ---@param i integer
            ---@param j integer
            ---@mut ps, t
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
        }, pending_lines(c))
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
        ]=], nil, true)
    end)

    it('lets `table.concat` read an array that the caller lends read-only', function()
        markers.expect_diags(
            'ownership',
            [=[
            ---@clavius begin
            ---@param t string[]
            ---@return string
            local function f(t)
                return table.concat(t)
            end
            ---@clavius end
            ]=],
            nil,
            true
        )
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
            ]=], nil, true)
    end)

    it('keeps the Seq of an `ipairs` loop, with its length, and aliases a table element for an iteration', function()
        local c = markers.expect_diags('ownership', CLASSES .. [=[
            ---@clavius begin

            ---@param p P
            ---@mut p
            local function g(p) end

            ---@param ps P[]
            ---@mut ps
            local function grow(ps) end

            ---@param s P[]
            ---@param t integer[]
            ---@param ps P[]
            ---@mut ps, t
            local function f(s, t, ps)
                for i, p in ipairs(ps) do
                    p.x = 1
                    g(p)
                    ps[i].x = 2
                    t[#t + 1] = 1
                    ps[#ps + 1] = p --! E-ownership E-ownership
                    ps = s --! E-ownership E-ownership
                    grow(ps) --! E-ownership
                    table.insert(ps, { x = 1, q = { on = true }, r = { on = true } }) --! E-ownership
                end
                for _, x in ipairs(t) do
                    t[1] = x
                    t[#t] = nil --! E-ownership
                end
            end

            ---@clavius end
        ]=], nil, true)
        local own = assert(c.ownership)
        local found = {}
        for id, n in ipairs(c.src.nodes) do
            if n.tag == 'Binder' and own.aliases[id] ~= nil then
                local alias = own.aliases[id]
                local steps = {}
                for i, step in ipairs(alias.steps) do
                    steps[i] = type(step) == 'string' and step or (c.src.nodes[step] --[[@as SrcBinder]]).name
                end
                found[#found + 1] = ('%s %s[%s]'):format(n.name, (c.src.nodes[alias.root] --[[@as SrcBinder]]).name, table.concat(steps, ']['))
            end
        end
        assert.are.same({ 'p ps[i]' }, found)
    end)

    it("leaves a pending obligation where a write may be at the place of an `ipairs` loop's Seq", function()
        local c = markers.expect_diags('ownership', CLASSES .. [=[
            ---@clavius begin

            ---@param ps P[]
            ---@mut ps
            local function grow(ps) end

            ---@param qs P[][]
            ---@param j integer
            ---@param k integer
            ---@mut qs
            local function f(qs, j, k)
                for _, p in ipairs(qs[k]) do
                    qs[j] = {}
                    qs[j][#qs[j] + 1] = { x = 1, q = { on = true }, r = { on = true } }
                    grow(qs[j])
                    table.remove(qs[j])
                    qs[k] = {}
                    k = j
                end
            end

            ---@clavius end
        ]=], nil, true)
        assert.are.same({
            'qs[j] = {}: j~=k',
            'qs[j][#qs[j] + 1] = { x = 1, q = { on = true }, r = { on = true } }: j~=k',
            'grow(qs[j]): j~=k',
            'table.remove(qs[j]): j~=k',
            -- the loop's `k` is the one when it started
            'qs[k] = {}: k~=k',
        }, pending_lines(c))
    end)

    it("resizes no `ipairs` loop's Seq, and pushes or pops on a Seq above it only past the loop's element, never by a call", function()
        local c = markers.expect_diags(
            'ownership',
            [=[
            ---@clavius begin

            ---@param t integer[]
            ---@param ts integer[][]
            ---@param k integer
            ---@mut t, ts
            local function f(t, ts, k)
                for _, x in ipairs(t) do
                    t[#t + 1] = x --! E-ownership
                    table.insert(t, x) --! E-ownership
                end
                for _, x in ipairs(ts[k]) do
                    ts[#ts + 1] = {}
                    ts[#ts] = nil
                    table.insert(ts, {}) --! E-ownership
                    table.remove(ts) --! E-ownership
                end
            end

            ---@clavius end
            ]=],
            nil,
            true
        )
        local keys = {}
        for i, d in ipairs(c.diags) do
            keys[i] = d.args[1]
        end
        assert.are.same({ 'frozen-length', 'iterated-call', 'iterated-call', 'iterated-call' }, keys)
        assert.are.same({ 'ts[#ts + 1] = {}: #ts + 1~=k', 'ts[#ts] = nil: #ts~=k' }, pending_lines(c))
    end)

    it('takes a key that no assignment changes as equal to itself across statements', function()
        local c = markers.expect_diags('ownership', CLASSES .. [=[
            ---@clavius begin

            ---@param ts integer[][][]
            ---@param ps P[]
            ---@param a integer
            ---@param b integer
            ---@mut ts, ps
            local function f(ts, ps, a, b)
                for _, x in ipairs(ts[a][b]) do
                    ts[a][b][#ts[a][b] + 1] = 1 --! E-ownership
                    ts[a][#ts[a] + 1] = {}
                end
                for i, p in ipairs(ps) do
                    ps[i] = { x = 1, q = { on = true }, r = { on = true } } --! E-ownership
                    p.x = 1
                end
                local q = ps[a]
                local c = b
                ps[a] = { x = 1, q = { on = true }, r = { on = true } } --! E-ownership
                local r = ps[c]
                c = 1
                ps[c] = { x = 1, q = { on = true }, r = { on = true } }
                q.x = r.x
            end

            ---@clavius end
        ]=])
        local text = c.files[c.file].text
        local found = {}
        for i, d in ipairs(c.diags) do
            local span = c.src.spans[d.node]
            found[i] = ('%s %s'):format(d.args[1], text:sub(span.start, span.finish))
        end
        assert.are.same({ 'frozen-length ts[a][b]', 'alias-write ps[i]', 'alias-write ps[a]' }, found)
        assert.are.same({
            'ts[a][#ts[a] + 1] = {}: #ts[a] + 1~=b',
            'ps[c] = { x = 1, q = { on = true }, r = { on = true } }: c~=a',
            -- `r` took `c` before it was assigned
            'ps[c] = { x = 1, q = { on = true }, r = { on = true } }: c~=c',
        }, pending_lines(c))
    end)
end)
