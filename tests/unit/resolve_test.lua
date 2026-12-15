local driver = require 'clavius.driver'
local markers = require 'support.markers'

--- Resolves `text` and returns, for each Id in id order, its name and the unique name of its Binder, or
--- `global`.
--- @param text string
--- @return string[]
local function refs(text)
    local c = driver.run_until('resolve', text, 1)
    assert.are.same({}, c.diags)
    local res = assert(c.res)
    local out = {}
    for id, n in ipairs(c.src.nodes) do
        if n.tag == 'Id' then
            local binder = res.decl[id]
            out[#out + 1] = ('%s %s'):format(n.name, binder and res.names[binder] or 'global')
        end
    end
    return out
end

describe('resolve', function()
    it('resolves each name to the nearest local before it', function()
        assert.are.same({ 'x x$1' }, refs 'local x = 1 local x = x')
        assert.are.same({ 'y global' }, refs 'do local y = 1 end local z = y')
        assert.are.same({ 'i global', 'i i$1' }, refs 'for i = i, 2 do local j = i end')
        assert.are.same({ 'i global', 'i global', 's s$1', 'i global' }, refs 'local s = 1 for i = i, i, s + i do end')
        assert.are.same({ 'k global', 'k k$1' }, refs 'for k in k do local j = k end')
        assert.are.same({ 'p p$2' }, refs 'local function f(p) return p end')
    end)

    it('lets a local function call itself, but not a function assigned to a local', function()
        assert.are.same({ 'f f$1' }, refs 'local function f() return f end')
        assert.are.same({ 'g global' }, refs 'local g = function() return g end')
    end)

    it("lets `until` see the locals of the loop's body", function()
        assert.are.same({ 'r r$1' }, refs 'repeat local r = 1 until r')
    end)

    it('treats a region as part of the enclosing scope', function()
        local text = [=[
            ---@clavius begin
            local x = 1
            ---@clavius end
            local y = x
        ]=]
        assert.are.same({ 'x x$1' }, refs(text))
    end)

    it('rejects unsupported kinds and operators', function()
        markers.expect_diags(
            'resolve',
            [=[
            ---@clavius begin
            local t = 1
            local a = 1 / 2 --! E-unsupported-feature
            local c = 2 ^ 2 --! E-unsupported-feature
            local g = function() end --! E-unsupported-feature
            for k in t do end --! E-unsupported-feature
            local k = ... --! E-unsupported-feature
            return t --! E-unsupported-feature
            ---@clavius end
            ]=]
        )
    end)

    it('reports only the outermost construct that it rejects', function()
        markers.expect_diags(
            'resolve',
            [=[
            ---@clavius begin
            for k in y do local z = 1 / w end --! E-unsupported-feature
            local a = (1 / x) + 1 --! E-unsupported-feature
            ---@clavius end
            ]=]
        )
    end)

    it('rejects unsupported forms', function()
        markers.expect_diags(
            'resolve',
            [=[
            ---@clavius begin
            local x, y = 1 --! E-unsupported-feature
            x, y = 1 --! E-unsupported-feature
            x, x = 1, 2 --! E-unsupported-feature
            local a = assert --! E-unsupported-feature
            local b = assert(x) --! E-unsupported-feature
            local local_assert = 1
            local_assert(x) --! E-unsupported-feature
            ---@clavius end
            ]=]
        )
    end)

    it('rejects every global but `assert` and `error`', function()
        markers.expect_diags(
            'resolve',
            [=[
            ---@clavius begin
            print(1) --! E-unsupported-call
            local f = math.floor --! E-unsupported-call
            local s = string.len(1) --! E-unsupported-call
            pcall(1) --! E-banned-call
            debug.traceback() --! E-banned-call
            local g = _G --! E-banned-call
            local y = undefined + 1 --! E-banned-global
            undefined = 1 --! E-banned-global
            frob(1) --! E-banned-global
            ---@clavius end
            ]=]
        )
    end)

    it('bans goto and labels', function()
        markers.expect_diags(
            'resolve',
            [=[
            ---@clavius begin
            goto done --! E-banned-goto
            ::done:: --! E-banned-goto
            ---@clavius end
            ]=]
        )
    end)

    it('resolves a contract over the parameters, and the value in a `---@post`', function()
        local text = [=[
            ---@clavius
            ---@param n integer
            ---@pre n > 0
            ---@post sum > n
            ---@return integer sum
            local function f(n)
                local sum = n + 1
                return sum
            end
            ---@clavius
            ---@post result
            ---@return boolean
            local function g()
                return true
            end
            ---@clavius
            ---@param result integer
            ---@post value > result
            ---@return integer value
            local function h(result)
                local value = result + 1
                local sum = value * 2
                local result = sum
                return result
            end
        ]=]
        assert.are.same({
            'n n$2',
            'sum sum$3',
            'n n$2',
            'n n$2',
            'sum sum$4',
            'result result$6',
            'value value$9',
            'result result$8',
            'result result$8',
            'value value$10',
            'sum sum$11',
            'result result$12',
        }, refs(text))
    end)

    it('takes a `local` without values outside spec code, unless it also declares a function', function()
        markers.expect_diags(
            'resolve',
            [=[
            ---@clavius begin
            ---@type integer
            local x
            local w
            ---@type integer, integer
            local y, z = 1 --! E-unsupported-feature
            local v, f --! E-unsupported-feature
            function f() end
            ---@clavius end
            --[[@spec
            ---@return Int
            local function s()
                ---@type Int
                local v --! E-unsupported-feature
                return 1
            end
            ]]
            ]=]
        )
    end)

    it('builds tables anywhere but in contracts and loop annotations', function()
        markers.expect_diags(
            'resolve',
            [=[
            ---@clavius begin
            ---@class P
            ---@field x integer

            --[[@spec
            ---@param n int53
            ---@return P
            local function mk(n)
                return { x = n }
            end
            ]]

            ---@param p P
            ---@pre p == { x = 1 } --! E-unsupported-feature
            ---@post forall(function(n) return p ~= { x = n } end) --! E-unsupported-feature
            local function f(p)
                ---@ghost local q = { x = 1 }
                ---@invariant p ~= { x = i } --! E-unsupported-feature
                for i = 1, 2 do
                end
                ---@assert forall(function(n) return mk(n) ~= { x = n + 1 } end)
            end
            ---@clavius end
            ]=]
        )
    end)

    it('writes fields of locals only', function()
        markers.expect_diags(
            'resolve',
            [=[
            ---@clavius begin
            ---@class P
            ---@field x integer

            ---@param p P
            ---@mut p
            ---@return P
            local function f(p)
                p.x = 1
                f(p).x = 1 --! E-unsupported-feature
                local y = 1
                y, p.x = 1, 2
                p, p.x = p, 1
                ---@ghost p.x = 2 --! E-mode
                return { x = 1 }
            end
            ---@clavius end
            ---@clavius begin
            ---@class R
            ---@field y integer

            local s = 1
            ---@clavius end
            ]=]
        )
    end)

    it('checks `---@move`: one for a parameter, never with `---@mut`', function()
        markers.expect_diags(
            'resolve',
            [=[
            ---@clavius begin
            ---@class P
            ---@field x integer

            ---@param p P
            ---@param q P
            ---@move p
            ---@move p
            --! E-misplaced-directive
            ---@move z
            --! E-misplaced-directive
            ---@mut q
            ---@move q
            --! E-misplaced-directive
            local function f(p, q) end
            ---@clavius end
            ]=]
        )
    end)

    it('checks `---@frozen` above a function: once for a parameter or the value, never with another mode', function()
        local c = markers.expect_diags(
            'resolve',
            [=[
            ---@clavius begin
            ---@class P
            ---@field x integer

            ---@param a P
            ---@param b P
            ---@param c P
            ---@return P
            ---@frozen a
            ---@frozen
            --! E-misplaced-directive
            ---@frozen z
            --! E-misplaced-directive
            ---@frozen a
            --! E-misplaced-directive
            ---@mut b
            ---@frozen b
            --! E-misplaced-directive
            ---@move c
            ---@frozen c
            --! E-misplaced-directive
            ---@frozen result
            local function f(a, b, c) return a end

            ---@param a P
            ---@return P out
            ---@frozen out
            local function g(a) return a end

            ---@param a P
            ---@return P
            ---@frozen out
            --! E-misplaced-directive
            local function h(a) return a end
            ---@clavius end
            ]=]
        )
        local found = {}
        for id, n in ipairs(c.src.nodes) do
            if c.res.frozen[id] then
                found[#found + 1] = ('%s %s'):format(n.tag, n.name or 'result')
            end
        end
        assert.are.same({ 'ClvReturn result', 'Binder a', 'ClvReturn out' }, found)
        local keys = {}
        for _, d in ipairs(c.diags) do
            keys[#keys + 1] = d.args[1]
        end
        local want = { 'frozen-unnamed', 'no-such-frozen', 'repeated-frozen', 'mut-frozen', 'move-frozen', 'no-such-frozen' }
        assert.are.same(want, keys)
    end)

    it('reads each name of a mode list as a tag of its own', function()
        local c = markers.expect_diags(
            'resolve',
            [=[
            ---@clavius begin
            ---@class P
            ---@field x integer

            ---@param a P
            ---@param b P
            ---@param c P
            ---@param d P
            ---@param e P
            ---@mut a, b
            ---@mut e
            ---@mut b
            --! E-misplaced-directive
            ---@move c, c
            --! E-misplaced-directive
            ---@frozen d, z, e
            --! E-misplaced-directive E-misplaced-directive
            local function f(a, b, c, d, e) end
            ---@clavius end
            ]=]
        )
        local found = {}
        for id, n in ipairs(c.src.nodes) do
            local modes = {}
            for _, m in ipairs { 'mut', 'move', 'frozen' } do
                if c.res[m][id] then
                    modes[#modes + 1] = m
                end
            end
            if #modes > 0 then
                found[#found + 1] = ('%s %s'):format(n.name, table.concat(modes, ' '))
            end
        end
        assert.are.same({ 'a mut', 'b mut', 'c move', 'd frozen' }, found)
        local keys = {}
        for _, d in ipairs(c.diags) do
            keys[#keys + 1] = d.args[1]
        end
        assert.are.same({ 'repeated-mut', 'repeated-move', 'no-such-frozen', 'mut-frozen' }, keys)
    end)

    it('checks `---@frozen` above a `local`, which freezes every name it declares and names none', function()
        local c = markers.expect_diags(
            'resolve',
            [=[
            ---@clavius begin
            ---@frozen
            local a, b = 1, 2
            ---@frozen c
            --! E-misplaced-directive
            local c = 1
            ---@frozen
            ---@frozen
            --! E-misplaced-directive
            local d = 1
            local e = 1
            ---@clavius end
            ]=]
        )
        local found = {}
        for id, n in ipairs(c.src.nodes) do
            if c.res.frozen[id] then
                found[#found + 1] = n.name
            end
        end
        assert.are.same({ 'a', 'b', 'd' }, found)
    end)

    it('checks `---@mut`, and lets `old` take a `---@mut` parameter in a `---@post` or an invariant', function()
        markers.expect_diags(
            'resolve',
            [=[
            ---@clavius begin
            ---@class P
            ---@field x integer

            ---@param p P
            ---@param q P
            ---@param n integer
            ---@mut p
            ---@mut p
            --! E-misplaced-directive
            ---@mut r
            --! E-misplaced-directive
            ---@pre old(p).x > 0 --! E-mode
            ---@post p.x == old(p).x
            ---@post forall(function(i) return implies(i > 0, p.x + i > old(p).x) end)
            ---@post old(q).x == 0 --! E-prelude-form
            ---@post old(n) == 0 --! E-prelude-form
            ---@post old(p.x) == 0 --! E-prelude-form
            ---@post old(p, p).x == 0 --! E-prelude-form
            local function f(p, q, n)
                local y = old(p).x --! E-mode
                ---@assert old(p).x == 0
                --! E-mode
                ---@invariant p.x >= old(p).x
                while p.x < 10 do
                    p.x = p.x + 1
                end
            end
            local t = 1
            ---@invariant old(t) == 1 --! E-prelude-form
            while false do
            end
            ---@clavius end
            ]=]
        )
    end)

    it('rejects calls that functions in this version may not make', function()
        markers.expect_diags(
            'resolve',
            [=[
            local function unmarked(x) return x end
            ---@unsafe
            ---@param x integer
            local function trusted(x) return x end
            ---@unsafe
            local function swapped() end
            swapped = nil
            ---@clavius
            ---@param n integer
            local function f(n)
                local a = f(n)
                local b = unmarked(n) --! E-unsupported-feature
                local c = trusted(n, n) --! E-unsupported-feature
                local d = trusted(n)
                swapped() --! E-unsupported-feature
                local g = trusted --! E-unsupported-feature
                local function h() end --! E-unsupported-feature
                return a, b --! E-unsupported-feature
            end
            ---@clavius
            ---@param m integer
            ---@pre trusted(m) > 0
            --! E-unsupported-feature
            local function k(m) end
            ]=]
        )
    end)

    it('checks the directives of a function', function()
        markers.expect_diags(
            'resolve',
            [=[
            ---@clavius
            ---@param y integer
            --! E-misplaced-directive
            ---@param x integer
            ---@param x integer
            --! E-misplaced-directive
            ---@return integer x
            --! E-misplaced-directive
            ---@entry
            --! E-unsupported-directive
            local function f(x) return x end
            ---@clavius
            ---@unsafe
            --! E-misplaced-directive
            local function g() end
            -- the flags of trusted code sit on an `---@unsafe` function, never on a verified one
            ---@unsafe
            ---@no_callback
            ---@may_raise
            local function u() end
            ---@clavius
            ---@no_callback
            --! E-misplaced-directive
            ---@may_raise
            --! E-misplaced-directive
            local function v() end
            ---@clavius
            ---@return integer
            ---@return integer
            --! E-unsupported-feature
            local function h() return 1 end
            ---@clavius
            ---@param result integer
            ---@return integer
            --! E-misplaced-directive
            local function k(result) return result end
            ---@clavius
            ---@param n integer
            ---@decrease n, 1
            ---@decrease n
            --! E-misplaced-directive
            local function m(n) end
            ---@unsafe
            ---@param n integer
            ---@decrease n
            --! E-misplaced-directive
            local function u(n) end
            ]=]
        )
    end)

    it('takes one `---@reveal_with_fuel` per spec function', function()
        markers.expect_diags(
            'resolve',
            [=[
            ---@clavius begin
            --[[@spec
            ---@return Int
            local function one()
                return 1
            end

            ---@return Int
            local function two()
                return 2
            end
            ]]
            ---@reveal_with_fuel one, 2
            ---@reveal_with_fuel two, 2
            ---@reveal_with_fuel one, 3
            --! E-misplaced-directive
            local function f() end
            ---@clavius end
            ]=]
        )
    end)

    it('lets a region give fuel only to spec functions above it', function()
        markers.expect_diags(
            'resolve',
            [=[
            --[[@spec
            ---@return Int
            local function one()
                return 1
            end
            ]]
            local x = 1

            ---@reveal_with_fuel one, 2
            ---@reveal_with_fuel one, 3
            --! E-misplaced-directive
            ---@reveal_with_fuel x, 2
            --! E-misplaced-directive
            ---@reveal_with_fuel two, 2
            --! E-misplaced-directive
            ---@clavius begin
            --[[@spec
            ---@return Int
            local function two()
                return 2
            end
            ]]
            ---@clavius end
            ]=]
        )
    end)

    it('resolves a measure over the parameters only', function()
        markers.expect_diags(
            'resolve',
            [=[
            ---@clavius
            ---@param n integer
            ---@decrease n, result, k
            --! E-banned-global E-banned-global
            ---@return integer
            local function f(n)
                local k = n
                return k
            end
            ]=]
        )
    end)

    it('lets functions declared by a `local` without values call each other', function()
        local text = [=[
            local is_odd
            ---@clavius begin
            ---@param n integer
            local function is_even(n) return is_odd(n) end
            ---@param n integer
            function is_odd(n) return is_even(n) end
            local x = is_odd(1)
            ---@clavius end
        ]=]
        assert.are.same({
            'is_odd is_odd$1',
            'n n$3',
            'is_odd is_odd$1',
            'is_even is_even$2',
            'n n$4',
            'is_odd is_odd$1',
        }, refs(text))
    end)

    it('rejects forward-declared functions that may be called before they are defined', function()
        markers.expect_diags(
            'resolve',
            [=[
            local early
            ---@clavius
            ---@param n integer
            local function f(n)
                early(n) --! E-unsupported-feature
            end
            print(f)
            ---@clavius
            ---@param n integer
            function early(n) end

            local never
            local twice
            local late
            ---@clavius
            ---@param n integer
            local function g(n)
                never(n) --! E-unsupported-feature
                twice(n) --! E-unsupported-feature
                late(n)
            end
            ---@clavius
            ---@param n integer
            function twice(n) end
            ---@clavius
            ---@param n integer
            function late(n) end
            twice = nil
            ]=]
        )
    end)

    it("resolves a loop's annotations outside its body, and a numeric `for`'s with its variable", function()
        local text = [=[
            ---@clavius begin
            local n = 1
            ---@invariant n > 0
            ---@decrease n
            while n > 0 do local m = n end
            ---@invariant n > 0
            repeat local n = 2 until n > 1
            ---@invariant i > n
            for i = n, 2 do end
            ---@clavius end
        ]=]
        assert.are.same({
            'n n$1',
            'n n$1',
            'n n$1',
            'n n$1',
            'n n$1',
            'n n$3',
            'i i$4',
            'n n$1',
            'n n$1',
        }, refs(text))
    end)

    it("keeps a loop's body locals from its condition and annotations, but not from `until`", function()
        markers.expect_diags(
            'resolve',
            [=[
            ---@clavius begin
            local n = 1
            ---@invariant m > 0
            --! E-banned-global
            ---@decrease m
            --! E-banned-global
            while m do --! E-banned-global
                local m = n
            end
            ---@invariant k > 0
            --! E-banned-global
            ---@decrease k
            --! E-banned-global
            repeat
                local k = n
            until k > 0
            ---@invariant j > 0
            --! E-banned-global
            ---@decrease i
            for i = 1, i do --! E-banned-global
                local j = i
            end
            ---@clavius end
            ]=]
        )
    end)

    it('rejects loop forms that do not verify', function()
        markers.expect_diags(
            'resolve',
            [=[
            ---@clavius begin
            local n = 3
            for i = 1, 2, n do end
            for i = 1, 2 do
                i = 2 --! E-unsupported-feature
            end
            ---@decrease n, n
            while n > 0 do n = n - 1 end
            ---@decrease n
            ---@decrease n
            --! E-misplaced-directive
            while n > 0 do n = n - 1 end
            ---@invariant f(n)
            --! E-unsupported-feature
            ---@decrease f(n)
            --! E-unsupported-feature
            while n > 0 do n = n - 1 end
            ---@clavius end
            ]=]
        )
    end)

    it('checks nothing outside regions', function()
        markers.expect_diags(
            'resolve',
            [=[
            local t = { 1 }
            print(#t, t[1] / 2, pcall(print), undefined)
            goto done
            ::done::
            ---@clavius begin
            local x = 1
            ---@clavius end
            print(x)
            ]=]
        )
    end)
    it('keeps exec code from ghost names, and ghost code from exec locals', function()
        markers.expect_diags(
            'resolve',
            [=[
            ---@clavius begin
            local x = 1
            ---@ghost local g = x
            local y = g --! E-mode
            ---@ghost x = 2 --! E-mode
            ---@ghost g = g + x
            --[[@ghost
                local k = g
                g = k
            ]]
            local v = k --! E-mode
            --[[@proof local p = g ]]
            local z = p --! E-banned-global
            ---@ghost local assert = 1
            ---@ghost local math = 1
            assert(true) --! E-mode
            local w = math.floor(2) --! E-mode
            ---@clavius end
            ]=]
        )
    end)

    it("uses a function's name only to call it", function()
        markers.expect_diags(
            'resolve',
            [=[
            ---@clavius begin
            --[[@spec
            ---@return Int
            local function f()
                return 1
            end
            ]]
            local function e() end
            local a = e --! E-unsupported-feature
            ---@ghost local b = f --! E-unsupported-feature
            -- exec code can't name a spec function at all
            local c = f --! E-mode
            ---@clavius end
            ]=]
        )
    end)

    it('lets unmarked code see past ghost declarations', function()
        local text = [=[
            --[[@spec
            ---@return Int
            local function s() return 1 end
            ]]
            local t = s
        ]=]
        assert.are.same({ 's global' }, refs(text))
    end)

    it('lets each kind of code call only some kinds of functions', function()
        markers.expect_diags(
            'resolve',
            [=[
            ---@clavius begin
            --[[@spec
            ---@param n Nat
            ---@return Nat
            local function s(n) return n end
            ]]
            --[[@lemma
            ---@param n Nat
            local function l(n) end
            ]]
            ---@param n integer
            ---@post result == s(n)
            ---@return integer
            local function f(n)
                local a = s(n) --! E-mode
                l(n) --! E-mode
                ---@proof l(s(n))
                return n
            end
            ---@param n integer
            ---@pre l(n)
            --! E-mode
            local function g(n) end
            --[[@proof f(1) ]] --! E-mode
            ---@clavius end
            ]=]
        )
    end)

    it('checks what blocks and spec functions hold', function()
        markers.expect_diags(
            'resolve',
            [=[
            --[[@spec
            local k = 1 --! E-mode
            ---@param n Nat
            ---@return Nat
            local function a(n)
                local m = n
                return m
            end
            ---@param n Nat
            ---@return Nat
            local function b(n) --! E-mode
                if n > 0 then return n end
            end
            ---@param n Nat
            ---@return Nat
            local function both(n)
                if n > 0 then
                    return n
                else
                    do
                        return 0
                    end
                end
            end
            ---@param n Nat
            ---@return Nat
            local function one(n) --! E-mode
                if n > 0 then
                    return n
                elseif n == 0 then
                    return 0
                else
                end
            end
            ---@param n Nat
            ---@pre n > 0
            --! E-misplaced-directive
            ---@return Nat
            local function c(n)
                assert(n > 0) --! E-mode
                return n
            end
            ]]
            --[[@lemma
            ---@unsafe
            --! E-misplaced-directive
            local function u() end
            ]]
            ]=]
        )
    end)

    it('checks what proof code holds, and where its control flow goes', function()
        markers.expect_diags(
            'resolve',
            [=[
            ---@clavius begin
            --[[@lemma
            local function l() end
            ]]
            local x = 0
            ---@proof assert(x == 0) --! E-mode
            ---@ghost l() --! E-mode
            --[[@ghost
                local h = x
                l() --! E-mode
                h = h + 1
            ]]
            while x < 3 do
                --[[@proof break ]] --! E-mode
                --[[@proof while true do break end ]]
                x = x + 1
            end
            --[[@proof
                local function h() end --! E-mode
            ]]
            local function f()
                --[[@proof if true then return end ]] --! E-mode
            end
            ---@reveal_with_fuel l, 2
            --! E-misplaced-directive
            local function g() end
            ---@clavius end
            ]=]
        )
    end)

    it('lets only proof code call `assume`, with one condition', function()
        markers.expect_diags(
            'resolve',
            [=[
            ---@clavius begin
            --[[@lemma
            local function l()
                assume(false)
            end
            ]]
            local x = 0
            --[[@proof
                assume(x > 0)
                assume(x > 0, 'why') --! E-unsupported-feature
                local b = assume(x > 0) --! E-unsupported-feature
            ]]
            assume(x > 0) --! E-mode
            ---@clavius end
            ]=]
        )
    end)

    it('proves a function, lemma or region only in nonlinear arithmetic', function()
        markers.expect_diags(
            'resolve',
            [=[
            ---@proof_by nonlinear_arith
            ---@clavius begin
            ---@proof_by nonlinear_arith
            local function f() end
            ---@proof_by bit_vector
            --! E-unsupported-directive
            local function g() end
            ---@clavius end
            ---@proof_by bit_vector
            --! E-unsupported-directive
            ---@clavius begin
            local x = 1
            ---@clavius end
            ]=]
        )
    end)

    it('calls the prelude functions from spec and proof code only, with their forms', function()
        markers.expect_diags(
            'resolve',
            [=[
            ---@clavius begin
            --[[@spec
            ---@param i Int
            ---@return Int
            local function f(i) return i end

            ---@return boolean
            local function c() return true end
            ]]
            ---@param n integer
            ---@pre forall(function(i) return implies(i < n, f(i) < n) end)
            local function g(n)
                local p = exists(function(i) return f(i) == n end) --! E-mode
                local t = trigger(f(n)) --! E-mode
                ---@assert exists(function(i) return f(i) == n end)
                ---@assert forall(function(i, j) local d = f(i) return d <= f(j) or d > f(j) end)
                --[[@proof
                    exists(function(i) return f(i) == i end) --! E-prelude-form
                    assert(forall(f))
                    assert(forall(g)) --! E-prelude-form
                    assert(forall(c)) --! E-prelude-form
                    assert(forall(function(i) return true end, 1)) --! E-prelude-form
                    assert(implies(true)) --! E-prelude-form
                    assert(forall(function(i) return trigger(f(i), 1) > 0 end)) --! E-prelude-form
                    assert(forall(function(...) return true end)) --! E-prelude-form
                    assert(forall(function() return true end)) --! E-prelude-form
                    assert(forall(function(i) if f(i) > 0 then return true end end)) --! E-mode
                    assert(forall(function(i) assert(f(i) > 0) return true end)) --! E-mode
                    local q = forall --! E-prelude-form
                ]]
                implies = 1 --! E-prelude-form
            end
            ---@clavius end
            local q = forall
            ]=]
        )
    end)

    it("takes prelude calls in a `---@meta` file's contracts, as spec code", function()
        local c = markers.expect_diags(
            'interfaces',
            '',
            [=[
            ---@meta
            ---@extern
            ---@param n integer
            ---@pre implies(n > 0, n > -1)
            ---@post exists(function(i) return i == n end)
            function host.f(n) end
            ]=]
        )
        local names = {}
        for _, name in pairs(assert(c.iface).res.prelude) do
            names[#names + 1] = name
        end
        table.sort(names)
        assert.are.same({ 'exists', 'implies' }, names)
    end)

    it('lets a local hide a prelude function', function()
        local c = markers.expect_diags(
            'resolve',
            [=[
            ---@clavius begin
            --[[@spec
            ---@param p boolean
            ---@param q boolean
            ---@return boolean
            local function implies(p, q) return not p or q end
            ]]
            ---@assert implies(true, false)
            ---@clavius end
            ]=]
        )
        local res = assert(c.res)
        local found = {}
        for id, n in ipairs(c.src.nodes) do
            if n.tag == 'Call' then
                found[#found + 1] = ('%s %s'):format(res.names[res.decl[n.func]], tostring(res.prelude[id]))
            end
        end
        assert.are.same({ 'implies$1 nil' }, found)
    end)

    it('resolves a library call to the declaration that takes as many arguments, and a method call to none', function()
        local text = [=[
            ---@clavius begin
            ---@param s string
            ---@post s:len() == 1 --! E-unsupported-feature
            local function f(s)
                local a = host.f(1)
                local b = host.f(1, 2)
                local c = host.f() --! E-unsupported-feature
                host.v() --! E-unsupported-feature
                local d = s:sub(1)
                local e = s:sub(print) --! E-unsupported-call
            end
            ---@clavius end
        ]=]
        local meta = [=[
            ---@meta host

            ---@extern
            ---@param n integer
            ---@return integer
            function host.f(n) end

            ---@extern
            ---@param n integer
            ---@param m integer
            ---@return integer
            function host.f(n, m) end

            ---@extern
            function host.v(...) end
        ]=]
        local c = markers.expect_diags('resolve', text, meta)
        local found = {}
        for id, fn in pairs(assert(c.res).library) do
            local span = c.src.spans[id]
            local params = #(c.src.nodes[fn] --[[@as SrcFunction]]).params
            found[#found + 1] = ('%s %d'):format(c.files[1].text:sub(span.start, span.finish), params)
        end
        table.sort(found)
        assert.are.same({ 'host.f(1) 1', 'host.f(1, 2) 2' }, found)
    end)

    it('resolves `string.char`, `string.format` and `tostring` as built-ins that exec code calls for a value', function()
        local text = [=[
            ---@clavius begin
            ---@param s string
            ---@post tostring(1) == s --! E-unsupported-feature
            local function f(s)
                local a = string.char(65, 66)
                local b = string.char()
                local c = string.format('%d', 1)
                local d = tostring(1)
                local e = tostring() --! E-unsupported-feature
                local x = tostring(1, 2) --! E-unsupported-feature
                local g = string.format() --! E-unsupported-feature
                tostring(1) --! E-unsupported-call
                ---@ghost local k = string.char(65)
                --! E-mode
            end
            ---@clavius end
        ]=]
        local c = markers.expect_diags('resolve', text, nil, true)
        local found = {}
        for id, name in pairs(assert(c.res).string_calls) do
            local span = c.src.spans[id]
            found[#found + 1] = ('%s %s'):format(c.files[1].text:sub(span.start, span.finish), name)
        end
        table.sort(found)
        assert.are.same({
            'string.char() string.char',
            'string.char(65, 66) string.char',
            "string.format('%d', 1) string.format",
            'tostring(1) tostring',
        }, found)
    end)

    it('resolves the `Str` functions as prelude functions, which spec code calls with their arguments', function()
        markers.expect_diags(
            'resolve',
            [=[
            ---@clavius begin
            ---@param s string
            ---@post Str.len(s) == #Str.sub(s, 1, Str.byte(s, 1)) and Str.bytes(s) == {}
            ---@post Str.len(s, 1) == 1 --! E-prelude-form
            ---@post Str.byte(s) == 1 --! E-prelude-form
            ---@post Str.sub(s, 1) == s --! E-prelude-form
            ---@post Str.bytes(s, 1) == {} --! E-prelude-form
            ---@post Str.join({}) == s --! E-prelude-form
            local function f(s)
                local n = Str.len(s) --! E-mode
                local t = s .. s
            end
            ---@clavius end
            ]=]
        )
    end)

    it('resolves the `Seq` functions as prelude functions, which spec code calls with their arguments', function()
        local c = markers.expect_diags(
            'resolve',
            [=[
            ---@clavius begin

            ---@param t integer[]
            ---@post Seq.perm(t, Seq.push(t, 1)) == (Seq.count(Seq.update(t, 1, 2), 3) == 0)
            ---@post Seq.concat(t, Seq.sub(t, 1, 1)) == {}
            ---@post Seq.push(t) == t --! E-prelude-form
            ---@post Seq.last(t, 1) == 1 --! E-prelude-form
            ---@post { 1, 2 } == Seq.drop_last(t) and Seq.last(t) == 2
            ---@post t == { x = 1 } --! E-unsupported-feature
            local function f(t)
                local u = Seq.push(t, 1) --! E-mode
                ---@ghost local g = Seq.push
                --! E-prelude-form
                --[[@proof
                    Seq.push(t, 1) --! E-prelude-form
                ]]
            end

            ---@param Seq integer[]
            ---@post Seq.push == 1
            local function g(Seq) end

            ---@clavius end
            ]=]
        )
        local res = assert(c.res)
        local found = {}
        for id = 1, #c.src.nodes do
            local name = res.prelude[id]
            if name ~= nil then
                found[#found + 1] = name
            end
        end
        assert.are.same({ 'Seq.push', 'Seq.perm', 'Seq.update', 'Seq.count', 'Seq.sub', 'Seq.concat', 'Seq.drop_last', 'Seq.last' }, found)
    end)

    it('resolves the built-in `table` functions in exec code, with their arguments', function()
        local c = markers.expect_diags(
            'resolve',
            [=[
            ---@clavius begin
            ---@param t integer[]
            ---@mut t
            ---@post table.maxn(t) == 0 --! E-unsupported-feature
            local function f(t)
                table.insert(t, 1)
                table.insert(t, 1, 2)
                local x = table.remove(t)
                local n = table.maxn(t)
                table.insert(t) --! E-unsupported-feature
                table.remove(t, 1, 2) --! E-unsupported-feature
                ---@ghost local g = table.maxn(t)
                --! E-mode
            end
            ---@clavius end
            ]=],
            nil,
            true
        )
        local res = assert(c.res)
        local found = {}
        for id = 1, #c.src.nodes do
            if res.table_calls[id] ~= nil then
                found[#found + 1] = res.table_calls[id]
            end
        end
        assert.are.same({ 'table.insert', 'table.insert', 'table.remove', 'table.maxn' }, found)
    end)

    it('has the built-in `table` functions only in a run with the shipped specs', function()
        local c = markers.expect_diags(
            'resolve',
            [=[
            ---@clavius begin
            ---@param t integer[]
            ---@mut t
            local function f(t)
                table.insert(t, 1) --! E-unsupported-call
            end
            ---@clavius end
            ]=]
        )
        assert.are.same({}, assert(c.res).table_calls)
    end)

    it('has the built-in functions on strings only in a run with the shipped specs', function()
        local c = markers.expect_diags(
            'resolve',
            [=[
            ---@clavius begin
            local a = string.char(65) --! E-unsupported-call
            local b = tostring(1) --! E-unsupported-call
            print(1) --! E-unsupported-call
            ---@clavius end
            ]=]
        )
        assert.are.same({}, assert(c.res).string_calls)
        assert.are.same({}, assert(c.res).prints)
    end)

    it('resolves `print` as a built-in that exec code calls', function()
        local text = [=[
            ---@clavius begin
            ---@param s string
            ---@post print(s) --! E-unsupported-feature
            local function f(s)
                print(1, s, true)
                print()
                --[[@proof print(s) ]]
                --! E-mode
            end
            ---@clavius end
        ]=]
        local c = markers.expect_diags('resolve', text, nil, true)
        local found = {}
        for id in pairs(assert(c.res).prints) do
            local span = c.src.spans[id]
            found[#found + 1] = c.files[1].text:sub(span.start, span.finish)
        end
        table.sort(found)
        assert.are.same({ 'print()', 'print(1, s, true)' }, found)
    end)

    it('takes a generic `for` loop only as `for i, v in ipairs(t)`, whose names the body may not assign', function()
        local c = markers.expect_diags(
            'resolve',
            [=[
            ---@clavius begin

            ---@param t integer[]
            local function f(t)
                for i, x in ipairs(t) do
                    x = i --! E-unsupported-feature
                    i = 1 --! E-unsupported-feature
                end
                for i in ipairs(t) do
                end
                for i, x in pairs(t) do --! E-unsupported-feature
                end
                for i, x, y in ipairs(t) do --! E-unsupported-feature
                end
                for i, x in ipairs(t, t) do --! E-unsupported-feature
                end
                for i, x in ipairs(t), 1 do --! E-unsupported-feature
                end
                for i, x in ipairs:m(t) do --! E-unsupported-feature
                end
            end

            ---@param ipairs integer
            local function g(ipairs)
                for i, x in ipairs(1) do --! E-unsupported-feature
                end
            end

            ---@clavius end
            ]=]
        )
        local res = assert(c.res)
        local found = 0
        for _ in pairs(res.ipairs) do
            found = found + 1
        end
        assert.are.equal(2, found)
    end)

    it('lets `choose` give only the value of a `local` of one name, or of an assignment to one, in proof code', function()
        markers.expect_diags(
            'resolve',
            [=[
            ---@clavius begin
            --[[@spec
            ---@param i Int
            ---@return Int
            local function f(i) return i end

            ---@param n Int
            ---@return Int
            local function g(n)
                local w = choose(function(i) return f(i) == n end) --! E-mode
                return w
            end

            ---@param i Int
            ---@param j Int
            ---@return boolean
            local function h(i, j) return i == j end
            ]]
            local x = choose(function(i) return f(i) == 0 end) --! E-mode
            ---@assert choose(function(i) return f(i) == 0 end) == 0 --! E-mode
            ---@ghost local y = choose(function(i) return f(i) == 0 end)
            --[[@proof
                local w = choose(function(i) return f(i) == 0 end)
                w = choose(function(i) return f(i) == 1 end)
                local a, b = choose(function(i) return f(i) == 0 end), 1 --! E-mode
                a, b = choose(function(i) return f(i) == 0 end), 1 --! E-mode
                local c = 1 + choose(function(i) return f(i) == 0 end) --! E-mode
                local d = choose(function(i, j) return f(i) == j end) --! E-prelude-form
                -- a spec function by name of one parameter, like a literal
                local e = choose(f)
                local k = choose(h) --! E-prelude-form
            ]]
            ---@clavius end
            ]=]
        )
    end)

    it('proves a `forall` with `generalize`, a call statement in proof code whose body ends in its claim', function()
        markers.expect_diags(
            'resolve',
            [=[
            ---@clavius begin
            --[[@spec
            ---@param i Int
            ---@return Int
            local function f(i) return i end
            ]]
            --[[@lemma
            ---@param i Int
            ---@post f(i) == i
            local function l(i) end

            ---@post 1 < 2
            local function none() end

            ---@param i Int
            ---@pre f(i) > 0
            local function pre_only(i) end

            ---@param i Int
            ---@return Int
            local function r(i) return i end
            ]]
            --[[@proof
                local seen = 0
                generalize(function(i)
                    l(i)
                    local d = f(i)
                    local e = d + 1
                    assert(e > d)
                end)
                generalize(function(i) l(i) end) --! E-mode
                generalize(function(i)
                    seen = seen + 1 --! E-mode
                    assert(true)
                end)
                -- the claim is about the value `i` starts with, for every one
                generalize(function(i)
                    i = 1 --! E-mode
                    assert(f(i) > 0)
                end)
                generalize(function(i)
                    generalize(function(j)
                        i = j --! E-mode
                        assert(true)
                    end)
                    assert(true)
                end)
                generalize(function(i)
                    if i > 0 then return end --! E-mode
                    assert(true)
                end)
                -- the claim is an `assert`, never a `return`
                generalize(function(i) return f(i) == i end) --! E-mode
                generalize(function(i)
                    assert(f(i) == i)
                    return --! E-mode
                end)
                generalize(function(i)
                    local d = f(i)
                    d = d + 1
                    local w = choose(function(j) return f(j) == i end)
                    assert(d > i and w == i) --! E-mode E-mode
                end)
                -- the claim never names `w`, so it doesn't need a value for it
                generalize(function(i)
                    local w = choose(function(j) return f(j) == i end)
                    assert(f(w) == i)
                    assert(f(i) == i)
                end)
                generalize(function(i)
                    local v = r(i)
                    assert(v == i) --! E-mode
                end)
                -- replacing `e` brings in `c`, which is reported where `e`'s value names it
                generalize(function(i)
                    local c = choose(function(j) return f(j) == i end)
                    local e = f(c) + 1 --! E-mode
                    assert(e > 0)
                end)
                -- an outer body's local is a variable of the inner claim, so it may be assigned
                generalize(function(i)
                    local d = f(i)
                    d = d + 1
                    generalize(function(j)
                        assert(f(j) <= d or f(j) > d)
                    end)
                    assert(true)
                end)
                generalize(f) --! E-prelude-form
                generalize(function() assert(true) end) --! E-prelude-form
                -- a lemma by name generalizes its `---@post`s, so it needs one, a parameter and no value
                generalize(l)
                generalize(none) --! E-prelude-form
                generalize(r) --! E-prelude-form
                generalize(pre_only) --! E-prelude-form
                -- `forall` is only a term, and `generalize` only a statement
                forall(function(i) assert(true) end) --! E-prelude-form
                local g = generalize(function(i) assert(true) end) --! E-mode
                assert(generalize(l)) --! E-mode
                exists(function(i) l(i) assert(true) end) --! E-prelude-form
            ]]
            generalize(function(i) assert(f(i) == i) end) --! E-mode
            ---@proof generalize(function(i) assert(f(i) == i) end) generalize(l)
            ---@clavius end
            ]=]
        )
    end)

    it('lets marked code call what the run declares, with as many arguments as parameters', function()
        markers.expect_diags(
            'resolve',
            [=[
            ---@clavius begin
            local a = math.min(1, 2)
            local b = math.min(1) --! E-unsupported-feature
            local c = math.floor(a) --! E-unsupported-call
            local d = math.sqrt(4) --! E-unsupported-call
            local f = math.max --! E-unsupported-feature
            local e = host.f(1) --! E-banned-global
            ---@clavius end
            ]=],
            nil,
            true
        )
    end)

    it('rejects a call through a host function alias, and a host function used as a value', function()
        local meta = '---@meta\n---@extern\n---@param n integer\nfunction host.f(n) end\n'
        markers.expect_diags(
            'resolve',
            [=[
            local h = host.f
            ---@clavius begin
            local b = h(1) --! E-unsupported-feature
            ---@clavius end
            ]=],
            meta
        )
        -- a declared host function used as a value, rather than the global it belongs to
        markers.expect_diags(
            'resolve',
            [=[
            ---@clavius begin
            local b = host.f --! E-unsupported-feature
            ---@clavius end
            ]=],
            meta
        )
    end)
end)
