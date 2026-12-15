local arena = require 'clavius.ir.arena'
local diag = require 'clavius.ir.diag'
local driver = require 'clavius.driver'
local dump = require 'clavius.sexpr.dump'
local hints = require 'clavius.report.hints'
local messages = require 'clavius.report.messages'
local profile = require 'clavius.report.profile'
local stringx = require 'pl.stringx'
local trigger_report = require 'clavius.report.triggers'

describe('report.messages', function()
    it('formats failing obligations in source order', function()
        local text = stringx.dedent [=[
            ---@clavius begin
            local x = 1
            --[[é你]] local y = x +
                1
            if y > 1 then error() end assert(y > x, 'm')
            ---@clavius end
        ]=]
        local c = driver.run_until('validate', text, 1)
        assert.are.same({}, c.diags)
        local prog = assert(c.prog)
        -- columns count code points: `é` and `日` take five bytes and two columns
        assert.are.same({
            '3:20: range: x + 1 may leave ±2^53 [O1]',
            '5:15: unreachable: this `error` may be reached [O2]',
            '5:27: assert: this assertion may fail [O3]',
        }, messages.failures({ 3, 2, 1 }, prog, c.src, c.files))
    end)

    it('quotes the condition of a failing contract clause', function()
        local text = stringx.dedent [=[
            ---@clavius
            ---@param n integer
            ---@pre n > 0
            ---@post n > 1
            local function f(n) end
            ---@clavius begin
            f(0)
            ---@clavius end
        ]=]
        local c = driver.run_until('validate', text, 1)
        assert.are.same({}, c.diags)
        local prog = assert(c.prog)
        assert.are.same({
            '5:7: post: the function may return here without satisfying its postcondition `n > 1` [O1]',
            '7:1: pre: this call may not satisfy its precondition `n > 0` [O2]',
        }, messages.failures({ 1, 2 }, prog, c.src, c.files))
    end)

    it('names the divisor and the inexact remainder, and quotes a library spec from its own file', function()
        local text = stringx.dedent [=[
            ---@clavius begin
            local z = 0
            local a = 5 % z
            ---@clavius end
            ---@clavius begin
            local b = math.floor(5 / 0)
            ---@clavius end
            ---@clavius begin
            local c = 9007199254740992 % -3
            ---@clavius end
            ---@clavius begin
            host.f(-1)
            ---@clavius end
        ]=]
        local meta = stringx.dedent [=[
            ---@meta
            ---@extern
            ---@param n integer
            ---@pre   n >= 0
            function host.f(n) end
        ]=]
        local c = driver.run_until('validate', text, 1, { { name = 'host.lua', text = meta } })
        assert.are.same({}, c.diags)
        local prog = assert(c.prog)
        local ids = {}
        for id, o in ipairs(prog.obligations) do
            if o.kind == 'div_zero' or o.kind == 'mod_range' or o.kind == 'pre' then
                ids[#ids + 1] = id
            end
        end
        assert.are.same({
            '3:11: div_zero: the divisor of `5 % z` may be 0 [O1]',
            '3:11: mod_range: `5 % z` may be computed inexactly, since the dividend minus the remainder may leave ±2^53 [O2]',
            '6:11: div_zero: the divisor of `math.floor(5 / 0)` may be 0 [O3]',
            '9:11: div_zero: the divisor of `9007199254740992 % -3` may be 0 [O4]',
            '9:11: mod_range: `9007199254740992 % -3` may be computed inexactly, since the dividend minus the remainder may leave ±2^53 [O5]',
            '12:1: pre: this call may not satisfy its precondition `n >= 0` [O6]',
        }, messages.failures(ids, prog, c.src, c.files))
    end)

    it("quotes a loop's invariant and measure, and names its counter, bound and step", function()
        local text = stringx.dedent [=[
            ---@clavius begin
            local i = 0
            ---@invariant i  >=  0
            ---@decrease 3 - i,  0
            while i < 3 do i = i + 1 end
            for k = 1, 2 do end
            for k = 1, 2, i do end
            ---@clavius end
        ]=]
        local c = driver.run_until('validate', text, 1)
        assert.are.same({}, c.diags)
        local prog = assert(c.prog)
        local kinds = {}
        for id, o in ipairs(prog.obligations) do
            if o.kind ~= 'range' then
                kinds[#kinds + 1] = id
            end
        end
        assert.are.same({
            '5:1: decrease: an iteration may start with the measure `3 - i, 0` negative, or may not decrease it [O4]',
            '5:1: invariant_entry: the loop invariant `i >= 0` may not hold when the loop starts [O1]',
            '5:1: invariant_preserved: the loop invariant `i >= 0` may not hold again after an iteration [O3]',
            "6:1: for_bound: this loop's limit plus its step may leave ±2^53 [O5]",
            "6:1: invariant_entry: the loop counter's range may not hold when the loop starts [O6]",
            "6:1: invariant_preserved: the loop counter's range may not hold again after an iteration [O7]",
            "7:1: for_bound: this loop's limit plus its step may leave ±2^53 [O9]",
            "7:1: for_step: this loop's step may be 0 [O8]",
            "7:1: invariant_entry: the loop counter's range may not hold when the loop starts [O10]",
            "7:1: invariant_preserved: the loop counter's range may not hold again after an iteration [O11]",
        }, messages.failures(kinds, prog, c.src, c.files))
    end)

    it('says that a value ghost code stores as a byte may be out of range', function()
        local text = stringx.dedent [=[
            ---@clavius begin
            ---@param s string
            local function f(s)
                ---@ghost local b = Seq.push(Str.bytes(s), 300)
            end
            ---@clavius end
        ]=]
        local c = driver.run_until('validate', text, 1)
        assert.are.same({}, c.diags)
        assert.are.same(
            { '4:48: byte: 300 may be outside 0..255 where a byte is expected [O1]' },
            messages.failures({ 1 }, assert(c.prog), c.src, c.files)
        )
    end)

    it('words a failing index of a Seq by what the element is for: a read, a write or a pop', function()
        local text = stringx.dedent [=[
            ---@clavius begin
            ---@param t integer[]
            ---@param i integer
            ---@param j integer
            ---@mut t
            local function f(t, i, j)
                t[i] = t[j]
                t[#t] = nil
            end
            ---@clavius end
        ]=]
        local c = driver.run_until('validate', text, 1)
        assert.are.same({}, c.diags)
        local prog = assert(c.prog)
        assert.are.same({
            '7:5: index: `t[i]` may write outside its array; to append, write `t[#t + 1] = v` [O2]',
            '7:12: index: `t[j]` may index outside its array [O1]',
            '8:5: index: `t[#t] = nil` may pop an empty array [O3]',
        }, messages.failures({ 1, 2, 3 }, prog, c.src, c.files))
    end)

    it("words what a loop keeps of a Seq it writes at the loop, and an `ipairs` loop's length at its Seq", function()
        local text = stringx.dedent [=[
            ---@clavius begin
            ---@class C
            ---@field v integer

            ---@param t integer[]
            ---@param cs C[]
            ---@mut cs
            local function f(t, cs)
                for k = 1, 2 do
                    cs[1].v = 0
                end
                for _, y in ipairs(t) do
                end
            end

            ---@clavius end
        ]=]
        local c = driver.run_until('validate', text, 1)
        assert.are.same({}, c.diags)
        local prog = assert(c.prog)
        local ids = {}
        for id, o in ipairs(prog.obligations) do
            if o.kind == 'invariant_entry' or o.kind == 'invariant_preserved' then
                ids[#ids + 1] = id
            end
        end
        -- formatted as if they failed, though a frame and an `ipairs` loop's length can't.
        assert.are.same({
            "9:5: invariant_entry: the loop counter's range may not hold when the loop starts [O2]",
            '9:5: invariant_entry: what the loop keeps of an array it writes may not hold when the loop starts [O3]',
            "9:5: invariant_preserved: the loop counter's range may not hold again after an iteration [O5]",
            '9:5: invariant_preserved: what the loop keeps of an array it writes may change in an iteration [O6]',
            "12:5: invariant_entry: the loop counter's range may not hold when the loop starts [O8]",
            "12:5: invariant_preserved: the loop counter's range may not hold again after an iteration [O10]",
            '12:24: invariant_entry: the length of `t` may not be what the loop starts with [O9]',
            '12:24: invariant_preserved: the length of `t` may change in an iteration [O11]',
        }, messages.failures(ids, prog, c.src, c.files))
    end)

    it("quotes the callee's measure at a call in a cycle of recursive calls", function()
        local text = stringx.dedent [=[
            local g
            ---@clavius begin
            ---@param n integer
            ---@decrease n,  1
            local function f(n) g(n) end
            ---@param n integer
            ---@decrease n - 1, 0
            function g(n) f(n) end
            ---@clavius end
        ]=]
        local c = driver.run_until('validate', text, 1)
        assert.are.same({}, c.diags)
        local prog = assert(c.prog)
        assert.are.same({
            '5:21: decrease: this call may not decrease the measure `n - 1, 0`, or the measure may be negative on entry [O1]',
            '8:15: decrease: this call may not decrease the measure `n, 1`, or the measure may be negative on entry [O2]',
        }, messages.failures({ 1, 2 }, prog, c.src, c.files))
    end)

    it('names the two places of a failing `disjoint` obligation, and sits at the later one', function()
        local text = stringx.dedent [=[
            ---@clavius begin
            ---@class P
            ---@field x integer

            ---@param t integer[]
            ---@param ps P[]
            ---@param i integer
            ---@param j integer
            ---@param k integer
            ---@mut t, ps
            ---@pre 1 <= i and i <= #t and 1 <= j and j <= #t and 1 <= k and k <= #t and i <= #ps
            local function f(t, ps, i, j, k)
                t[i], t[j], t[k] = t[j], t[k], t[i]
                local p = ps[i]
                ps[j] = { x = 0 }
                p.x = 1
            end
            ---@clavius end
        ]=]
        local c = driver.run_until('validate', text, 1)
        assert.are.same({}, c.diags)
        local prog = assert(c.prog)
        assert.are.same({
            '13:11: disjoint: `t[i]` and `t[j]` may be one place, since their indices may be equal [O4]',
            '13:17: disjoint: `t[i]` and `t[k]` may be one place, since their indices may be equal [O5]',
            '13:17: disjoint: `t[j]` and `t[k]` may be one place, since their indices may be equal [O6]',
            '15:5: disjoint: `p` and `ps[j]` may be one place, since their indices may be equal [O11]',
        }, messages.failures({ 4, 5, 6, 11 }, prog, c.src, c.files))
    end)

    it('words the position of `table.insert` and `table.remove`, and the range of `table.concat`', function()
        local text = stringx.dedent [=[
            ---@clavius begin
            ---@param ps integer[]
            ---@param t integer[]
            ---@param j integer
            ---@mut ps, t
            local function f(ps, t, j)
                table.insert(ps, j, 0)
                ps[1] = table.remove(t)
                local s = table.concat(t, '', j)
            end
            ---@clavius end
        ]=]
        local c = driver.run_until('validate', text, 1, nil, nil, true)
        assert.are.same({}, c.diags)
        local prog = assert(c.prog)
        assert.are.same({
            '7:5: index: `table.insert(ps, j, 0)` may take a position outside its array, or remove from an empty one [O1]',
            '8:13: index: `table.remove(t)` may take a position outside its array, or remove from an empty one [O2]',
            "9:15: index: `table.concat(t, '', j)` may join elements outside its array: `i` and `j` should be within ±2^31, "
                .. 'and when `i <= j`, both should be in `1..#t` [O4]',
        }, messages.failures({ 1, 2, 4 }, prog, c.src, c.files))
    end)

    it('says when a product of two variables in the failing unit is opaque', function()
        local text = stringx.dedent [=[
            ---@clavius begin
            ---@param w integer
            ---@param h integer
            ---@pre 0 <= w and w <= 10 and 0 <= h and h <= 10
            ---@post result >= 0
            ---@return integer
            local function area(w, h)
                return w * h
            end
            ---@param n integer
            ---@pre 0 <= n and n <= 10
            ---@post result > 0
            ---@return integer
            local function double(n)
                return 2 * n
            end
            ---@clavius end
        ]=]
        local c = driver.run_until('validate', text, 1)
        assert.are.same({}, c.diags)
        local prog = assert(c.prog)
        local posts = {}
        for id, o in ipairs(prog.obligations) do
            if o.kind == 'post' then
                posts[#posts + 1] = id
            end
        end
        local hint = 'the solver knows nothing about a product of two variables here; try `---@proof_by nonlinear_arith` or a lemma'
        assert.are.same({
            ('8:5: post: the function may return here without satisfying its postcondition `result >= 0`; hint: %s [O2]'):format(hint),
            '15:5: post: the function may return here without satisfying its postcondition `result > 0` [O5]',
        }, messages.failures(posts, prog, c.src, c.files))
        assert.are.same({
            '8:5: post: the function may return here without satisfying its postcondition `result >= 0` [O2]',
            '15:5: post: the function may return here without satisfying its postcondition `result > 0` [O5]',
        }, messages.failures(posts, prog, c.src, c.files, true))
    end)

    it('orders diagnostics by position, then code', function()
        local text = 'abc\ndef\n'
        local diags = {
            diag.at_span('E-banned-goto', arena.span(1, 5, 7), {}),
            diag.at_span('E-type-mismatch', arena.span(1, 2, 2), { 'int53', 'boolean' }),
            diag.at_span('E-banned-call', arena.span(1, 2, 3), { 'pcall' }),
        }
        assert.are.same({
            "1:2: E-banned-call: `pcall` can't be used in verified code",
            '1:2: E-type-mismatch: expected int53, found boolean',
            "2:1: E-banned-goto: `goto` and labels can't be used in verified code",
        }, messages.diags(diags, {}, text))
    end)

    it('points at the related nodes after the message', function()
        local d = diag.at_node('E-ownership', 1, { 'call-overlap' }, { 2, 3 })
        local spans = { arena.span(1, 1, 1), arena.span(1, 3, 3), arena.span(1, 7, 7) }
        local expected = '1:1: E-ownership: this argument shares a table with another argument of the same call, '
            .. 'and one of the two is `---@mut` (see 1:3, 2:2)'
        assert.are.equal(expected, messages.diag(d, spans, 'f(a,\nab)'))
    end)

    it('prints names from the program as they are', function()
        local d = diag.at_span('E-banned-global', arena.span(1, 1, 1), { 'call' })
        assert.are.equal("1:1: E-banned-global: the global `call` can't be used in verified code", messages.diag(d, {}, 'x'))
    end)

    it('words mode errors by their key', function()
        local d = diag.at_span('E-mode', arena.span(1, 1, 1), { 'ghost-return' })
        assert.are.equal("1:1: E-mode: ghost code in exec code can't `return`", messages.diag(d, {}, 'x'))
    end)

    it('names features in plain words', function()
        local d = diag.at_span('E-unsupported-feature', arena.span(1, 1, 1), { 'Forin' })
        local expected = '1:1: E-unsupported-feature: a generic `for` loop other than `for i, v in ipairs(t)` '
            .. "isn't supported in this version; leave this code unmarked"
        assert.are.equal(expected, messages.diag(d, {}, 'x'))
    end)

    it('places each failing obligation of a core file at its check in order', function()
        local text = table.concat({
            '(Unit u linear',
            '  []',
            '  [(Check 2 (Bool false))',
            '   (Check 1 (Bool false))])',
            '(obligation 1 :kind assert :node 0)',
            '(obligation 2 :kind unreachable :node 0)',
        }, '\n') .. '\n'
        local prog = assert(dump.read_core(text, 1))
        assert.are.same({
            '3:4: unreachable: this check may fail [O2]',
            '4:4: assert: this check may fail [O1]',
        }, messages.core_failures({ 1, 2 }, prog, text))
    end)
end)

describe('report.hints', function()
    it('finds the obligations of linear units that multiply two variables', function()
        local text = table.concat({
            -- true true
            '(Unit a linear [] [(Assign r (BinOp * (Var x) (Var y))) (Check 1 (Bool true)) (Check 2 (Bool true))])',
            -- false
            '(Unit b linear [] [(Check 3 (BinOp == (BinOp * (Int 2) (Var x)) (Var x)))])',
            -- the solver has nonlinear arithmetic here
            '(Unit c nonlinear [] [(Check 4 (BinOp == (BinOp * (Var x) (Var y)) (Var x)))])',
        }, '\n')
        local prog = assert(dump.read_core(text, 1))
        assert.are.same({ true, true, false }, hints.opaque_products(prog.core, prog.units))
    end)
end)

describe('report.profile', function()
    local text = stringx.dedent [=[
        ---@clavius begin
        --[[@spec
        ---@param i Int
        ---@return Int
        local function f(i)
            return i
        end
        ]]

        ---@param n integer
        ---@pre forall(function(i) return f(i) <= f(i + 1) end)
        local function g(n) end

        local function h()
            g(1)
        end

        ---@param p Point
        ---@param s Size
        local function k(p, s) end
        ---@clavius end
    ]=]
    -- a class in each of two `---@meta` files, whose predicate's axiom is there
    local host = stringx.dedent [=[
        ---@meta

        ---@class Point
        ---@field x integer
    ]=]
    local geo = stringx.dedent [=[
        ---@meta
        ---@class Size
        ---@field w integer
    ]=]
    local metas = { { name = 'host.lua', text = host }, { name = 'geo.lua', text = geo } }
    local c = driver.run_until('validate', text, 1, metas, 'p.lua')

    it('sums the instances of each quantifier over its lowerings and queries, most first, each in its file', function()
        local runs = {
            { node = 79, instances = 3, depth = 2 }, -- `g`'s assumed `---@pre`
            { node = 45, instances = 5, depth = 0 }, -- `f`'s axiom
            { node = 97, instances = 4, depth = 1 }, -- the `---@pre`, checked in `h`
            { node = 45, instances = 1, depth = 4 }, -- `f`'s axiom, in another query
            { node = 18, instances = 2, depth = 0 }, -- `Point`'s axiom
            { node = 33, instances = 1, depth = 0 }, -- `Size`'s axiom
        }
        assert.are.same({
            'p.lua:11:9: forall: 7 instances, depth 2',
            'p.lua:5:7: axiom: 6 instances, depth 4',
            'host.lua:3:1: axiom: 2 instances, depth 0',
            'geo.lua:2:1: axiom: 1 instance, depth 0',
        }, profile.report(c.src, assert(c.res), assert(c.prog), runs, c.files))
    end)

    it('orders equal counts by file, in the order the run reads them, then by position', function()
        local runs = {
            { node = 33, instances = 1, depth = 0 }, -- `Size`'s axiom
            { node = 18, instances = 1, depth = 0 }, -- `Point`'s axiom
            { node = 79, instances = 1, depth = 0 }, -- `g`'s assumed `---@pre`
            { node = 45, instances = 1, depth = 0 }, -- `f`'s axiom
        }
        assert.are.same({
            'p.lua:5:7: axiom: 1 instance, depth 0',
            'p.lua:11:9: forall: 1 instance, depth 0',
            'host.lua:3:1: axiom: 1 instance, depth 0',
            'geo.lua:2:1: axiom: 1 instance, depth 0',
        }, profile.report(c.src, assert(c.res), assert(c.prog), runs, c.files))
    end)

    it('places and names each quantifier of a core file by itself', function()
        local core = table.concat({
            '(FunDecl f [(VarDecl i int)] int)',
            '(Axiom (Forall [(VarDecl i int)] [(Trigger [(App f [(Var i)])])] (BinOp <= (Var i) (App f [(Var i)]))))',
            '(Unit u linear',
            '  [(VarDecl t int)]',
            '  [(Check 1 (Exists [(VarDecl k int)] [(Trigger [(App f [(Var k)])])] (BinOp >= (App f [(Var k)]) (Var t))))])',
            '(obligation 1 :kind assert :node 0)',
        }, '\n') .. '\n'
        local prog = assert(dump.read_core(core, 1))
        local runs = {
            { node = 11, instances = 2, depth = 1 }, -- the Forall
            { node = 22, instances = 3, depth = 0 }, -- the Exists
        }
        assert.are.same({
            'f.core.sexp:5:13: exists: 3 instances, depth 0',
            'f.core.sexp:2:8: forall: 2 instances, depth 1',
        }, profile.report(nil, nil, prog, runs, { { name = 'f.core.sexp', text = core, kind = 'module' } }))
    end)
end)

describe('report.triggers', function()
    it('lists each quantifier with its trigger, by file in the order the run reads them, then by position', function()
        local text = stringx.dedent [=[
            ---@clavius begin
            ---@type integer[]
            local t = { 1 }
            host.fill(t)
            host.check(t)
            ---@assert forall(function(k) return implies(1 <= k and k <= #t, t[k] >= 0) end)
            ---@clavius end
        ]=]
        local host = stringx.dedent [=[
            ---@meta
            ---@extern
            ---@param t integer[]
            ---@post forall(function(k) return implies(1 <= k and k <= #t, t[k] >= 0) end)
            function host.fill(t) end
        ]=]
        local geo = stringx.dedent [=[
            ---@meta
            ---@extern
            ---@param g integer[]
            ---@pre forall(function(k) return implies(1 <= k and k <= #g, g[k] >= 0) end)
            function host.check(g) end
        ]=]
        local metas = { { name = 'host.lua', text = host }, { name = 'geo.lua', text = geo } }
        local c = driver.run_until('triggers', text, 1, metas, 'p.lua')
        assert.are.same({}, c.diags)
        assert.are.same({
            'p.lua:6:12: forall trigger: { t[k] }',
            'host.lua:4:10: forall trigger: { t[k] }',
            'geo.lua:4:9: forall trigger: { g[k] }',
        }, trigger_report.report(c.src, assert(c.res), assert(c.triggers), c.files))
    end)
end)
