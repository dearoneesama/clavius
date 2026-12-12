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

--- The classes of the frame tests.
local CLASSES = [=[
    ---@class Q
    ---@field on boolean
    ---@field n integer

    ---@class P
    ---@field x integer
    ---@field q Q
    ---@field r Q

    ---@param p P
    ---@mut p
    ---@return integer
    local function bump(p)
        return 0
    end
]=]

--- Runs the stages up to `effects` on `text` after the frame tests' classes, and returns, for each loop in
--- id order, its kind and what it keeps of each Seq that it writes: the Seq's unique name, then `length`,
--- `push` or `pop` for its elements on entry, `up` or `down` for the elements its counter hasn't reached,
--- `grows N` for its pushes minus pops in each iteration, and the kept field paths of its elements.
--- `load_stdlib` adds the shipped specs to the run.
--- @param text string
--- @param load_stdlib boolean|nil
--- @return string[]
local function frames(text, load_stdlib)
    local c = driver.run_until('effects', '---@clavius begin\n' .. CLASSES .. text .. '\n---@clavius end\n', 1, nil, nil, load_stdlib)
    assert.are.same({}, c.diags)
    local res = assert(c.res)
    local effects = assert(c.effects)
    local out = {}
    for id, n in ipairs(c.src.nodes) do
        if support.LOOPS[n.tag] then
            local parts = { n.tag }
            for _, f in ipairs(effects.frames[id] or {}) do
                local kept = {}
                if f.length then
                    kept[#kept + 1] = 'length'
                end
                if f.prefix ~= nil then
                    kept[#kept + 1] = f.prefix
                end
                if f.unreached ~= nil then
                    kept[#kept + 1] = f.unreached
                end
                if f.growth ~= nil then
                    kept[#kept + 1] = ('grows %d'):format(f.growth)
                end
                for _, fields in ipairs(f.fields) do
                    kept[#kept + 1] = table.concat(fields, '.')
                end
                parts[#parts + 1] = ('%s(%s)'):format(res.names[f.path.root], table.concat(kept, ', '))
            end
            out[#out + 1] = table.concat(parts, ' ')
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

    it("keeps a Seq's length, and the fields of its elements that no write reaches, whole or in part", function()
        local text = [=[
            ---@param ps P[]
            ---@mut ps
            local function f(ps)
                for i = 1, 2 do
                    ps[i].q.on = true
                    ps[i].r = { on = false, n = 0 }
                end
            end
        ]=]
        assert.are.same({ 'Fornum ps$5(length, up, x, q.n)' }, frames(text))
    end)

    it('keeps the elements on entry of a Seq that the body only pushes on', function()
        local text = [=[
            ---@param t integer[]
            ---@mut t
            local function f(t)
                for i = 1, 2 do
                    t[#t + 1] = i
                end
                for i = 1, 2 do
                    t[#t + 1] = 0
                    t[i] = 0
                end
            end
        ]=]
        assert.are.same({ 'Fornum t$5(push, grows 1)', 'Fornum t$5(grows 1)' }, frames(text))
    end)

    it('keeps the elements left and the fields, but not the length, of a Seq that the body only pops', function()
        local text = [=[
            ---@param ps P[]
            ---@mut ps
            local function f(ps)
                for i = 1, 2 do
                    ps[#ps] = nil
                end
                for i = 1, 2 do
                    ps[#ps] = nil
                    ps[#ps + 1] = { x = 0, q = { on = false, n = 0 }, r = { on = false, n = 0 } }
                end
                for i = 1, 2 do
                    ps[#ps] = nil
                    ps[1].x = 0
                end
            end
        ]=]
        assert.are.same({ 'Fornum ps$5(pop, grows -1, x, q, r)', 'Fornum ps$5(grows 0, x, q, r)', 'Fornum ps$5(grows -1, q, r)' }, frames(text))
    end)

    it('keeps nothing of a Seq that a `table` function writes, as for any `---@mut` argument', function()
        local text = [=[
            ---@param ps P[]
            ---@param t integer[]
            ---@mut ps
            ---@mut t
            local function f(ps, t)
                for i = 1, 2 do
                    table.insert(t, i)
                end
                for i = 1, 2 do
                    table.remove(ps)
                end
                for i = 1, 2 do
                    table.remove(ps, 1)
                end
            end
        ]=]
        assert.are.same({ 'Fornum', 'Fornum', 'Fornum' }, frames(text, true))
    end)

    it('keeps only the length of a Seq whose element a call may replace', function()
        local text = [=[
            ---@param ps P[]
            ---@mut ps
            local function f(ps)
                for i = 1, 2 do
                    bump(ps[1])
                end
            end
        ]=]
        assert.are.same({ 'Fornum ps$5(length)' }, frames(text))
    end)

    it('keeps nothing of a Seq that the body or the condition may replace', function()
        local text = [=[
            ---@param ps P[]
            ---@mut ps
            ---@return boolean
            local function step(ps)
                return false
            end

            ---@param ps P[]
            ---@mut ps
            local function f(ps)
                ---@type integer[]
                local u = {}
                for i = 1, 2 do
                    u = { i }
                end
                ---@decrease 0
                while step(ps) do
                end
            end
        ]=]
        assert.are.same({ 'Fornum', 'While' }, frames(text))
    end)

    it("leaves out the length of an `ipairs` loop's own Seq, which it keeps already", function()
        local text = [=[
            ---@param ps P[]
            ---@mut ps
            local function f(ps)
                for _, e in ipairs(ps) do
                    e.x = 0
                end
            end
        ]=]
        assert.are.same({ 'Forin ps$5(up, q, r)' }, frames(text))
    end)

    it("keeps the elements that a loop's counter hasn't reached when the body writes only at its index", function()
        local text = [=[
            ---@param ps P[]
            ---@param t integer[]
            ---@mut ps
            ---@mut t
            local function f(ps, t)
                for i = 2, 1, -1 do
                    ps[i].x = 0
                end
                for i = 1, 2, 2 do
                    local p = ps[i]
                    p.x = 0
                end
                for i, x in ipairs(t) do
                    t[i] = x
                end
            end
        ]=]
        assert.are.same({ 'Fornum ps$5(length, down, q, r)', 'Fornum ps$5(length, up, q, r)', 'Forin t$6(up)' }, frames(text))
    end)

    it('keeps no unreached elements for a write at another index, a step that is not literal, or a loop with no counter', function()
        local text = [=[
            ---@param ps P[]
            ---@param j integer
            ---@param s integer
            ---@mut ps
            local function f(ps, j, s)
                for i = 1, 2 do
                    ps[i].x = 0
                    ps[j].x = 0
                end
                for i = 1, 2, s do
                    ps[i].x = 0
                end
                ---@decrease 0
                while false do
                    ps[1].x = 0
                end
            end
        ]=]
        assert.are.same({ 'Fornum ps$5(length, q, r)', 'Fornum ps$5(length, q, r)', 'While ps$5(length, q, r)' }, frames(text))
    end)

    it('keeps the growth of a Seq that every iteration of a counting loop that goes on resizes alike', function()
        local text = [=[
            ---@param t integer[]
            ---@param c boolean
            ---@mut t
            local function f(t, c)
                for i = 1, 2 do
                    if c then
                        t[#t + 1] = 1
                    else
                        t[#t + 1] = 2
                    end
                end
                for i = 1, 2 do
                    if c then
                        break
                    elseif i == 2 then
                        return
                    end
                    t[#t + 1] = 1
                    t[#t + 1] = 2
                end
                -- only the paths that go on count
                for i = 1, 2 do
                    if c then
                        t[#t + 1] = 1
                        break
                    end
                    t[#t + 1] = 1
                end
                for i = 1, 2 do
                    if c then
                        t[#t + 1] = 1
                    else
                        break
                    end
                end
            end
        ]=]
        assert.are.same(
            { 'Fornum t$5(push, grows 1)', 'Fornum t$5(push, grows 2)', 'Fornum t$5(push, grows 1)', 'Fornum t$5(push, grows 1)' },
            frames(text)
        )
    end)

    it('keeps no growth when iterations resize a Seq unalike, a nested loop resizes it, or the loop has no literal step', function()
        local text = [=[
            ---@param t integer[]
            ---@param c boolean
            ---@param s integer
            ---@mut t
            local function f(t, c, s)
                for i = 1, 2 do
                    if c then
                        t[#t + 1] = 1
                    end
                end
                for i = 1, 2 do
                    if c then
                        t[#t + 1] = 1
                    elseif i == 2 then
                        t[#t] = nil
                    else
                        t[#t + 1] = 1
                    end
                end
                for i = 1, 2 do
                    for j = 1, 2 do
                        t[#t + 1] = j
                    end
                end
                for i = 1, 2, s do
                    t[#t + 1] = i
                end
                ---@decrease 0
                while false do
                    t[#t + 1] = 1
                end
            end
        ]=]
        assert.are.same(
            -- the nested loop comes first, and grows on its own
            { 'Fornum t$5(push)', 'Fornum', 'Fornum t$5(push, grows 1)', 'Fornum t$5(push)', 'Fornum t$5(push)', 'While t$5(push)' },
            frames(text)
        )
    end)

    it('keeps the frame of a Seq in a class whose other field the loop writes', function()
        local text = [=[
            ---@class B
            ---@field items integer[]
            ---@field n integer

            ---@param b B
            ---@mut b
            local function f(b)
                for i = 1, 2 do
                    b.items[i] = 0
                    b.n = i
                end
            end
        ]=]
        assert.are.same({ 'Fornum b$5(length, up)' }, frames(text))
    end)

    it('keeps nothing of a written place that is no Seq', function()
        local text = [=[
            ---@param p P
            ---@mut p
            local function f(p)
                for i = 1, bump(p) do
                end
            end
        ]=]
        assert.are.same({ 'Fornum' }, frames(text))
    end)
end)
