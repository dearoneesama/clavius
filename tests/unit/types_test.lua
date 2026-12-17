local driver = require 'clavius.driver'
local markers = require 'support.markers'
local types = require 'clavius.passes.types'
local typetab = require 'clavius.ir.typetab'

--- Returns the type that `types` gave a node, as annotations write it, or nil when it gave none.
--- @param c CompilerContext
--- @param id NodeId
--- @return string|nil
local function type_text(c, id)
    local ty = assert(c.typeinfo).types[id]
    return ty and typetab.text(c.typetab, ty)
end

describe('types', function()
    it('types number literals by their spelling', function()
        local cases = {
            { '0', 'int53' },
            { '007', 'int53' },
            { '0xff', 'int53' },
            { '0X1F', 'int53' },
            { '9007199254740992', 'int53' },
            { '0x20000000000000', 'int53' },
            { '0x0020000000000000', 'int53' },
            { '9007199254740993', 'float64' },
            { '0x20000000000001', 'float64' },
            { '1.0', 'float64' },
            { '1e3', 'float64' },
            { '.5', 'float64' },
            { '0x1p4', 'float64' },
            { '1LL', 'int64' },
            { '1ULL', 'uint64' },
            { '1llu', 'uint64' },
            { '1i', 'complex' },
        }
        for _, c in ipairs(cases) do
            assert.are.equal(c[2], types.number_type(c[1]), c[1])
        end
    end)

    it('gives each local the type of its initializer', function()
        local c = driver.run_until(
            'types',
            [=[
            ---@clavius begin
            local x, p = 1, 1 < 2
            local y = x
            ---@clavius end
            ]=],
            1
        )
        assert.are.same({}, c.diags)
        local res = assert(c.res)
        local found = {}
        for id, n in ipairs(c.src.nodes) do
            -- the shipped specs follow the file in the run's arena
            if n.tag == 'Binder' then
                found[#found + 1] = ('%s %s'):format(res.names[id], tostring(type_text(c, id)))
            end
        end
        assert.are.same({ 'x$1 int53', 'p$2 boolean', 'y$3 int53' }, found)
    end)

    it('types a read of a constant as its literal would be typed there', function()
        local c = driver.run_until(
            'types',
            [=[
            local N, B = 2, true
            ---@clavius begin
            local x = N
            local p = B
            ---@ghost local g = N
            ---@clavius end
            ]=],
            1
        )
        assert.are.same({}, c.diags)
        local reads = {}
        for id, n in ipairs(c.src.nodes) do
            if n.tag == 'Id' then
                reads[#reads + 1] = ('%s %s'):format(n.name, tostring(type_text(c, id)))
            end
        end
        assert.are.same({ 'N int53', 'B boolean', 'N Int' }, reads)
    end)

    it('types ghost locals and the arithmetic of ghost code and clauses as Int', function()
        local c = driver.run_until(
            'types',
            [=[
            ---@clavius begin
            ---@param n integer
            ---@pre n + 1 > 0
            ---@return integer
            local function f(n)
                return n + 1
            end
            local x = 1
            local y = x + 1
            ---@ghost local g = x
            ---@ghost local h = x + 1
            ---@ghost local q = x > 0
            --[[@proof
                local s = g + h
                for i = 1, 3 do
                end
            ]]
            ---@assert x + 1 > 0
            ---@clavius end
            ]=],
            1
        )
        assert.are.same({}, c.diags)
        local binders = {}
        local sums = {}
        for id, n in ipairs(c.src.nodes) do
            if n.tag == 'Binder' then
                binders[#binders + 1] = ('%s %s'):format(n.name, tostring(type_text(c, id)))
            elseif n.tag == 'BinOp' and n.op == 'add' then
                sums[#sums + 1] = type_text(c, id)
            end
        end
        assert.are.same({
            'f nil',
            'n int53',
            'x int53',
            'y int53',
            'g Int',
            'h Int',
            'q boolean',
            's Int',
            'i Int',
        }, binders)
        -- `n + 1` in the pre, then in the body, `x + 1` for `y`, for `h`, `g + h`, `x + 1` in the assert
        assert.are.same({ 'Int', 'int53', 'int53', 'Int', 'Int', 'Int' }, sums)
    end)

    it('checks ghost code as exec code is checked, and keeps Int and Nat out of exec signatures', function()
        markers.expect_diags(
            'types',
            [=[
            ---@clavius begin
            local x = 1
            ---@ghost local g = x
            ---@ghost g = true --! E-type-mismatch
            ---@assert g --! E-unsupported-feature
            --[[@proof
                if g then --! E-unsupported-feature
                end
            ]]
            ---@clavius end
            ---@clavius
            ---@param n Nat
            --! E-type-mismatch
            ---@return Int
            --! E-type-mismatch
            local function f(n)
                return n
            end
            ]=]
        )
    end)

    it('gives a literal of a type that Clavius does not verify an opaque type, and rejects `nil`', function()
        local c = markers.expect_diags(
            'types',
            [=[
            ---@clavius begin
            local a = 1.5
            local b = 1LL
            local c = 1ULL
            local d = 1i
            local e = 9007199254740993
            local f = nil --! E-unsupported-feature
            local g = 0x20000000000001
            ---@clavius end
            ]=]
        )
        local found = {}
        for id, n in ipairs(c.src.nodes) do
            local ty = n.tag == 'Binder' and assert(c.typeinfo).types[id] or nil
            if ty ~= nil and typetab.is_opaque(c.typetab, ty) then
                found[#found + 1] = ('%s %s'):format(n.name, typetab.text(c.typetab, ty))
            end
        end
        local want = { 'a float64', 'b int64', 'c uint64', 'd complex', 'e float64', 'g float64' }
        assert.are.same(want, found)
    end)

    it('checks operands and values against their types', function()
        markers.expect_diags(
            'types',
            [=[
            ---@clavius begin
            local x, p = 1, true
            local a = x + p --! E-type-mismatch
            local b = p < x --! E-type-mismatch
            local c = -p --! E-type-mismatch
            local d = x == p --! E-type-mismatch
            x = p --! E-type-mismatch
            p = 1 --! E-type-mismatch
            local e = x * 2 - -x
            local f = x <= 3 and not p or x ~= 0
            local g = p == (x > 1)
            x = e
            p = f
            ---@clavius end
            ]=]
        )
    end)

    it('gives the names of a `local` the types of its `---@type`, and checks its values against them', function()
        local c = markers.expect_diags(
            'types',
            [=[
            ---@clavius begin
            ---@type integer, boolean
            local x, p
            ---@type integer
            local y = 1
            ---@type boolean
            local q = 1 --! E-type-mismatch
            ---@type integer
            --! E-misplaced-directive
            local a, b = 1, 2
            ---@type integer, integer
            --! E-misplaced-directive
            local z = 1
            ---@type thread
            local s
            ---@type Int
            --! E-type-mismatch
            local i
            --[[@proof
                ---@type Nat
                local n = 1
            ]]
            ---@clavius end
            ]=]
        )
        local found = {}
        for id, n in ipairs(c.src.nodes) do
            if n.tag == 'Binder' and n.name:match '^[xpyn]$' then
                found[#found + 1] = ('%s %s'):format(n.name, tostring(type_text(c, id)))
            end
        end
        assert.are.same({ 'x int53', 'p boolean', 'y int53', 'n Nat' }, found)
    end)

    it('gives a `local` without a value or a `---@type` the type of its first assignment', function()
        local c = markers.expect_diags(
            'types',
            [=[
            ---@clavius begin
            local c = 1 < 2
            local x
            if c then
                x = 1
            else
                x = true --! E-type-mismatch
            end
            local p, q
            p, q = c, 2
            q = p --! E-type-mismatch
            --[[@proof
                local n
                n = 1
            ]]
            ---@clavius end
            ]=]
        )
        local found = {}
        for id, n in ipairs(c.src.nodes) do
            if n.tag == 'Binder' and n.name:match '^[xpqn]$' then
                found[#found + 1] = ('%s %s'):format(n.name, tostring(type_text(c, id)))
            end
        end
        assert.are.same({ 'x int53', 'p boolean', 'q int53', 'n Int' }, found)
    end)

    it('makes a class a Struct only when one class has its name and its fields are of types that can be used', function()
        markers.expect_diags(
            'types',
            [=[
            ---@clavius begin
            ---@class Ok
            ---@field x integer
            ---@field p Two

            ---@class Two
            ---@field on boolean

            ---@class Twice

            ---@class Twice
            --! E-misplaced-directive

            ---@class Fields
            ---@field d integer
            ---@field d boolean
            --! E-misplaced-directive
            ---@field i Int
            --! E-type-mismatch

            ---@param a Ok
            ---@param b Twice
            ---@param f Fields
            local function use(a, b, f) end
            ---@clavius end
            ]=]
        )
    end)

    it("makes a class opaque when it can't be a Struct, and reports a read of its fields by why", function()
        local c = markers.expect_diags(
            'types',
            [=[
            ---@clavius begin
            ---@class Gen<T>
            ---@field x integer

            ---@class Kid: Two
            ---@field x integer

            ---@class Bad-name
            ---@field x integer

            ---@class Keyed
            ---@field x integer
            ---@field [integer] integer

            ---@class Optional
            ---@field x integer
            ---@field o? integer

            ---@class Dotted
            ---@field x integer
            ---@field a.b integer

            ---@class Self
            ---@field x integer
            ---@field me Self

            ---@class Loop1
            ---@field x integer
            ---@field next Loop2

            ---@class Loop2
            ---@field x integer
            ---@field back Loop1

            ---@class Two
            ---@field x integer
            ---@field self Self

            ---@param c Gen<integer>
            ---@param d Kid
            ---@param e Bad-name
            ---@param f Keyed
            ---@param g Optional
            ---@param h Dotted
            ---@param i Self
            ---@param j Loop1
            ---@param k Loop2
            ---@param l Two
            local function use(c, d, e, f, g, h, i, j, k, l)
                local a = c.x --! E-unsupported-feature
                a = d.x --! E-unsupported-feature
                a = e.x --! E-unsupported-feature
                a = f.x --! E-unsupported-feature
                a = g.x --! E-unsupported-feature
                a = h.x --! E-unsupported-feature
                a = i.x --! E-unsupported-feature
                a = j.x --! E-unsupported-feature
                a = k.x --! E-unsupported-feature
                a = l.x
            end
            ---@clavius end
            ]=]
        )
        local found = {}
        for _, d in ipairs(c.diags) do
            found[#found + 1] = d.args[1]
        end
        local want = {
            'generic-class',
            'class-parent',
            'class-name-chars',
            'key-field',
            'optional-field',
            'field-name-chars',
            'recursive-class',
            'recursive-class',
            'recursive-class',
        }
        assert.are.same(want, found)
    end)

    it('reads the `---@frozen` lines of a class block: once each, a field that holds a table, or none for the class', function()
        local c = markers.expect_diags(
            'types',
            [=[
            ---@clavius begin
            ---@class Q
            ---@field on boolean

            ---@class P
            ---@field n integer
            ---@field q Q
            ---@field r Q
            ---@frozen q, r

            ---@class Whole
            ---@frozen
            ---@field q Q

            ---@class Optional
            ---@field q? Q
            ---@frozen q

            ---@class Bad
            ---@field n integer
            ---@field q Q
            ---@frozen n
            --! E-misplaced-directive
            ---@frozen z
            --! E-misplaced-directive
            ---@frozen q
            ---@frozen q
            --! E-misplaced-directive
            ---@frozen
            ---@frozen
            --! E-misplaced-directive

            ---@param p P
            ---@param w Whole
            ---@param o Optional
            ---@param b Bad
            local function f(p, w, o, b) end
            ---@clavius end
            ]=]
        )
        local found = {}
        for _, desc in ipairs(c.typetab.types) do
            if desc.tag == 'struct' then
                local fields = {}
                for _, field in ipairs(desc.fields) do
                    fields[#fields + 1] = field.frozen and (field.name .. '*') or field.name
                end
                found[#found + 1] = ('%s%s %s'):format(desc.name, desc.frozen and '*' or '', table.concat(fields, ' '))
            end
        end
        assert.are.same({ 'Q on', 'P n q* r*', 'Whole* q' }, found)
    end)

    it('takes `---@frozen` only on a parameter, value or local that holds a table', function()
        markers.expect_diags(
            'types',
            [=[
            ---@clavius begin
            ---@class P
            ---@field n integer

            ---@param p P
            ---@param n integer
            ---@return integer
            ---@frozen p, n, result
            --! E-misplaced-directive E-misplaced-directive
            local function f(p, n)
                ---@frozen
                local q = p
                ---@frozen
                --! E-misplaced-directive
                local a, b = p, 1
                return n
            end
            ---@clavius end
            ]=]
        )
    end)

    it('reads fields of Structs only, by name', function()
        local c = markers.expect_diags(
            'types',
            [=[
            ---@clavius begin
            ---@class P
            ---@field x integer
            ---@field q Q

            ---@class Q
            ---@field on boolean

            ---@param p P
            ---@param n integer
            local function f(p, n)
                local a = p.x
                local b = p.q.on
                local c = n.x --! E-type-mismatch
                local d = p.z --! E-type-mismatch
                local e = p[n] --! E-unsupported-feature
                local g = p + 1 --! E-type-mismatch
                if p then --! E-unsupported-feature
                end
            end
            ---@clavius end
            ]=]
        )
        local found = {}
        for id, n in ipairs(c.src.nodes) do
            if n.tag == 'Binder' and n.name:match '^[ab]$' then
                found[#found + 1] = ('%s %s'):format(n.name, tostring(type_text(c, id)))
            end
        end
        assert.are.same({ 'a int53', 'b boolean' }, found)
    end)

    it('gives a table constructor the class of where its value goes, and checks its fields', function()
        markers.expect_diags(
            'types',
            [=[
            ---@clavius begin
            ---@class P
            ---@field x integer
            ---@field q Q

            ---@class Q
            ---@field on boolean

            ---@param q Q
            ---@return integer
            local function take(q) return 1 end

            ---@param p P
            ---@mut p
            ---@return P
            local function f(p)
                ---@type P
                local a = { x = 1, q = { on = true } }
                local n = take({ on = false })
                p.q = { on = true }
                ---@type Q
                local b
                b = { on = true }
                ---@type Q
                local m = ({ on = true })
                local c = {} --! E-unsupported-feature
                ---@type integer
                local d = {} --! E-type-mismatch
                ---@type Q
                local e = { true } --! E-type-mismatch
                ---@type Q
                local g = { [n] = true } --! E-unsupported-feature
                ---@type Q
                local h = { off = true } --! E-type-mismatch
                ---@type Q
                local i = { on = true, on = false } --! E-unsupported-feature
                ---@type Q
                local j = { on = 1 } --! E-type-mismatch
                ---@type P
                local k = { x = 1 } --! E-type-mismatch
                ---@type P
                local l = {} --! E-type-mismatch E-type-mismatch
                return { x = 2, q = { on = false } }
            end
            ---@clavius end
            ]=]
        )
    end)

    it('gives a constructor in ghost code its class the same ways, and takes an Int for an integer field', function()
        markers.expect_diags(
            'types',
            [=[
            ---@class Q
            ---@field n integer

            --[[@spec
            ---@param k Int
            ---@return Q
            local function mk(k)
                return { n = k + 1 }
            end
            ]]

            --[[@lemma
            ---@param q Q
            local function use(q) end
            ]]

            ---@clavius begin
            local x = 1
            --[[@proof
                use({ n = x * 2 })
                ---@type Q
                local q = { n = x }
                local r = { n = 1 } --! E-unsupported-feature
                use({ n = true }) --! E-type-mismatch
            ]]
            ---@clavius end
            ]=]
        )
    end)

    it('takes `---@mut` on a parameter that may hold a table only, and gives `old(p)` the type of `p`', function()
        local c = markers.expect_diags(
            'types',
            [=[
            ---@clavius begin
            ---@class P
            ---@field x integer

            ---@param p P
            ---@param n integer
            ---@param s thread
            ---@mut p, n, s
            --! E-misplaced-directive
            ---@post old(p).x <= p.x
            local function f(p, n, s)
                p.x = n
            end
            ---@clavius end
            ]=]
        )
        local found = {}
        for id, n in ipairs(c.src.nodes) do
            if n.tag == 'Call' then
                found[#found + 1] = type_text(c, id)
            end
        end
        assert.are.same({ 'P' }, found)
    end)

    it('accepts only booleans as conditions', function()
        markers.expect_diags(
            'types',
            [=[
            ---@clavius begin
            local x, p = 1, true
            if x then end --! E-unsupported-feature
            assert(x) --! E-unsupported-feature
            local a = p and x --! E-unsupported-feature
            local b = x or p --! E-unsupported-feature
            local c = not x --! E-unsupported-feature
            if p then elseif x < 2 then end
            assert(p)
            local d = p and x < 2
            local e = x == 1 or not p
            local f = not (p and d)
            ---@clavius end
            ]=]
        )
    end)

    it('does not type the messages of assert and error', function()
        markers.expect_diags(
            'types',
            [=[
            ---@clavius begin
            assert(true, 'message')
            error('message', 1.5)
            ---@clavius end
            ]=]
        )
    end)

    it('reports an error once, not again in what uses it', function()
        markers.expect_diags(
            'types',
            [=[
            ---@clavius begin
            local a = nil --! E-unsupported-feature
            local b = a + 1
            local c = b < 2 and true
            ---@clavius end
            ]=]
        )
    end)
    it('types parameters and values from `---@param` and `---@return`', function()
        local c = driver.run_until(
            'types',
            [=[
            ---@clavius
            ---@param n integer
            ---@param on boolean
            ---@return int53 sum
            local function f(n, on)
                return n
            end
            ]=],
            1
        )
        assert.are.same({}, c.diags)
        local found = {}
        for id, ty in pairs(assert(c.typeinfo).types) do
            local n = c.src.nodes[id]
            if n.tag == 'Binder' or n.tag == 'ClvReturn' then
                found[#found + 1] = ('%s %s'):format(n.name, typetab.text(c.typetab, ty))
            end
        end
        table.sort(found)
        assert.are.same({ 'n int53', 'on boolean', 'sum int53' }, found)
    end)

    it('makes a type that Clavius does not verify opaque, written as the annotation writes it, with `number` as `float64`', function()
        local c = markers.expect_diags(
            'types',
            [=[
            ---@clavius begin
            ---@param x number
            local function take(x) end

            ---@param s thread
            ---@param m Missing
            ---@param f fun(a: integer, b?: `T`): boolean
            ---@param t { x: integer, [boolean]: integer[] }
            ---@param u [integer, boolean]
            ---@param ss thread[]
            ---@param n number
            ---@return table<integer, integer>
            local function f(s, m, f, t, u, ss, n, untyped) --! E-unsupported-type
                take(1.5)
                return m --! E-type-mismatch
            end
            ---@clavius end
            ]=]
        )
        local found = {}
        for id, n in ipairs(c.src.nodes) do
            if n.tag == 'Binder' or n.tag == 'ClvReturn' then
                local ty = assert(c.typeinfo).types[id]
                if ty ~= nil then
                    local kind = typetab.is_opaque(c.typetab, ty) and 'opaque' or 'seq'
                    found[#found + 1] = ('%s %s %s'):format(n.name or 'result', kind, typetab.text(c.typetab, ty))
                end
            end
        end
        local want = {
            'x opaque float64',
            'result opaque table<integer, integer>',
            's opaque thread',
            'm opaque Missing',
            'f opaque fun(a: integer, b?: `T`): boolean',
            't opaque { x: integer, [boolean]: integer[] }',
            'u opaque [integer, boolean]',
            'ss seq thread[]',
            'n opaque float64',
        }
        assert.are.same(want, found)
    end)

    it('tells opaque types apart by how they are written', function()
        markers.expect_diags(
            'types',
            [=[
            ---@clavius begin
            ---@param a fun(x: integer)
            ---@param b table<boolean, integer>
            local function take(a, b) end

            ---@param a fun(x: integer)
            ---@param b table<boolean,integer>
            ---@param c fun(y: integer)
            ---@param d Map<boolean, integer>
            local function f(a, b, c, d)
                take(a, b)
                take(c, b) --! E-type-mismatch
                take(a, d) --! E-type-mismatch
            end
            ---@clavius end
            ]=]
        )
    end)

    it('reports a use of an opaque value that needs to know what it holds', function()
        markers.expect_diags(
            'types',
            [=[
            ---@clavius begin
            ---@param s thread
            ---@param t thread
            ---@param ss thread[]
            ---@return thread
            local function f(s, t, ss)
                local a = s.x --! E-unsupported-type
                local b = s[1] --! E-unsupported-type
                local n = #s --! E-unsupported-type
                local e = s == t --! E-unsupported-type
                e = {} == s --! E-unsupported-type
                e = 1 == s --! E-unsupported-type
                for i, v in ipairs(s) do --! E-unsupported-type
                end
                table.insert(s, 1) --! E-unsupported-type
                ---@type thread
                local u = {} --! E-unsupported-type
                local m = #ss
                local first = ss[1]
                table.insert(ss, t)
                --[[@proof
                    local l = Seq.last(s) --! E-unsupported-type
                ]]
                return first
            end
            ---@clavius end
            ]=],
            nil,
            true
        )
    end)

    it('checks returns, clauses and calls against the contracts', function()
        markers.expect_diags(
            'types',
            [=[
            ---@clavius
            ---@param n integer
            ---@pre n
            --! E-unsupported-feature
            local function none(n)
                return n --! E-type-mismatch
            end
            ---@clavius
            ---@return boolean
            local function flag()
                if true then
                    return --! E-type-mismatch
                end
                return 1 --! E-type-mismatch
            end
            ---@clavius begin
            none(true) --! E-type-mismatch
            local x = none(1) --! E-type-mismatch
            local y = flag()
            ---@clavius end
            ]=]
        )
    end)

    it('checks measures, and calls to functions defined below against their signatures', function()
        markers.expect_diags(
            'types',
            [=[
            local g
            ---@clavius begin
            ---@param n integer
            ---@param on boolean
            ---@decrease n, on
            --! E-type-mismatch
            ---@return integer
            local function f(n, on)
                return g(on) --! E-type-mismatch E-type-mismatch
            end
            ---@param n integer
            ---@return boolean
            function g(n)
                return n > 0
            end
            local x = g(1)
            ---@clavius end
            ]=]
        )
    end)

    it('checks loop conditions, bounds, invariants and measures', function()
        local c = markers.expect_diags(
            'types',
            [=[
            ---@clavius begin
            local n = 1
            local on = true
            ---@invariant n
            --! E-unsupported-feature
            ---@decrease on
            --! E-type-mismatch
            while n do end --! E-unsupported-feature
            ---@invariant on
            ---@decrease n, on
            --! E-type-mismatch
            repeat local m = n until m --! E-unsupported-feature
            for i = on, 2, 1.5 do end --! E-type-mismatch E-type-mismatch
            ---@invariant i
            --! E-unsupported-feature
            for i = 1, n do
                local k = i
            end
            ---@clavius end
            ]=]
        )
        local res = assert(c.res)
        local found = {}
        for id, n in ipairs(c.src.nodes) do
            if n.tag == 'Binder' and (n.name == 'i' or n.name == 'k') then
                found[#found + 1] = ('%s %s'):format(res.names[id], tostring(type_text(c, id)))
            end
        end
        assert.are.same({ 'i$4 int53', 'i$5 int53', 'k$6 int53' }, found)
    end)
    it('gives ghost locals and spec arithmetic the exact type Int', function()
        local c = driver.run_until(
            'types',
            [=[
            ---@clavius begin
            --[[@spec
            ---@param n Nat
            ---@return Nat
            local function same(n) return n end
            ]]
            local x = 1
            ---@ghost local g = x + 1
            ---@ghost local h = same(x)
            ---@ghost local p = g > 0
            ---@clavius end
            ]=],
            1
        )
        assert.are.same({}, c.diags)
        local res = assert(c.res)
        local found = {}
        for id, n in ipairs(c.src.nodes) do
            if n.tag == 'Binder' or (n.tag == 'BinOp' and n.op == 'add') then
                found[#found + 1] = ('%s %s'):format(res.names[id] or n.tag, tostring(type_text(c, id)))
            end
        end
        assert.are.same({ 'same$1 nil', 'n$2 Nat', 'x$4 int53', 'BinOp Int', 'g$5 Int', 'h$6 Int', 'p$7 boolean' }, found)
    end)

    it('keeps Int and Nat out of exec signatures, and converts between integer types', function()
        markers.expect_diags(
            'types',
            [=[
            ---@clavius begin
            --[[@spec
            ---@param n Nat
            ---@param b boolean
            ---@return Int
            local function s(n, b) return n end
            ]]
            ---@param n Int --! E-type-mismatch
            local function f(n) end
            ---@param m integer
            ---@post s(m, true) >= 0
            ---@post s(true, true) >= 0 --! E-type-mismatch
            local function g(m) end
            ---@clavius end
            ]=]
        )
    end)

    it("infers a quantifier's bound variables as booleans or Ints from their uses", function()
        local c = driver.run_until(
            'types',
            [=[
            ---@clavius begin
            --[[@spec
            ---@param n Nat
            ---@param b boolean
            ---@return Int
            local function s(n, b) return n end
            ]]
            ---@assert forall(function(i, b) return s(i, b) >= 0 end)
            ---@assert forall(function(p, q) return implies(p, q) or (p == (1 < 2)) end)
            ---@assert exists(function(i, j) return i + 1 == j end)
            ---@assert forall(function(k) local d = k * 2 return d == k + k end)
            ---@clavius end
            ]=],
            1
        )
        assert.are.same({}, c.diags)
        local res = assert(c.res)
        local found = {}
        for id, n in ipairs(c.src.nodes) do
            if n.tag == 'Binder' and res.names[id]:match '^[ibpqjkd]%$' then
                found[#found + 1] = ('%s %s'):format(res.names[id], tostring(type_text(c, id)))
            end
        end
        assert.are.same(
            { 'b$3 boolean', 'i$5 Int', 'b$6 boolean', 'p$7 boolean', 'q$8 boolean', 'i$9 Int', 'j$10 Int', 'k$11 Int', 'd$12 Int' },
            found
        )
    end)

    it("types a `generalize` parameter from the conditions of its body's `assert` and `assume`", function()
        local c = driver.run_until(
            'types',
            [=[
            ---@clavius begin
            --[[@proof
                generalize(function(x)
                    assume(x)
                    assert(true)
                end)
                generalize(function(y)
                    assert(y)
                end)
            ]]
            ---@clavius end
            ]=],
            1
        )
        assert.are.same({}, c.diags)
        local res = assert(c.res)
        local found = {}
        for id, n in ipairs(c.src.nodes) do
            if n.tag == 'Binder' then
                found[#found + 1] = ('%s %s'):format(res.names[id], tostring(type_text(c, id)))
            end
        end
        assert.are.same({ 'x$1 boolean', 'y$2 boolean' }, found)
    end)

    it('types a bound variable compared with a boolean that its spelling alone does not show', function()
        local c = driver.run_until(
            'types',
            [=[
            ---@clavius begin
            --[[@spec
            ---@param i Int
            ---@return boolean
            local function p(i) return i > 0 end
            ]]
            local t = true
            ---@param flag boolean
            ---@pre forall(function(z) return z == flag end)
            local function g(flag) end
            ---@assert forall(function(x) return x == p(1) end)
            ---@assert forall(function(y) return y == (1 < 2) end)
            ---@assert forall(function(w) return w ~= t end)
            ---@clavius end
            ]=],
            1
        )
        assert.are.same({}, c.diags)
        local res = assert(c.res)
        local found = {}
        for id, n in ipairs(c.src.nodes) do
            if n.tag == 'Binder' and res.names[id]:match '^[xyzw]%$' then
                found[#found + 1] = ('%s %s'):format(res.names[id]:sub(1, 1), tostring(type_text(c, id)))
            end
        end
        assert.are.same({ 'z boolean', 'x boolean', 'y boolean', 'w boolean' }, found)
    end)

    it("infers through a body's locals and through `==` between bound variables", function()
        local c = driver.run_until(
            'types',
            [=[
            ---@clavius begin
            --[[@spec
            ---@param i Int
            ---@return Int
            local function f(i) return i end
            ]]
            ---@assert forall(function(a) local d = a return f(d) >= f(d) end)
            ---@assert forall(function(x, y) return implies(x == y and x > 0, y > 0) end)
            ---@assert forall(function(u, v) return implies(u == v, v) end)
            ---@clavius end
            ]=],
            1
        )
        assert.are.same({}, c.diags)
        local res = assert(c.res)
        local found = {}
        for id, n in ipairs(c.src.nodes) do
            if n.tag == 'Binder' and res.names[id]:match '^[axyuv]%$' then
                found[#found + 1] = ('%s %s'):format(res.names[id]:sub(1, 1), tostring(type_text(c, id)))
            end
        end
        assert.are.same({ 'a Int', 'x Int', 'y Int', 'u boolean', 'v boolean' }, found)
    end)

    it("gives `choose` its bound variable's type, which a ghost local of an integer widens to Int", function()
        local c = driver.run_until(
            'types',
            [=[
            ---@clavius begin
            --[[@spec
            ---@param i Int
            ---@return Int
            local function f(i) return i end

            ---@param n Nat
            ---@return boolean
            local function big(n) return n > 10 end
            ]]
            --[[@ghost
                local w = choose(function(i) return f(i) > 0 end)
                local b = choose(function(x) return x end)
                local v = choose(big)
            ]]
            ---@clavius end
            ]=],
            1
        )
        assert.are.same({}, c.diags)
        local res = assert(c.res)
        local calls = {}
        local locals = {}
        for id, n in ipairs(c.src.nodes) do
            if res.prelude[id] == 'choose' then
                calls[#calls + 1] = type_text(c, id)
            elseif n.tag == 'Binder' and res.names[id]:match '^[wbv]%$' then
                locals[#locals + 1] = ('%s %s'):format(res.names[id]:sub(1, 1), tostring(type_text(c, id)))
            end
        end
        assert.are.same({ 'Int', 'boolean', 'Nat' }, calls)
        -- a ghost local with an integer value is always an `Int`, however v would carry the fact it >= 0
        assert.are.same({ 'w Int', 'b boolean', 'v Int' }, locals)
    end)

    it("reports a bound variable that its uses don't type, and a body that isn't a boolean", function()
        markers.expect_diags(
            'types',
            [=[
            ---@clavius begin
            --[[@spec
            ---@param i Int
            ---@return Int
            local function f(i) return i end
            ]]
            ---@assert forall(function(i, j) return f(i) > 0 end) --! E-unsupported-type
            ---@assert forall(function(a, b) return a == b end) --! E-unsupported-type E-unsupported-type
            ---@assert forall(function(i) return f(i) end) --! E-type-mismatch
            -- a use as a boolean wins, so the use as an integer is the error
            ---@assert forall(function(i) return f(i) > 0 and i end) --! E-type-mismatch
            -- `a == b` makes them one type, so `b`'s use as a boolean makes `a + 1` the error
            ---@assert forall(function(a, b) return implies(a == b and b, a + 1 > 0) end) --! E-type-mismatch
            ---@assert implies(1, true) --! E-unsupported-feature
            ---@assert forall(f) --! E-type-mismatch
            --[[@proof local z = choose(f) ]] --! E-type-mismatch
            ---@clavius end
            ]=]
        )
    end)

    it("uses the classes of the run's `---@meta` files, ahead of the file's own", function()
        markers.expect_diags(
            'types',
            [=[
            ---@class V
            --! E-misplaced-directive
            ---@field y integer

            ---@clavius begin
            ---@param v V
            ---@param u U
            local function f(v, u) end
            ---@clavius end
            ]=],
            [=[
            ---@meta host
            ---@class V
            ---@field x integer

            ---@class U
            ---@field x integer

            ---@class U
            --! E-misplaced-directive
            ---@field y integer
            ]=]
        )
    end)

    it('types a call through a library alias as a call of the function', function()
        local text = [=[
            local floor = math.floor
            local m = math.min
            ---@clavius begin
            local a = floor(7 / 2)
            local b = m(a, 1)
            ---@clavius end
        ]=]
        local c = driver.run_until('types', text, 1, nil, nil, true)
        assert.are.same({}, c.diags)
        local ops = {}
        for id, op in pairs(assert(c.typeinfo).ops) do
            local s = c.src.spans[id]
            if s.file == c.file then
                ops[#ops + 1] = ('%s %s'):format(text:sub(s.start, s.finish), op.op)
            end
        end
        table.sort(ops)
        assert.are.same({ 'floor(7 / 2) int.floordiv', 'm(a, 1) call' }, ops)
    end)

    it('records the resolved operation of each call, integer division and `%`', function()
        local text = [=[
            ---@clavius
            ---@param a integer
            ---@param b integer
            ---@pre b ~= 0
            ---@post result == math.floor(a / b)
            ---@return integer
            local function q(a, b)
                return math.floor((a) / b) + a % b + math.abs(a) * 0
            end
            ---@clavius begin
            local x = q(1, 2)
            ---@clavius end
        ]=]
        local c = driver.run_until('types', text, 1, nil, nil, true)
        assert.are.same({}, c.diags)
        local typeinfo = assert(c.typeinfo)
        local found = {}
        for id, op in pairs(typeinfo.ops) do
            local s = c.src.spans[id]
            local callee = op.callee and c.src.spans[op.callee].file or 0
            if s.file == c.file then
                found[#found + 1] = ('%s %s %s %s'):format(text:sub(s.start, s.finish), op.op, callee, tostring(op.trusted))
            end
        end
        table.sort(found)
        assert.are.same({
            'a % b int.mod 0 false',
            'math.abs(a) call 2 true',
            'math.floor((a) / b) int.floordiv 0 false',
            'math.floor(a / b) int.floordiv 0 false',
            'q(1, 2) call 1 false',
        }, found)
    end)

    it('types `T[]` and `Seq<T>` as one Seq type, of elements of any type', function()
        local c = markers.expect_diags(
            'types',
            [=[
            ---@clavius begin

            ---@class P
            ---@field on boolean

            ---@param a integer[]
            ---@param b Seq<integer>
            ---@param c boolean[]
            local function f(a, b, c)
            end

            ---@param p P[]
            ---@param q integer[][]
            ---@param r Int[] --! E-type-mismatch
            local function g(p, q, r)
            end

            ---@clavius end
            ]=]
        )
        local found = {}
        for id, n in ipairs(c.src.nodes) do
            if n.tag == 'Binder' and n.name:match '^[abcpq]$' then
                found[#found + 1] = ('%s %s'):format(n.name, tostring(type_text(c, id)))
            end
        end
        assert.are.same({ 'a int53[]', 'b int53[]', 'c boolean[]', 'p P[]', 'q int53[][]' }, found)
    end)

    it('reads lengths and elements of Seqs, by integer index', function()
        local c = markers.expect_diags(
            'types',
            [=[
            ---@clavius begin
            ---@param t integer[]
            ---@param n integer
            ---@param on boolean
            local function f(t, n, on)
                local a = #t
                local b = t[n]
                local c = #n --! E-type-mismatch
                local d = t[on] --! E-type-mismatch
                local e = t.x --! E-type-mismatch
                ---@ghost local g = #t
            end
            ---@clavius end
            ]=]
        )
        local found = {}
        for id, n in ipairs(c.src.nodes) do
            if n.tag == 'Binder' and n.name:match '^[abg]$' then
                found[#found + 1] = ('%s %s'):format(n.name, tostring(type_text(c, id)))
            end
        end
        assert.are.same({ 'a int53', 'b int53', 'g Int' }, found)
    end)

    it('gives a table constructor a Seq type from where its value goes, and checks its items', function()
        local c = markers.expect_diags(
            'types',
            [=[
            ---@clavius begin
            ---@type integer[]
            local a = {}
            ---@type integer[]
            local b = { 1, 2, 3 }
            ---@type integer[]
            local c = { 1, x = 2 } --! E-type-mismatch
            ---@type boolean[]
            local d = { true, 1 } --! E-type-mismatch
            ---@clavius end
            ]=]
        )
        local found = {}
        for id, n in ipairs(c.src.nodes) do
            if n.tag == 'Binder' and n.name:match '^[ab]$' then
                found[#found + 1] = ('%s %s'):format(n.name, tostring(type_text(c, id)))
            end
        end
        assert.are.same({ 'a int53[]', 'b int53[]' }, found)
    end)

    it('stores `nil` into a Seq only as a pop, `t[#t] = nil`', function()
        markers.expect_diags(
            'types',
            [=[
            ---@clavius
            ---@param t integer[]
            ---@param n integer
            ---@mut t
            local function f(t, n)
                t[#t] = nil
                t[n] = nil --! E-type-mismatch
                t[#t], n = nil, 1 --! E-type-mismatch
            end
            ]=]
        )
    end)

    it('types the `Seq` functions over the type of their first argument', function()
        local c = markers.expect_diags(
            'types',
            [=[
            ---@clavius begin
            ---@param t integer[]
            ---@param u boolean[]
            ---@param n integer
            local function f(t, u, n)
                ---@ghost local a = Seq.push(t, 1)
                ---@ghost local b = Seq.count(Seq.update(t, n, 2), 3)
                ---@ghost local c = Seq.perm(Seq.sub(t, 1, n), Seq.concat(t, {}))
                ---@ghost local d = Seq.push(n, 1)
                --! E-type-mismatch
                ---@ghost local e = Seq.push(u, 1)
                --! E-type-mismatch
                ---@ghost local g = Seq.update(t, true, 1)
                --! E-type-mismatch
                ---@ghost local h = Seq.concat(t, u)
                --! E-type-mismatch
                ---@ghost local k = t == {}
                ---@ghost local o = {} == t
                ---@ghost local l = Seq.last(u)
                ---@ghost local m = Seq.drop_last(u)
            end
            ---@clavius end
            ]=]
        )
        local found = {}
        for id, n in ipairs(c.src.nodes) do
            if n.tag == 'Binder' and n.name:match '^[abcklmo]$' then
                found[#found + 1] = ('%s %s'):format(n.name, tostring(type_text(c, id)))
            end
        end
        assert.are.same({ 'a int53[]', 'b Int', 'c boolean', 'k boolean', 'o boolean', 'l boolean', 'm boolean[]' }, found)
    end)

    it('infers a bound variable as an index or an element of the `Seq` function it is passed to', function()
        local c = driver.run_until(
            'types',
            [=[
            ---@clavius begin
            ---@param t boolean[]
            ---@pre forall(function(x, i) return Seq.count(Seq.update(t, i, x), x) >= 0 end)
            ---@pre forall(function(y) return implies(y == Seq.last(t), Seq.count(t, y) >= 1) end)
            local function f(t) end
            ---@clavius end
            ]=],
            1
        )
        assert.are.same({}, c.diags)
        local found = {}
        for id, n in ipairs(c.src.nodes) do
            if n.tag == 'Binder' and n.name:match '^[xiy]$' then
                found[#found + 1] = ('%s %s'):format(n.name, tostring(type_text(c, id)))
            end
        end
        assert.are.same({ 'x boolean', 'i Int', 'y boolean' }, found)
    end)

    it('types the built-in `table` functions over their Seq', function()
        local c = markers.expect_diags(
            'types',
            [=[
            ---@clavius
            ---@param t integer[]
            ---@param n integer
            ---@mut t
            local function f(t, n)
                table.insert(t, n)
                table.insert(t, 1, n)
                local a = table.remove(t)
                local b = table.remove(t, 1)
                local c = table.maxn(t)
                table.insert(n, 1) --! E-type-mismatch
                table.insert(t, true) --! E-type-mismatch
                table.insert(t, true, 1) --! E-type-mismatch
                local d = table.remove(t, true) --! E-type-mismatch
                local e = table.insert(t, 1) --! E-type-mismatch
            end
            ]=],
            nil,
            true
        )
        local found = {}
        for id, n in ipairs(c.src.nodes) do
            if n.tag == 'Binder' and n.name:match '^[abc]$' then
                found[#found + 1] = ('%s %s'):format(n.name, tostring(type_text(c, id)))
            end
        end
        assert.are.same({ 'a int53', 'b int53', 'c int53' }, found)
    end)

    it("gives an `ipairs` loop's names an index and the element there", function()
        local c = markers.expect_diags(
            'types',
            [=[
            ---@clavius begin
            ---@param t boolean[]
            ---@param n integer
            local function f(t, n)
                for i, x in ipairs(t) do
                end
                for j in ipairs(n) do --! E-type-mismatch
                end
                --[[@proof
                for k, y in ipairs(t) do
                end
                ]]
            end
            ---@clavius end
            ]=]
        )
        local found = {}
        for id, n in ipairs(c.src.nodes) do
            if n.tag == 'Binder' and n.name:match '^[ixky]$' then
                found[#found + 1] = ('%s %s'):format(n.name, tostring(type_text(c, id)))
            end
        end
        assert.are.same({ 'i int53', 'x boolean', 'k Int', 'y boolean' }, found)
    end)

    it('records `#t` and `t[i]` on a Seq as operations', function()
        local text = [=[
            ---@clavius
            ---@param t integer[]
            ---@pre #t > 0
            ---@return integer
            local function f(t)
                return t[1]
            end
        ]=]
        local c = driver.run_until('types', text, 1)
        assert.are.same({}, c.diags)
        local found = {}
        for id, op in pairs(assert(c.typeinfo).ops) do
            local s = c.src.spans[id]
            found[#found + 1] = ('%s %s'):format(text:sub(s.start, s.finish), op.op)
        end
        table.sort(found)
        assert.are.same({ '#t seq.len', 't[1] seq.at' }, found)
    end)

    it("infers a bound variable's type from the Seq element or the field it is compared with", function()
        local c = driver.run_until(
            'types',
            [=[
            ---@clavius begin
            ---@class R
            ---@field on boolean

            ---@param t integer[]
            ---@param u boolean[]
            ---@param r R
            ---@mut u
            ---@pre forall(function(x, k) return x == t[k] end)
            ---@pre forall(function(p, k) return p == u[k] end)
            ---@pre forall(function(y) return y == r.on end)
            ---@post forall(function(q, k) return q == old(u)[k] end)
            local function f(t, u, r)
            end
            ---@clavius end
            ]=],
            1
        )
        local res = assert(c.res)
        local found = {}
        for id, n in ipairs(c.src.nodes) do
            if n.tag == 'Binder' and res.names[id]:match '^[xpyq]%$' then
                found[#found + 1] = ('%s %s'):format(n.name, tostring(type_text(c, id)))
            end
        end
        assert.are.same({ 'x Int', 'p boolean', 'y boolean', 'q boolean' }, found)
    end)

    it('types string literals and `string` annotations, and `uint8` only in spec and proof code', function()
        local c = markers.expect_diags(
            'types',
            [=[
            ---@clavius begin

            ---@class Named
            ---@field name string

            ---@param s string
            ---@param n Named
            ---@param t string[]
            local function f(s, n, t)
                local a = 'hi'
                local b = n.name
                local c = t[1]
                ---@type uint8 --! E-type-mismatch
                local d = 1
                ---@ghost local e = Str.byte(s, 1)
            end

            --[[@lemma
            ---@param x uint8
            local function g(x) end
            ]]

            ---@clavius end
            ]=]
        )
        local found = {}
        for id, n in ipairs(c.src.nodes) do
            if n.tag == 'Binder' and n.name:match '^[abcsx]$' then
                found[#found + 1] = ('%s %s'):format(n.name, tostring(type_text(c, id)))
            end
        end
        assert.are.same({ 's string', 'a string', 'b string', 'c string', 'x uint8' }, found)
    end)

    it('reads the length of a string and joins two strings, but not a string and a boolean', function()
        local text = [=[
            ---@clavius begin
            ---@param s string
            ---@param n integer
            ---@param on boolean
            local function f(s, n, on)
                local a = #s
                local b = s .. 'x'
                local d = on .. s --! E-type-mismatch
                local k = s .. on --! E-type-mismatch
                local e = s == 'x'
                local g = s == n --! E-type-mismatch
                local h = s < 'x' --! E-type-mismatch E-type-mismatch
            end
            ---@clavius end
        ]=]
        local c = markers.expect_diags('types', text)
        local found = {}
        for id, n in ipairs(c.src.nodes) do
            if n.tag == 'Binder' and n.name:match '^[abe]$' then
                found[#found + 1] = ('%s %s'):format(n.name, tostring(type_text(c, id)))
            end
        end
        assert.are.same({ 'a int53', 'b string', 'e boolean' }, found)
        local ops = {}
        for id, op in pairs(assert(c.typeinfo).ops) do
            local span = c.src.spans[id]
            ops[#ops + 1] = ('%s %s'):format(c.files[1].text:sub(span.start, span.finish), op.op)
        end
        table.sort(ops)
        assert.are.same({ '#s seq.len', "s .. 'x' str.concat" }, ops)
    end)

    it('types the `Str` functions over a string and integer indices', function()
        local c = markers.expect_diags(
            'types',
            [=[
            ---@clavius begin
            ---@param s string
            ---@param n integer
            ---@param t integer[]
            ---@param x thread
            local function f(s, n, t, x)
                ---@ghost local a = Str.len(s)
                ---@ghost local b = Str.byte(s, n)
                ---@ghost local c = Str.sub(s, 1, n)
                ---@ghost local d = Str.bytes(s)
                ---@ghost local e = Str.len(t)
                --! E-type-mismatch
                ---@ghost local g = Str.byte(s, true)
                --! E-type-mismatch
                ---@ghost local h = Str.sub(s, 1, s)
                --! E-type-mismatch
                ---@ghost local k = Str.len(x)
                --! E-unsupported-type
            end
            ---@clavius end
            ]=]
        )
        local found = {}
        for id, n in ipairs(c.src.nodes) do
            if n.tag == 'Binder' and n.name:match '^[abcd]$' then
                found[#found + 1] = ('%s %s'):format(n.name, tostring(type_text(c, id)))
            end
        end
        -- a ghost local holds a byte as an `Int`
        assert.are.same({ 'a Int', 'b Int', 'c string', 'd uint8[]' }, found)
    end)

    it('infers a bound variable from the `Str` function it is passed to, but never from `..`', function()
        local c = markers.expect_diags(
            'types',
            [=[
            ---@clavius begin
            ---@param s string
            ---@pre forall(function(i, j) return Str.sub(s, i, j) == s end)
            ---@pre forall(function(k, x) return x == Str.byte(s, k) end)
            ---@pre forall(function(n) return n == Str.len(s) end)
            ---@pre forall(function(y) return #(y .. s) > 0 end) --! E-unsupported-type
            local function f(s) end
            ---@clavius end
            ]=]
        )
        local found = {}
        for id, n in ipairs(c.src.nodes) do
            if n.tag == 'Binder' and n.name:match '^[ijkxn]$' then
                found[#found + 1] = ('%s %s'):format(n.name, tostring(type_text(c, id)))
            end
        end
        assert.are.same({ 'i Int', 'j Int', 'k Int', 'x Int', 'n Int' }, found)
    end)

    it("calls a string's method as the `string` function of its name with as many parameters, receiver first", function()
        local c = markers.expect_diags(
            'types',
            [=[
            ---@clavius begin
            ---@param s string
            ---@param n integer
            ---@param x thread
            local function f(s, n, x)
                local a = s:byte(n)
                local b = s:sub(1)
                local c = s:sub(1, 2)
                local d = string.sub(s, 1)
                local e = s:sub(s) --! E-type-mismatch
                local g = s:sub() --! E-unsupported-feature
                local h = s:m(s .. true) --! E-unsupported-feature E-type-mismatch
                local i = (s .. true):len() --! E-type-mismatch
                n:sub(1) --! E-unsupported-feature
                s:sub(1):sub() --! E-unsupported-feature
                local j = x:sub(1) --! E-unsupported-type
                ---@ghost local k = s:len()
                --! E-mode
                ---@ghost local l = s:m()
                --! E-unsupported-feature
            end
            ---@clavius end
            ]=],
            nil,
            true
        )
        local typeinfo = assert(c.typeinfo)
        local found = {}
        for id, n in ipairs(c.src.nodes) do
            if n.tag == 'Binder' and n.name:match '^[ab]$' then
                found[#found + 1] = ('%s %s'):format(n.name, tostring(type_text(c, id)))
            end
        end
        assert.are.same({ 'a int53', 'b string' }, found)
        local calls = {}
        for id, op in pairs(typeinfo.ops) do
            local span = c.src.spans[id]
            if op.op == 'call' and span.file == 1 then
                local params = #(c.src.nodes[op.callee] --[[@as SrcFunction]]).params
                local text = c.files[1].text:sub(span.start, span.finish)
                calls[#calls + 1] = ('%s %d %s'):format(text, params, tostring(typeinfo.methods[id]))
            end
        end
        table.sort(calls)
        local want = {
            's:byte(n) 2 true',
            's:sub(1) 2 true',
            's:sub(1) 2 true',
            's:sub(1, 2) 3 true',
            's:sub(s) 2 true',
            'string.sub(s, 1) 2 nil',
        }
        assert.are.same(want, calls)
    end)

    it('types the bytes of `string.char` and the value of `tostring`', function()
        local c = markers.expect_diags(
            'types',
            [=[
            ---@clavius begin
            ---@param s string
            ---@param n integer
            ---@param t integer[]
            local function f(s, n, t)
                local a = string.char(n, 65)
                local b = tostring(n) .. tostring(true) .. tostring(s)
                local d = string.char(s) --! E-type-mismatch
                local e = tostring(t) --! E-type-mismatch
            end
            ---@clavius end
            ]=],
            nil,
            true
        )
        local found = {}
        for id, n in ipairs(c.src.nodes) do
            if n.tag == 'Binder' and n.name:match '^[ab]$' then
                found[#found + 1] = ('%s %s'):format(n.name, tostring(type_text(c, id)))
            end
        end
        assert.are.same({ 'a string', 'b string' }, found)
    end)

    it("checks `string.format`'s arguments against the directives of its literal format", function()
        local c = markers.expect_diags(
            'types',
            [=[
            ---@clavius begin
            ---@param s string
            ---@param n integer
            ---@param on boolean
            ---@param t integer[]
            local function f(s, n, on, t)
                local a = string.format('%d %5.2s %q %q %%', n, on, s, n)
                local b = ('%s'):format(n)
                local c = string.format('%5.2f %g', n, n) .. string.format('%d', n, t)
                local d = string.format(s) --! E-unsupported-feature
                local e = string.format('%y') --! E-format
                local g = string.format('%d %d', n) --! E-format
                local h = string.format('%g', s) --! E-type-mismatch
                local k = string.format('%d', s) --! E-type-mismatch
                local l = string.format('%q', t) --! E-type-mismatch
                local m = string.format('%s', t) --! E-type-mismatch
            end
            ---@clavius end
            ]=],
            nil,
            true
        )
        local found = {}
        for id, n in ipairs(c.src.nodes) do
            if n.tag == 'Binder' and n.name:match '^[abc]$' then
                found[#found + 1] = ('%s %s'):format(n.name, tostring(type_text(c, id)))
            end
        end
        assert.are.same({ 'a string', 'b string', 'c string' }, found)
    end)

    it('joins an integer to a string with `..` only in exec code, giving a string with no content spec', function()
        local text = [=[
            ---@clavius begin
            ---@param s string
            ---@param n integer
            ---@post #(s .. n) >= 0 --! E-mode
            local function f(s, n)
                local a = s .. n
                local b = 1 .. s
                ---@ghost local c = n .. s
                --! E-mode
            end
            ---@clavius end
        ]=]
        local c = markers.expect_diags('types', text)
        local ops = {}
        for id, op in pairs(assert(c.typeinfo).ops) do
            local span = c.src.spans[id]
            ops[#ops + 1] = ('%s %s'):format(c.files[1].text:sub(span.start, span.finish), op.op)
        end
        table.sort(ops)
        assert.are.same({ '1 .. s str.fresh', 's .. n str.fresh' }, ops)
    end)

    it("calls `string.format` as a string's method for a value, and no other built-in", function()
        local text = [=[
            ---@clavius begin
            ---@param s string
            ---@param n integer
            local function f(s, n)
                local a = ('%d'):format(n)
                local b = s:format(n) --! E-unsupported-feature
                local d = s:char(65) --! E-unsupported-feature
                local g = s:sub(true):format(n) --! E-type-mismatch E-unsupported-feature
                s:format(n) --! E-unsupported-call
                ---@ghost local e = ('%d'):format(1)
                --! E-mode
            end
            ---@clavius end
        ]=]
        local c = markers.expect_diags('types', text, nil, true)
        local ops = {}
        for id, op in pairs(assert(c.typeinfo).ops) do
            local span = c.src.spans[id]
            if span.file == 1 then
                ops[#ops + 1] = ('%s %s %s'):format(c.files[1].text:sub(span.start, span.finish), op.op, tostring(c.typeinfo.methods[id]))
            end
        end
        table.sort(ops)
        assert.are.same({ "('%d'):format(n) string.format true", 's:sub(true) call true' }, ops)
        -- a run has the built-in only with the shipped specs
        markers.expect_diags(
            'types',
            [=[
            ---@clavius begin
            local a = ('%d'):format(1) --! E-unsupported-feature
            ---@clavius end
            ]=]
        )
    end)

    it('types the arguments of `print`, which gives no value', function()
        local text = [=[
            ---@clavius begin
            ---@param s string
            ---@param n integer
            ---@param t integer[]
            local function f(s, n, t)
                print(n, s, true)
                print(t) --! E-type-mismatch
                local x = print(n) --! E-type-mismatch
            end
            ---@clavius end
        ]=]
        local c = markers.expect_diags('types', text, nil, true)
        local ops = {}
        for id, op in pairs(assert(c.typeinfo).ops) do
            local span = c.src.spans[id]
            if span.file == 1 and op.op == 'print' then
                ops[#ops + 1] = c.files[1].text:sub(span.start, span.finish)
            end
        end
        table.sort(ops)
        assert.are.same({ 'print(n)', 'print(n, s, true)', 'print(t)' }, ops)
    end)

    it("types `assert`'s message and `error`'s arguments as any value, but not a literal", function()
        local text = [=[
            ---@clavius begin
            ---@param s string
            ---@param n integer
            local function f(s, n)
                assert(n > 0, s .. n)
                assert(n > 0, 'n', s .. s)
                assert() --! E-type-mismatch
                assert(n > 0, n + true) --! E-type-mismatch
                if n > 1 then
                    error(s, 2)
                    error(n .. true) --! E-type-mismatch
                end
            end
            ---@clavius end
        ]=]
        local c = markers.expect_diags('types', text)
        local found = {}
        for id, n in ipairs(c.src.nodes) do
            local span = c.src.spans[id]
            if n.tag == 'Literal' and span.file == 1 then
                found[#found + 1] = ('%s %s'):format(c.files[1].text:sub(span.start, span.finish), tostring(type_text(c, id)))
            end
        end
        table.sort(found)
        assert.are.same({ "'n' nil", '0 int53', '0 int53', '0 int53', '1 int53', '2 nil', 'true boolean', 'true boolean' }, found)
    end)

    it('types `table.concat` over an array of strings or integers, a string separator and an integer range', function()
        local c = markers.expect_diags(
            'types',
            [=[
            ---@clavius begin
            ---@param t string[]
            ---@param u integer[]
            ---@param v boolean[]
            ---@param n integer
            local function f(t, u, v, n)
                local a = table.concat(t)
                local b = table.concat(u, ', ', 1, n)
                local d = table.concat(v) --! E-type-mismatch
                local e = table.concat(t, n) --! E-type-mismatch
                local g = table.concat(t, '', true) --! E-type-mismatch
            end
            ---@clavius end
            ]=],
            nil,
            true
        )
        local found = {}
        for id, n in ipairs(c.src.nodes) do
            if n.tag == 'Binder' and n.name:match '^[ab]$' then
                found[#found + 1] = ('%s %s'):format(n.name, tostring(type_text(c, id)))
            end
        end
        assert.are.same({ 'a string', 'b string' }, found)
    end)

    it('types `Str.join` over an array of strings and a string, and infers no bound variable from them', function()
        markers.expect_diags(
            'types',
            [=[
            ---@clavius begin
            ---@param t string[]
            ---@param u integer[]
            ---@param s string
            ---@pre Str.join(t, s) == s
            ---@pre Str.join(u, s) == s --! E-type-mismatch
            ---@pre Str.join(t, 1) == s --! E-type-mismatch
            ---@pre forall(function(x) return Str.join(t, x) == s end) --! E-unsupported-type
            local function f(t, u, s) end
            ---@clavius end
            ]=]
        )
    end)
end)
