local markers = require 'support.markers'

describe('constexprs', function()
    it('folds the initializers of the locals that nothing assigns, at any depth', function()
        local c = markers.expect_diags(
            'constexprs',
            [=[
            local MAX, NEG, FLAG = 10, -5, true
            local HEX = 0x10
            local SUM = MAX + NEG * 2
            local SCALED = (MAX - 1) * -2
            local TOP = 9007199254740992
            local NEAR = 9007199254740990 + 1
            local EDGE = 9007199254740991 + 1
            local LOW = -9007199254740991 - 1
            local WIDE = 4503599627370496 * 2
            local MORE = MAX > NEG
            local LESS = NEG < MAX
            local AT_MOST = MAX <= 10
            local AT_LEAST = MAX >= 11
            local SAME = MAX == 10
            local DIFFER = FLAG ~= true
            local LOGIC = not FLAG or MORE and SAME
            local MIXED = MAX == FLAG
            local ORDER = FLAG < FLAG
            local NOT_NUMBER = not 1
            local MINUS_BOOL = -FLAG
            local AND_NUMBER = 1 and 2
            local FLOAT = 1.5
            local DIVIDED = 10 / 2
            local CALLED = math.abs(1)
            local CHANGED = 1
            CHANGED = 2
            local LATER = CHANGED + 1
            local function f()
                local INNER = MAX + 1
                if INNER > 0 then
                    local DEEP = INNER * 2
                end
            end
            ---@clavius begin
            local REGION = MAX * 2
            ---@ghost local GHOST = 1
            ---@clavius end
            ]=]
        )
        local found = {}
        for b, value in pairs(assert(c.consts).values) do
            found[#found + 1] = ('%s %s'):format(c.src.nodes[b].name, tostring(value))
        end
        table.sort(found)
        assert.are.same({
            'AT_LEAST false',
            'AT_MOST true',
            'DEEP 22',
            'DIFFER false',
            'FLAG true',
            'GHOST 1',
            'HEX 16',
            'INNER 11',
            'LESS true',
            'LOGIC true',
            'MAX 10',
            'MORE true',
            'NEAR 9.007199254741e+15',
            'NEG -5',
            'REGION 20',
            'SAME true',
            'SCALED -18',
            'SUM 0',
            'TOP 9.007199254741e+15',
        }, found)
    end)

    it('lets marked code read a local from outside its unit only when it is a constant', function()
        markers.expect_diags(
            'constexprs',
            [=[
            local K = 1 + 1
            local outer = 1
            outer = 2
            ---@clavius begin
            local x = outer --! E-unsupported-feature
            outer = 3 --! E-unsupported-feature
            local y = K
            local z = 1
            z = 2
            ---@clavius end
            ---@clavius begin
            local w = z --! E-unsupported-feature
            local v = K + y
            ---@clavius end
            ]=]
        )
    end)
end)
