local driver = require 'clavius.driver'
local markers = require 'support.markers'

-- the spec functions that the programs below call
local SPECS = [=[
--[[@spec
---@param i Int
---@return Int
local function f(i) return i end

---@param i Int
---@param j Int
---@return Int
local function g(i, j) return i + j end

---@param i Int
---@return Int
local function enc(i) return i end

---@param i Int
---@return Int
local function inv(i) return i end

---@param i Int
---@return boolean
local function p(i) return i > 0 end

---@param i Int
---@return boolean
local function q(i) return i > 1 end

---@param x boolean
---@return boolean
local function b(x) return x end

---@param i Int
---@param x boolean
---@return Int
local function h(i, x) return i end
]]
]=]

--- Runs the stages up to `triggers` on a region that holds `body` after the spec functions above, and
--- returns the trigger of each quantifier as the source text of its terms. An inner quantifier comes
--- before the one around it, as in the node arena.
--- @param body string
--- @return string[]
local function chosen(body)
    local text = ('%s---@clavius begin\n%s\n---@clavius end\n'):format(SPECS, body)
    local c = driver.run_until('triggers', text, 1)
    assert.are.same({}, c.diags)
    local res = assert(c.res)
    local groups = assert(c.triggers).groups
    local quantifiers = {}
    for id in ipairs(c.src.nodes) do
        if res.prelude[id] == 'forall' or res.prelude[id] == 'exists' or res.prelude[id] == 'generalize' then
            quantifiers[#quantifiers + 1] = id
        end
    end
    local out = {}
    for i, id in ipairs(quantifiers) do
        local terms = {}
        for j, t in ipairs(groups[id]) do
            local span = c.src.spans[t]
            terms[j] = text:sub(span.start, span.finish)
        end
        out[i] = table.concat(terms, ' ')
    end
    return out
end

describe('triggers', function()
    it('picks the smallest call that mentions every bound variable, the first of equal ones', function()
        local found = chosen [[
            ---@assert forall(function(x) return inv(enc(x)) == x end)
            ---@assert forall(function(i) return implies(p(i), q(i)) end)
            ---@assert forall(function(i, j) return implies(f(i) < f(j), g(i, j) > 0) end)
        ]]
        assert.are.same({ 'enc(x)', 'p(i)', 'g(i, j)' }, found)
    end)

    it('joins calls when no one call mentions every bound variable', function()
        local found = chosen [[
            ---@assert forall(function(i, j) return implies(i <= j, f(i) <= f(j)) end)
            ---@assert exists(function(i, j) return f(i) + f(i) == f(j) end)
            ---@assert forall(function(i, j, k) return implies(f(i) < f(j), f(j) < f(k)) end)
        ]]
        assert.are.same({ 'f(i) f(j)', 'f(i) f(j)', 'f(i) f(j) f(k)' }, found)
    end)

    it('joins the smallest set of calls, the first of equal ones', function()
        local found = chosen [[
            ---@assert forall(function(i, j) return enc(f(i)) == f(j) and f(i) > 0 end)
            ---@assert forall(function(i, j) return implies(p(i) and q(j), p(j)) end)
        ]]
        assert.are.same({ 'f(i) f(j)', 'p(i) q(j)' }, found)
    end)

    it('skips calls with arithmetic over a bound variable, but not over other values', function()
        local found = chosen [[
            local n = 3
            ---@assert forall(function(i) return f(i + 1) > f(i) end)
            ---@assert forall(function(i) return g(i, n + 1) > g(-i, n) end)
        ]]
        assert.are.same({ 'f(i)', 'g(i, n + 1)' }, found)
    end)

    it('triggers on a boolean bound variable', function()
        local found = chosen [[
            ---@assert forall(function(x) return b(x) or not b(x) end)
        ]]
        assert.are.same({ 'b(x)' }, found)
    end)

    it('sees through parentheses', function()
        local found = chosen [[
            ---@assert forall(function(i) return f((i)) > 0 end)
        ]]
        assert.are.same({ 'f((i))' }, found)
    end)

    it("reads a body's local as its value", function()
        local found = chosen [[
            ---@assert forall(function(i, j) local d = f(i) return g(d, j) > 0 end)
        ]]
        assert.are.same({ 'g(d, j)' }, found)
    end)

    it('leaves a call that mentions an inner bound variable to the inner quantifier', function()
        local found = chosen [[
            ---@assert forall(function(i) return forall(function(j) return implies(i <= j, f(i) <= f(j)) end) end)
            ---@assert forall(function(i) return implies(p(i), forall(function(j) return g(i, j) >= 0 end)) end)
        ]]
        -- id order (child first)
        assert.are.same({ 'f(j)', 'f(i)', 'g(i, j)', 'p(i)' }, found)
    end)

    it('reports a quantifier that no call can trigger', function()
        markers.expect_diags('triggers', SPECS .. [=[
            ---@clavius begin
            ---@assert forall(function(i) return implies(i > 0, i + i > i) end) --! E-trigger
            ---@assert forall(function(i) return f(i + 1) > 0 end) --! E-trigger
            ---@assert forall(function(i) return f((i + 1)) > 0 end) --! E-trigger
            ---@assert forall(function(i) local d = i + 1 return f(d) > 0 end) --! E-trigger
            -- arithmetic over i in one argument rules out the whole call
            ---@assert forall(function(i) return g(i, i + 1) > 0 end) --! E-trigger
            -- a comparison can't sit in a trigger
            ---@assert forall(function(i) return h(i, i > 0) > 0 end) --! E-trigger
            -- every call over i mentions j too, so only one quantifier over both can use it
            ---@assert forall(function(i) return forall(function(j) return g(i, j) >= 0 end) end) --! E-trigger
            ---@clavius end
            ]=])
    end)

    it('takes the trigger of `generalize` over a lemma by name from its `---@pre`s and `---@post`s', function()
        local text = SPECS
            .. [=[
            --[[@lemma
            ---@param i Int
            ---@param j Int
            ---@pre p(i)
            ---@post f(i) > 0
            ---@post g(i, j) > f(j)
            local function l(i, j) end
            ]]
            ---@clavius begin
            --[[@proof generalize(l) ]]
            ---@clavius end
            ]=]
        local c = driver.run_until('triggers', text, 1)
        assert.are.same({}, c.diags)
        local res = assert(c.res)
        local found = {}
        for id in ipairs(c.src.nodes) do
            for _, t in ipairs(res.generalize_lemmas[id] and assert(c.triggers).groups[id] or {}) do
                local span = c.src.spans[t]
                found[#found + 1] = text:sub(span.start, span.finish)
            end
        end
        assert.are.same({ 'g(i, j)' }, found)
    end)

    it('takes the trigger of `generalize` over a function literal from its claim alone', function()
        local found = chosen [[
            --[=[@lemma
            ---@param i Int
            local function l(i) end
            ]=]
            --[=[@proof
                generalize(function(i)
                    l(f(i))
                    assert(p(i))
                end)
            ]=]
        ]]
        assert.are.same({ 'p(i)' }, found)
    end)

    it('chooses no trigger for a quantifier over a spec function by name', function()
        local text = SPECS .. '---@clavius begin\n---@assert forall(p) and forall(function(i) return p(i) end)\n---@clavius end\n'
        local c = driver.run_until('triggers', text, 1)
        assert.are.same({}, c.diags)
        local res = assert(c.res)
        local groups = assert(c.triggers).groups
        local has_group = {}
        for id in ipairs(c.src.nodes) do
            if res.prelude[id] == 'forall' then
                has_group[#has_group + 1] = groups[id] ~= nil
            end
        end
        -- elaborate makes the named one's call its trigger
        assert.are.same({ false, true }, has_group)
    end)

    it("takes a Seq's element as a term, through the fields it is read from", function()
        local found = chosen [[
            ---@class B
            ---@field items integer[]

            ---@param t integer[]
            ---@param b B
            ---@pre forall(function(k) return implies(1 <= k and k <= #t, t[k] > 0) end)
            ---@pre forall(function(k) return b.items[k] > f(0) end)
            local function h0(t, b) end
        ]]
        assert.are.same({ 't[k]', 'b.items[k]' }, found)
    end)

    it('takes the value of a `---@mut` parameter on entry as a term, `old(t)[k]`', function()
        local found = chosen [[
            ---@param t integer[]
            ---@mut t
            ---@post forall(function(k) return implies(1 <= k and k <= #old(t), old(t)[k] >= 0) end)
            local function h0(t) end
        ]]
        assert.are.same({ 'old(t)[k]' }, found)
    end)

    it('takes a call of a `Seq` function as a term', function()
        local found = chosen [[
            ---@param t integer[]
            ---@pre forall(function(x) return Seq.count(t, x) <= #t end)
            ---@pre forall(function(i, j) return Seq.perm(Seq.push(t, i), Seq.push(t, j)) == (i == j) end)
            local function h0(t) end
        ]]
        assert.are.same({ 'Seq.count(t, x)', 'Seq.perm(Seq.push(t, i), Seq.push(t, j))' }, found)
    end)

    it('takes a call of a `Str` function as a term', function()
        local found = chosen [[
            ---@param s string
            ---@pre forall(function(i) return Str.byte(s, i) >= 0 end)
            ---@pre forall(function(i, j) return #Str.sub(s, i, j) >= 0 end)
            ---@pre forall(function(k) return Str.bytes(s)[k] >= 0 end)
            local function h0(s) end
        ]]
        assert.are.same({ 'Str.byte(s, i)', 'Str.sub(s, i, j)', 'Str.bytes(s)[k]' }, found)
    end)

    it('takes the terms that `trigger(e)` marks, together, in place of its own choice', function()
        local found = chosen [[
            ---@assert forall(function(i) return implies(p(i), trigger(q(i))) end)
            -- without the marks, g(i, j) alone would be the trigger
            ---@assert forall(function(i, j) return implies(i <= j, trigger(f(i)) <= trigger(f(j)) + g(i, j)) end)
            ---@assert forall(function(i) return trigger(f(i + 1)) > f(i) end)
            -- a mark sees through a body's locals and parentheses
            ---@assert forall(function(i) local d = f(i) return trigger(d) > 0 or trigger((p(i))) end)

            ---@class B
            ---@field items integer[]

            ---@param t integer[]
            ---@param b B
            -- and elements of Seqs, through fields: without the marks, t[i] and f(k) would be the triggers
            ---@pre forall(function(i) return implies(1 <= i and i < #t, trigger(t[i + 1]) >= t[i]) end)
            ---@pre forall(function(k) return trigger(b.items[k]) > f(k) end)
            local function h0(t, b) end
        ]]
        assert.are.same({ 'q(i)', 'f(i) f(j)', 'f(i + 1)', 'd (p(i))', 't[i + 1]', 'b.items[k]' }, found)
    end)

    it('gives a mark to the innermost quantifier around it whose bound variables it mentions', function()
        local found = chosen [[
            ---@assert forall(function(i) return forall(function(j) return implies(trigger(p(i)), g(i, j) >= 0) end) end)
            ---@assert exists(function(i) return implies(p(i), forall(function(j) return trigger(g(i, j)) >= f(j) end)) end)
        ]]
        assert.are.same({ 'g(i, j)', 'p(i)', 'g(i, j)', 'p(i)' }, found)
    end)

    it("reports a mark outside a quantifier's body, one no trigger can use, and marks that miss a variable", function()
        markers.expect_diags('triggers', SPECS .. [=[
            ---@clavius begin
            ---@assert trigger(p(1)) --! E-trigger
            ---@assert forall(function(i) return trigger(f(0)) <= f(i) end) --! E-trigger
            ---@assert forall(function(i) return trigger(i) <= f(i) end) --! E-trigger
            ---@assert forall(function(i, j) return trigger(f(i)) <= f(j) end) --! E-trigger
            -- a bad mark is the one error, though the other mark misses i
            ---@assert forall(function(i, j) return trigger(i) <= trigger(f(j)) end) --! E-trigger
            ---@clavius end
            ]=])
    end)
end)
