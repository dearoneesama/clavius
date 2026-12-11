local driver = require 'clavius.driver'
local support = require 'clavius.ir.support'

--- Runs the stages up to `effects` on `text` and returns, for each loop in id order, its kind and the
--- places it writes, each the unique name of its local and the fields below it.
--- @param text string
--- @return string[]
local function writes(text)
    local c = driver.run_until('effects', text, 1)
    assert.are.same({}, c.diags)
    local res = assert(c.res)
    local effects = assert(c.effects)
    local out = {}
    for id, n in ipairs(c.src.nodes) do
        if support.LOOPS[n.tag] then
            local names = { n.tag }
            for _, w in ipairs(effects.writes[id] or {}) do
                --- @type PathStep[]
                local place = { res.names[w.root] }
                for _, step in ipairs(w.steps) do
                    place[#place + 1] = step
                end
                names[#names + 1] = table.concat(place, '.')
            end
            out[#out + 1] = table.concat(names, ' ')
        end
    end
    return out
end

describe('effects', function()
    it('gives each loop the locals declared outside it that its body assigns', function()
        local text = [=[
            ---@clavius begin
            local x, z = 0, 0
            while x < 1 do
                local y = 0
                while y < 1 do
                    if z < 1 then
                        x = 1
                    end
                    y = 2
                end
            end
            ---@clavius end
        ]=]
        -- the inner loop comes first, since children have smaller ids
        assert.are.same({ 'While x$1 y$3', 'While x$1' }, writes(text))
    end)

    it('writes the place of a field, and of each `---@mut` argument of a call, once', function()
        local text = [=[
            ---@clavius begin
            ---@class P
            ---@field x integer
            ---@field y integer

            ---@param p P
            ---@mut p
            local function bump(p) end

            ---@param p P
            ---@param q P
            ---@mut p
            ---@mut q
            local function f(p, q)
                while p.x < 1 do
                    while p.y < 1 do
                        bump(p)
                    end
                    p.x = 1
                    q.y = 2
                    q.y = 3
                end
            end

            ---@clavius end
        ]=]
        assert.are.same({ 'While p$4', 'While p$4.x q$5.y p$4' }, writes(text))
    end)

    it('writes a whole Seq at a write to one of its elements', function()
        local text = [=[
            ---@clavius begin
            ---@class B
            ---@field items integer[]

            ---@param t integer[]
            ---@param b B
            ---@mut t
            ---@mut b
            local function f(t, b)
                for i = 1, 2 do
                    t[i] = 0
                    b.items[#b.items + 1] = 1
                end
            end

            ---@clavius end
        ]=]
        assert.are.same({ 'Fornum t$2 b$3.items' }, writes(text))
    end)

    it('gives an `ipairs` loop what its body writes, but not its own names', function()
        local text = [=[
            ---@clavius begin
            ---@type integer[]
            local t = {}
            local s = 0
            for i, x in ipairs(t) do
                s = s + x
            end
            ---@clavius end
        ]=]
        assert.are.same({ 'Forin s$2' }, writes(text))
    end)
end)
