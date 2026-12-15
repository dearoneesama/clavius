local driver = require 'clavius.driver'
local markers = require 'support.markers'
local typetab = require 'clavius.ir.typetab'

describe('interfaces', function()
    it('reads the contracts of the functions in a `---@meta` file, and nothing else in it', function()
        local meta = [=[
            ---@meta host

            ---@extern
            ---@param n integer
            ---@pre n > 0
            ---@post result < n
            ---@return integer
            function host.f(n) end

            -- not a function: ignored, so verified code can't use it
            ---@extern
            host.limit = 10
        ]=]
        local c = driver.run_until('interfaces', 'local x = 1', 1, { { name = 'host.lua', text = meta } }, nil, true)
        assert.are.same({}, c.diags)
        local iface = assert(c.iface)
        local fn = assert(iface.functions['host.f'])[1]
        assert.are.equal('extern', iface.kinds[fn])
        assert.are.equal('stdlib', iface.kinds[iface.functions['math.min'][1]])
        assert.is_nil(iface.functions['host.limit'])
        -- the parameter and the value are typed, so a call can lower the contract
        local n = c.src.nodes[fn] --[[@as SrcFunction]]
        assert.are.equal(typetab.INT53, iface.typeinfo.types[n.params[1]])
    end)

    it('keeps only the names of the built-in functions that the shipped specs declare, once per form', function()
        local c = driver.run_until('interfaces', 'local x = 1', 1, nil, nil, true)
        assert.are.same({}, c.diags)
        local iface = assert(c.iface)
        local builtins = { 'table.insert', 'table.remove', 'table.maxn', 'table.concat', 'string.char', 'string.format', 'tostring', 'print' }
        local want = {}
        for _, name in ipairs(builtins) do
            want[name] = true
        end
        assert.are.same(want, iface.builtins)
        assert.is_nil(iface.functions['string.format'])
        assert.is_nil(iface.functions['assert'])
        assert.is_nil(iface.functions['error'])
        assert.is_nil(iface.functions['table.insert'])
        assert.is_not_nil(iface.functions['table.sort'])
    end)

    it("needs `---@extern` on the project's functions, and only a spec's directives", function()
        markers.expect_diags(
            'interfaces',
            'local x = 1',
            [=[
            ---@meta
            function host.f() end --! E-misplaced-directive
            ---@extern
            ---@unsafe
            --! E-unsupported-directive
            function host.g() end
            ]=]
        )
    end)

    it('rejects marked code in a `---@meta` file, and a name declared twice with as many parameters', function()
        markers.expect_diags(
            'interfaces',
            'local x = 1',
            [=[
            ---@meta
            ---@clavius begin
            --! E-misplaced-directive
            local y = 1
            ---@clavius end
            ---@extern
            function host.f() end
            ---@extern
            function host.f() end --! E-misplaced-directive
            ---@extern
            ---@param x integer
            function host.f(x) end
            ]=]
        )
    end)

    it('keeps a declaration of a name for each number of parameters', function()
        local meta = [=[
            ---@meta host

            ---@extern
            ---@param s string
            ---@param i integer
            function host.f(s, i) end

            ---@extern
            ---@param s string
            function host.f(s) end

            ---@extern
            ---@param s string
            ---@param i integer
            ---@param j integer
            function host.f(s, i, j) end
        ]=]
        local c = driver.run_until('interfaces', 'local x = 1', 1, { { name = 'host.lua', text = meta } })
        assert.are.same({}, c.diags)
        local found = {}
        for _, fn in ipairs(assert(c.iface).functions['host.f']) do
            found[#found + 1] = #(c.src.nodes[fn] --[[@as SrcFunction]]).params
        end
        -- in the order of the file
        assert.are.same({ 2, 1, 3 }, found)
    end)

    it('rejects a host function with the name of a Lua global or a library function', function()
        -- each would replace a built-in, a ban or a shipped spec with a trusted contract
        markers.expect_diags(
            'interfaces',
            'local x = 1',
            [=[
            ---@meta
            ---@extern
            ---@param v boolean
            function assert(v) end --! E-misplaced-directive
            ---@extern
            ---@param n integer
            function pcall(n) end --! E-misplaced-directive
            ---@extern
            ---@param x integer
            function math.min(x) end --! E-misplaced-directive
            ---@extern
            ---@param n integer
            function _G.f(n) end --! E-misplaced-directive
            ---@extern
            ---@param n integer
            function host.f(n) end
            ]=]
        )
    end)

    it('reads the classes of a `---@meta` file, and lets its host functions take `---@mut` tables', function()
        markers.expect_diags(
            'interfaces',
            'local x = 1',
            [=[
            ---@meta host
            ---@class V
            ---@field x integer

            ---@extern
            ---@param v V
            ---@mut v
            ---@post v.x == old(v).x + 1
            function host.nudge(v) end
            ]=]
        )
    end)

    it('rejects a `---@mut` on a host function that names no table parameter', function()
        markers.expect_diags(
            'interfaces',
            'local x = 1',
            [=[
            ---@meta
            ---@extern
            ---@param n integer
            ---@mut w
            --! E-misplaced-directive
            function host.f(n) end
            ]=]
        )
        markers.expect_diags(
            'interfaces',
            'local x = 1',
            [=[
            ---@meta
            ---@extern
            ---@param n integer
            ---@mut n
            --! E-misplaced-directive
            function host.g(n) end
            ]=]
        )
    end)

    it('reports a class that a `---@meta` file repeats, where one of its functions uses the class', function()
        markers.expect_diags(
            'interfaces',
            'local x = 1',
            [=[
            ---@meta host
            ---@class V
            ---@field x integer

            ---@class V
            --! E-misplaced-directive
            ---@field y integer

            ---@class W
            ---@field x integer

            ---@class W
            ---@field x integer

            ---@extern
            ---@param v V
            function host.f(v) end
            ]=]
        )
    end)

    it("types a spec's signature and contract", function()
        markers.expect_diags(
            'interfaces',
            'local x = 1',
            [=[
            ---@meta
            ---@extern
            ---@param n integer
            ---@pre n + true
            --! E-type-mismatch
            function host.f(n) end
            ]=]
        )
    end)
end)
