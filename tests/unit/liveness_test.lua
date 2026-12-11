local arena = require 'clavius.ir.arena'
local driver = require 'clavius.driver'
local stringx = require 'pl.stringx'

--- Runs the stages up to `liveness` on `text`, wrapped in a region, and checks what is live after
--- each statement and condition against the `-- live:` comment on its line. The comment names the
--- locals, `-` for none, and `;` separates the sets of several nodes on one line, in source order.
--- @param text string
local function expect_live(text)
    text = ('---@clavius begin\n%s---@clavius end\n'):format(stringx.dedent(text))
    local c = driver.run_until('liveness', text, 1)
    assert.are.same({}, c.diags)
    --- @type table<integer, string>
    local want = {}
    local line = 0
    for l in (text .. '\n'):gmatch '([^\n]*)\n' do
        line = line + 1
        want[line] = l:match '%-%- live: (.-)%s*$'
    end
    local live = assert(c.liveness)
    local starts = arena.line_starts(text)
    --- @type table<integer, string>
    local got = {}
    for id = 1, #c.src.nodes do
        local set = live.after[id]
        if set ~= nil then
            local names = {}
            for binder = 1, #c.src.nodes do
                if set[binder] then
                    names[#names + 1] = (c.src.nodes[binder] --[[@as SrcBinder]]).name
                end
            end
            table.sort(names)
            local text_of = #names > 0 and table.concat(names, ' ') or '-'
            local at = arena.line_col(text, starts, c.src.spans[id].start)
            got[at] = got[at] and ('%s; %s'):format(got[at], text_of) or text_of
        end
    end
    assert.are.same(want, got)
end

describe('liveness', function()
    it('ends a local at an assignment to it, and keeps it until its last read', function()
        expect_live [=[
            local x = 1 -- live: x
            local y = x -- live: y
            x = 2 -- live: x y
            local z = x + y -- live: -
        ]=]
    end)

    it('joins the arms of an `if`, each from what is live after it', function()
        expect_live [=[
            local x = 1 -- live: x
            local y = 2 -- live: x y
            if x > 0 then -- live: x y
                y = 3 -- live: x y
            else
                x = y -- live: x y
            end
            local z = x + y -- live: -
        ]=]
    end)

    it('joins an empty arm of an `if` without changing what the other arms recorded', function()
        expect_live [=[
            local x = 1 -- live: x
            local z = 2 -- live: x z
            if x > 0 then -- live: x z
            else
                x = z -- live: x
            end
            local y = x -- live: -
        ]=]
    end)

    it('joins each condition of an `elseif` chain with the conditions and the `else` after it', function()
        expect_live [=[
            local a = 1 -- live: a
            local b = 2 -- live: a b
            local c = 3 -- live: a b c
            local d = 4 -- live: a b c d
            if a > 0 then -- live: b c d
                a = 5 -- live: a
            elseif b > 0 then -- live: c d
                a = c -- live: a
            else
                a = d -- live: a
            end
            local r = a -- live: -
        ]=]
    end)

    it("keeps what a later iteration reads live through a loop's body", function()
        expect_live [=[
            local i = 0 -- live: i
            local s = 0 -- live: i s
            while i < 10 do -- live: i s
                s = s + i -- live: i s
                i = i + 1 -- live: i s
            end
            local r = s -- live: -
        ]=]
    end)

    it('goes on from a `break` with what is live after its loop', function()
        expect_live [=[
            local x = 0 -- live: x
            local y = 0 -- live: x y
            while true do -- live: x y
                if x > 0 then -- live: x y
                    break
                end
                x = y -- live: x y
            end
            local z = x -- live: -
        ]=]
    end)

    it("reads a `repeat`'s condition after its body, with the body's locals", function()
        expect_live [=[
            local n = 0 -- live: n
            repeat
                local m = n + 1 -- live: m
                n = m -- live: m n
            until m > 3 -- live: n
            local r = n -- live: -
        ]=]
    end)

    it("evaluates a numeric `for`'s bounds once, before the loop", function()
        expect_live [=[
            local a = 1 -- live: a
            local b = 5 -- live: a b
            local s = 0 -- live: a b s
            for i = a, b do -- live: b s; s
                s = s + i -- live: s
            end
            local r = s -- live: -
        ]=]
    end)

    it("evaluates an `ipairs` loop's Seq once, and reads it in each iteration", function()
        expect_live [=[
            ---@type integer[]
            local t = {} -- live: t
            local s = 0 -- live: s t
            for i, x in ipairs(t) do -- live: s t
                s = s + x -- live: s t
            end
            local r = s -- live: -
        ]=]
    end)

    it("reads a numeric `for`'s step, and the invariants of a `for` and a `repeat` at their heads", function()
        expect_live [=[
            local d = 1 -- live: d
            local m = 0 -- live: d m
            ---@invariant m >= 0
            for i = 1, 5, d do -- live: d m; d m; m
            end
            local k = 0 -- live: k
            local n = 0 -- live: k n
            ---@invariant k >= 0
            repeat
                n = n + 1 -- live: k n
            until n > 3 -- live: k n
        ]=]
    end)

    it('reads the table of a field write and of a call, and leaves nothing live after `return`', function()
        expect_live [=[
            ---@class C
            ---@field x integer

            ---@param c C
            ---@mut c
            local function bump(c)
                c.x = c.x + 1 -- live: -
            end

            ---@type C
            local t = { x = 1 } -- live: bump t
            bump(t) -- live: t
            t.x = 2 -- live: -

            ---@param n integer
            ---@return integer
            local function h(n)
                local y = n -- live: n y
                if n > 0 then -- live: y
                    return 1 -- live: -
                end
                return y -- live: -
            end
        ]=]
    end)

    it("leaves a function defined in a region to its own walk, which reads the region's constants", function()
        expect_live [=[
            local N = 5 -- live: -
            local f -- live: -
            ---@return integer
            function f()
                return N -- live: -
            end
            ---@return integer
            local function g()
                return N -- live: -
            end
        ]=]
    end)

    it('reads invariants at the head, ends at `return`, and walks each function on its own', function()
        expect_live [=[
            ---@param n integer
            ---@return integer
            local function f(n)
                local m = n -- live: m n
                local x = 0 -- live: m n x
                ---@invariant x <= m
                while x < n do -- live: m n x
                    x = x + 1 -- live: m n x
                end
                return x -- live: -
            end
            local y = f(1) -- live: -
        ]=]
    end)

    it('keeps what ghost code reads live, and neither records nor ends a local inside it', function()
        expect_live [=[
            local x = 1 -- live: g x
            ---@ghost local g = x
            local y = 2 -- live: g x
            ---@ghost g = x
            ---@assert g > 0
            local z = x -- live: -
        ]=]
    end)
end)
