local markers = require 'support.markers'

describe('assignment', function()
    it('lets a local without a value be read only where every path has assigned it', function()
        markers.expect_diags(
            'assignment',
            [=[
            ---@clavius begin
            local c = 1 < 2
            -- assigned, so no constant: which way `c` goes is unknown
            c = not c
            ---@type integer
            local x
            local y = x + 1 --! E-unassigned
            ---@assert x > 0
            --! E-unassigned
            x = x + 1 --! E-unassigned
            ---@type integer
            local a
            if c then
                a = 1
            elseif c then
                a = 2
            else
                do
                    a = 3
                end
            end
            y = a
            ---@type integer
            local b
            if c then
                b = 1
            end
            y = b --! E-unassigned
            ---@type integer
            local d
            if c then
                d = 1
            elseif c then
                y = 2
            else
                d = 3
            end
            y = d --! E-unassigned
            ---@type integer
            local e
            ---@invariant e > 0
            --! E-unassigned
            while c do
                y = e --! E-unassigned
                e = 1
                y = e
                ---@type integer
                local t
                t = y
                y = t
            end
            y = e --! E-unassigned
            ---@type integer
            local f
            -- constant bounds that run the body at least once
            for i = 1, 2 do
                f = i
            end
            y = f
            ---@type integer
            local g
            for i = 2, 1 do
                g = i
            end
            y = g --! E-unassigned
            ---@type integer
            local k
            if k > 0 then --! E-unassigned
            end
            while k > 0 do --! E-unassigned
            end
            for i = k, 2 do --! E-unassigned
            end
            ---@invariant k > 0
            --! E-unassigned
            for i = 1, 2 do
            end
            ---@decrease k
            --! E-unassigned
            repeat
            until true
            --[[@proof
                ---@type Int
                local h
                assert(h > 0) --! E-unassigned
                h = 1
                assert(h > 0)
            ]]
            ---@clavius end
            ]=]
        )
    end)

    it('lets a path that returns, breaks or calls `error` leave a local without a value unassigned', function()
        markers.expect_diags(
            'assignment',
            [=[
            ---@clavius
            ---@param c boolean
            ---@return integer
            local function f(c)
                ---@type integer
                local x
                if c then
                    return 0
                else
                    x = 1
                end
                ---@type integer
                local z
                if c then
                    z = 1
                else
                    error 'no'
                end
                x = z
                ---@type integer
                local w
                if c then
                    w = 1
                else
                    assert(c)
                end
                x = w --! E-unassigned
                ---@type integer
                local y
                while c do
                    if c then
                        break
                    else
                        y = x
                    end
                    x = y
                end
                return x + y --! E-unassigned
            end
            ]=]
        )
    end)

    it("counts what a `repeat`'s body assigns after it, except on a path that breaks out first", function()
        markers.expect_diags(
            'assignment',
            [=[
            ---@clavius begin
            local c = 1 < 2
            -- assigned, so not constant: which way `c` goes is unknown
            c = not c
            local y = 0
            ---@type integer
            local g
            ---@decrease 1
            repeat
                g = 1
            until g > 0
            y = g
            ---@type integer
            local h
            ---@decrease 1
            repeat
                if c then
                    break
                end
                h = 1
            until c
            y = h --! E-unassigned
            ---@type integer
            local k
            ---@decrease 1
            repeat
                k = 1
                break
            until c
            y = k
            ---@type integer
            local m
            ---@decrease 1
            repeat
                while c do
                    break
                end
                for i = 1, 2 do
                    break
                end
                m = 1
            until c
            y = m
            ---@clavius end
            ]=]
        )
    end)

    it("counts what is assigned at a `while true`'s `break`s after it", function()
        markers.expect_diags(
            'assignment',
            [=[
            ---@clavius begin
            local c = 1 < 2
            -- assigned, so not constant: which way `c` goes is unknown
            c = not c
            local y = 0
            local a
            ---@decrease 1
            while true do
                a = 1
                break
            end
            y = a
            local b
            ---@decrease 1
            while true do
                if c then
                    break
                end
                b = 1
                break
            end
            y = b --! E-unassigned
            local d
            ---@decrease 1
            while c do
                d = 1
                break
            end
            y = d --! E-unassigned
            local f
            ---@decrease 1
            while false do
                f = 1
                break
            end
            y = f --! E-unassigned
            local e
            ---@decrease 1
            while true do
            end
            y = e
            ---@clavius end
            ]=]
        )
    end)

    it('knows which way a condition or a numeric `for` goes when it is a constant expression', function()
        markers.expect_diags(
            'assignment',
            [=[
            ---@clavius begin
            local T = 1 < 2
            local F = not T
            local y = 0
            y = y + 1
            ---@type integer
            local a
            if T then
                a = 1
            end
            y = a
            ---@type integer
            local b
            if F then
                y = 1
            elseif T then
                b = 1
            end
            y = b
            ---@type integer
            local c
            ---@decrease 1
            while T do
                c = 1
                break
            end
            y = c
            ---@type integer
            local d
            ---@decrease 1
            repeat
                if y > 0 then
                    d = 1
                    break
                end
            until F
            y = d
            ---@type integer
            local e
            for i = 3, 1, -1 do
                e = i
            end
            y = e
            ---@type integer
            local g
            for i = 1, 3, -1 do
                g = i
            end
            y = g --! E-unassigned
            ---@type integer
            local h
            for i = 1, y do
                h = i
            end
            y = h --! E-unassigned
            ---@clavius end
            ]=]
        )
    end)

    it("knows the constants that a function's body declares", function()
        markers.expect_diags(
            'assignment',
            [=[
            ---@clavius begin
            ---@return integer
            local function f()
                local N = 2
                ---@type integer
                local r
                for i = 1, N do
                    r = i
                end
                return r
            end
            ---@clavius end
            ]=]
        )
    end)

    it('reads the table of a field it writes, so its local must be assigned first', function()
        markers.expect_diags(
            'assignment',
            [=[
            ---@clavius begin
            ---@class P
            ---@field x integer

            ---@type P, P
            local r, s
            r.x = 1 --! E-unassigned
            s = { x = 1 }
            s.x = 2
            ---@clavius end
            ]=]
        )
    end)

    it('leaves alone a `local` that declares functions defined below it', function()
        markers.expect_diags(
            'assignment',
            [=[
            ---@clavius begin
            local g
            ---@param n integer
            local function f(n)
                g(n)
            end
            ---@param n integer
            function g(n) end
            ---@clavius end
            ]=]
        )
    end)

    it('reads the Seq of an `ipairs` loop before it, whose body may never run', function()
        markers.expect_diags(
            'assignment',
            [=[
            ---@clavius begin
            ---@type integer[]
            local t
            ---@type integer
            local y
            for _, x in ipairs(t) do --! E-unassigned
                y = x
            end
            local z = y --! E-unassigned
            ---@clavius end
            ]=]
        )
    end)
end)
