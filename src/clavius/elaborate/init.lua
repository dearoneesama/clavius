-- The elaborate pass: lowers marked code to core units with their obligations. Each verified function
-- becomes one unit, and so do the other top-level statements of each region.

local arena = require 'clavius.ir.arena'
local builder = require 'clavius.elaborate.builder'
local coretypes = require 'clavius.coretypes'
local expr = require 'clavius.elaborate.expr'
local frames = require 'clavius.elaborate.frames'
local support = require 'clavius.ir.support'
local typetab = require 'clavius.ir.typetab'

local M = {}

-- the sort of fuel: how often an axiom may unfold a spec function
local FUEL = '$Fuel'

--- Forward declarations.
local statement, lower_set, snapshot_keys

--- Checks each `---@post` of the function being built, where it returns at `origin`. A parameter in a
--- `---@post` means its value on entry.
--- @param b Builder
--- @param out NodeId[]
--- @param origin NodeId a Return, or the Function when its body ends
--- @mut b, out
local function check_posts(b, out, origin)
    local fn = assert(b.fn)
    for _, post in ipairs(fn.posts) do
        local cond = (b.src.nodes[post] --[[@as SrcClvPost]]).cond
        builder.check(b, out, 'post', expr.clause(b, cond, fn.entry), origin, post)
    end
end

--- Lowers an `if` from its arm `i` on.
--- @param b Builder
--- @param n SrcIf
--- @param i integer
--- @param out NodeId[]
--- @mut b, out
local function lower_if(b, n, i, out)
    local arm_id = n.arms[i]
    local arm = b.src.nodes[arm_id] --[[@as SrcIfArm]]
    local cond = expr.lower(b, arm.cond, out)
    local then_body, else_body = {}, {}
    statement(b, arm.body, then_body)
    if i < #n.arms then
        lower_if(b, n, i + 1, else_body)
    elseif n.else_block ~= nil then
        statement(b, n.else_block, else_body)
    end
    builder.emit(b, out, { tag = 'Branch', cond = cond, then_body = then_body, else_body = else_body }, arm_id)
end

--- Checks each `---@invariant` of a loop, with obligations of `kind` on the loop, and the generated
--- invariants about the Seqs it writes. On entry, it first keeps those Seqs' values.
--- @param b Builder
--- @param out NodeId[]
--- @param kind 'invariant_entry' | 'invariant_preserved'
--- @param id NodeId the loop
--- @mut b, out
local function check_invariants(b, out, kind, id)
    if kind == 'invariant_entry' then
        frames.enter(b, out, id)
    else
        frames.check(b, out, id)
    end
    local loop = b.src.nodes[id] --[[@as SrcWhile|SrcRepeat|SrcFornum|SrcForin]]
    for _, inv in ipairs(arena.directives(b.src, loop, 'ClvInvariant')) do
        local cond = (b.src.nodes[inv] --[[@as SrcClvInvariant]]).cond
        builder.check(b, out, kind, expr.clause(b, cond, {}), id, inv)
    end
end

--- Starts an iteration at a loop's head, which stands for every iteration. The places that the loop
--- writes, locals and fields, become arbitrary but for their types and the invariants. Returns the
--- variables that hold the values of the measure's expressions at the head, or nil when the loop has no
--- `---@decrease`.
--- @param b Builder
--- @param out NodeId[]
--- @param id NodeId the loop
--- @mut b, out
--- @return string[]|nil top
local function loop_head(b, out, id)
    local loop = b.src.nodes[id] --[[@as SrcWhile|SrcRepeat|SrcFornum|SrcForin]]
    for _, w in ipairs(b.effects.writes[id] or {}) do
        local name = builder.name_of(b, w.root)
        local ty = builder.path_type(b, w)
        if #w.steps > 0 then
            -- a field: an arbitrary value goes into it, and the rest of the local stays
            name = builder.temp(b, coretypes.sort(b.tt, ty), id)
            builder.emit(b, out, { tag = 'Havoc', target = name }, id)
            builder.assign(b, out, w, builder.add(b, { tag = 'Var', name = name }, id), id)
        else
            builder.emit(b, out, { tag = 'Havoc', target = name }, id)
        end
        -- a ghost local's Seqs have no length bound
        local exec = b.index.ghost[w.root] == 0
        local fact = builder.type_fact(b, ty, builder.add(b, { tag = 'Var', name = name }, id), id, exec)
        if fact ~= nil then
            builder.assume(b, out, 'type_fact', fact, id)
        end
    end
    frames.assume(b, out, id)
    for _, inv in ipairs(arena.directives(b.src, loop, 'ClvInvariant')) do
        local cond = (b.src.nodes[inv] --[[@as SrcClvInvariant]]).cond
        builder.assume(b, out, 'invariant', expr.clause(b, cond, {}), inv)
    end
    local d = arena.directives(b.src, loop, 'ClvDecrease')[1]
    if d == nil then
        return nil
    end
    local decrease = b.src.nodes[d] --[[@as SrcClvDecrease]]
    local top = {}
    for i, m in ipairs(decrease.measures) do
        top[i] = builder.temp(b, 'int', d)
        builder.emit(b, out, { tag = 'Assign', target = top[i], value = expr.clause(b, m, {}) }, d)
    end
    return top
end

--- Ends an iteration that iterates again: checks the invariants, and that the measure is below its
--- value at the head. The path then ends, since the head stands for the next iteration.
--- @param b Builder
--- @param out NodeId[]
--- @param id NodeId the loop
--- @param top string[]|nil the values of the measure's expressions at the head
--- @mut b, out
local function loop_back(b, out, id, top)
    check_invariants(b, out, 'invariant_preserved', id)
    if top ~= nil then
        local loop = b.src.nodes[id] --[[@as SrcWhile|SrcRepeat|SrcFornum|SrcForin]]
        local d = arena.directives(b.src, loop, 'ClvDecrease')[1]
        local decrease = b.src.nodes[d] --[[@as SrcClvDecrease]]
        -- m_top, the values at the head, and m_next, the measure lowered again here, after the body
        local before, after = {}, {}
        for i, m in ipairs(decrease.measures) do
            before[i] = builder.add(b, { tag = 'Var', name = top[i] }, d)
            after[i] = expr.clause(b, m, {})
        end
        builder.check(b, out, 'decrease', builder.decreases(b, before, after, d), id, d)
    end
    -- end the path: the head's havoc and invariants already cover the next iteration, and falling through
    -- would reach the code after the loop without testing the condition again
    builder.assume(b, out, 'back_edge', builder.add(b, { tag = 'Bool', value = false }, id), id)
end

--- Lowers a loop's body, in which `break` exits the loop's Block.
--- @param b Builder
--- @param body NodeId
--- @param label string
--- @param out NodeId[]
--- @mut b, out
local function loop_body(b, body, label, out)
    b.breaks[#b.breaks + 1] = label
    statement(b, body, out)
    b.breaks[#b.breaks] = nil
end

--- Lowers `while cond do body end`. Each iteration evaluates the condition at the head; when it holds,
--- the body runs and iterates again, and otherwise the loop exits.
--- e.g.
---
---     ---@invariant i <= n
---     ---@decrease n - i
---     while i < n do
---         i = i + 1
---     end
---
--- becomes this core, where `(int53 e)` stands for `-2^53 <= e and e <= 2^53`:
---
---     (Check 1 (BinOp <= (Var i) (Var n)))                    ; invariant_entry
---     (Block loop$1
---       [(Havoc i)                                            ; what the loop writes
---        (Assume 1 (int53 (Var i)))                           ; type_fact
---        (Assume 2 (BinOp <= (Var i) (Var n)))                ; invariant
---        (Assign $t1 (BinOp - (Var n) (Var i)))               ; the measure at the head
---        (Branch
---          (BinOp < (Var i) (Var n))
---          [(Check 2 (int53 (BinOp + (Var i) (Int 1))))       ; range
---           (Assign i (BinOp + (Var i) (Int 1)))
---           (Check 3 (BinOp <= (Var i) (Var n)))              ; invariant_preserved
---           (Check 4                                          ; decrease
---             (BinOp and (BinOp <= (Int 0) (Var $t1)) (BinOp < (BinOp - (Var n) (Var i)) (Var $t1))))
---           (Assume 3 (Bool false))]                          ; back_edge
---          [])])                                              ; `break` is `(Exit loop$1)`
--- @param b Builder
--- @param id NodeId
--- @param n SrcWhile
--- @param out NodeId[]
--- @mut b, out
local function lower_while(b, id, n, out)
    check_invariants(b, out, 'invariant_entry', id)
    local label = builder.loop_label(b)
    local inner = {}
    local top = loop_head(b, inner, id)
    local cond = expr.lower(b, n.cond, inner)
    local again = {}
    loop_body(b, n.body, label, again)
    loop_back(b, again, id, top)
    builder.emit(b, inner, { tag = 'Branch', cond = cond, then_body = again, else_body = {} }, id)
    builder.emit(b, out, { tag = 'Block', label = label, body = inner }, id)
end

--- Lowers `repeat body until cond`. The body runs from the head, and the condition, which sees the body's
--- locals, then decides between the exit and iterating again.
--- e.g.
---
---     ---@decrease n - i
---     repeat
---         local j = i + 1
---         i = j
---     until j >= n
---
--- becomes this core:
---
---     (Block loop$1
---       [(Havoc i)
---        (Assume 1 (int53 (Var i)))                           ; type_fact
---        (Assign $t1 (BinOp - (Var n) (Var i)))
---        (Check 1 (int53 (BinOp + (Var i) (Int 1))))          ; range
---        (Assign j (BinOp + (Var i) (Int 1)))
---        (Assign i (Var j))
---        (Branch
---          (BinOp >= (Var j) (Var n))
---          []
---          [(Check 2                                          ; decrease
---             (BinOp and (BinOp <= (Int 0) (Var $t1)) (BinOp < (BinOp - (Var n) (Var i)) (Var $t1))))
---           (Assume 2 (Bool false))])])                       ; back_edge
--- @param b Builder
--- @param id NodeId
--- @param n SrcRepeat
--- @param out NodeId[]
--- @mut b, out
local function lower_repeat(b, id, n, out)
    check_invariants(b, out, 'invariant_entry', id)
    local label = builder.loop_label(b)
    local inner = {}
    local top = loop_head(b, inner, id)
    loop_body(b, n.body, label, inner)
    local cond = expr.lower(b, n.cond, inner)
    local again = {}
    loop_back(b, again, id, top)
    builder.emit(b, inner, { tag = 'Branch', cond = cond, then_body = {}, else_body = again }, id)
    builder.emit(b, out, { tag = 'Block', label = label, body = inner }, id)
end

--- Evaluates a bound of a numeric `for` once: a literal stays as it is, and anything else goes into a
--- temporary, since the body may assign what it reads.
--- @param b Builder
--- @param id NodeId
--- @param out NodeId[]
--- @mut b, out
--- @return NodeId term
local function bound_once(b, id, out)
    local t = expr.lower(b, id, out)
    if b.core.nodes[t].tag == 'Int' then
        return t
    end
    local name = builder.temp(b, 'int', id)
    builder.emit(b, out, { tag = 'Assign', target = name, value = t }, id)
    return builder.add(b, { tag = 'Var', name = name }, id)
end

--- Returns `at <= limit` when the step is positive, and `at >= limit` when it is negative.
--- @param b Builder
--- @param up boolean
--- @param at NodeId
--- @param limit NodeId
--- @param origin NodeId
--- @mut b
--- @return NodeId
local function within(b, up, at, limit, origin)
    return builder.add(b, { tag = 'BinOp', op = up and '<=' or '>=', lhs = at, rhs = limit }, origin)
end

--- Returns the counter's range: `start <= i <= last` when the step is positive, and `last <= i <= start`
--- when it is negative.
--- @param b Builder
--- @param up boolean
--- @param counter NodeId
--- @param start NodeId
--- @param last NodeId
--- @param origin NodeId
--- @mut b
--- @return NodeId
local function counter_range(b, up, counter, start, last, origin)
    local lo = up and start or last -- the smaller end
    local hi = up and last or start -- the larger end
    local above = builder.add(b, { tag = 'BinOp', op = '<=', lhs = lo, rhs = counter }, origin)
    local below = builder.add(b, { tag = 'BinOp', op = '<=', lhs = counter, rhs = hi }, origin)
    return builder.add(b, { tag = 'BinOp', op = 'and', lhs = above, rhs = below }, origin)
end

--- Returns `(0 < step and when_up) or (step < 0 and when_down)`.
--- @param b Builder
--- @param step NodeId
--- @param when_up NodeId
--- @param when_down NodeId
--- @param origin NodeId
--- @mut b
--- @return NodeId
local function by_sign(b, step, when_up, when_down, origin)
    local zero = builder.add(b, { tag = 'Int', text = '0' }, origin)
    local up = builder.add(b, { tag = 'BinOp', op = '<', lhs = zero, rhs = step }, origin)
    local down = builder.add(b, { tag = 'BinOp', op = '<', lhs = step, rhs = zero }, origin)
    local first = builder.add(b, { tag = 'BinOp', op = 'and', lhs = up, rhs = when_up }, origin)
    local second = builder.add(b, { tag = 'BinOp', op = 'and', lhs = down, rhs = when_down }, origin)
    return builder.add(b, { tag = 'BinOp', op = 'or', lhs = first, rhs = second }, origin)
end

--- Lowers `for i = start, limit, step do body end`. The loop runs only when `start` is within `limit`.
--- Its counter `i` then goes from `start` to `limit + step`, which is an invariant that Clavius generates
--- and checks like the written ones. A step that is a nonzero literal fixes the direction, and the
--- counter also moves by whole steps. Any other step is read once and checked to be nonzero, and each
--- comparison splits on its sign.
--- e.g.
---
---     ---@invariant s >= 0
---     for k = n, 1, -2 do
---         s = s + k
---     end
---
--- becomes this core, where R stands for the counter's range
--- `(BinOp and (BinOp and (BinOp <= (BinOp + (Int 1) (Int -2)) (Var k)) (BinOp <= (Var k) (Var $t1)))
--- (BinOp == (BinOp mod (BinOp - (Var k) (Var $t1)) (Int 2)) (Int 0)))`:
---
---     (Assign $t1 (Var n))                                    ; the bound, read once
---     (Branch
---       (BinOp >= (Var $t1) (Int 1))
---       [(Check 1 (int53 (BinOp + (Int 1) (Int -2))))         ; for_bound
---        (Assign k (Var $t1))
---        (Check 2 R)                                          ; invariant_entry
---        (Check 3 (BinOp >= (Var s) (Int 0)))                 ; invariant_entry
---        (Block loop$1
---          [(Havoc k)
---           (Assume 1 R)                                      ; invariant
---           (Havoc s)
---           (Assume 2 (int53 (Var s)))                        ; type_fact
---           (Assume 3 (BinOp >= (Var s) (Int 0)))             ; invariant
---           (Branch
---             (BinOp >= (Var k) (Int 1))
---             [(Check 4 (int53 (BinOp + (Var s) (Var k))))    ; range
---              (Assign s (BinOp + (Var s) (Var k)))
---              (Assign k (BinOp + (Var k) (Int -2)))
---              (Check 5 R)                                    ; invariant_preserved
---              (Check 6 (BinOp >= (Var s) (Int 0)))           ; invariant_preserved
---              (Assume 4 (Bool false))]                       ; back_edge
---             [])])]
---       [])
--- @param b Builder
--- @param id NodeId
--- @param n SrcFornum
--- @param out NodeId[]
--- @mut b, out
local function lower_fornum(b, id, n, out)
    local start = bound_once(b, n.start, out)
    local limit = bound_once(b, n.limit, out)
    local literal, negative = nil, false
    if n.step ~= nil then
        literal, negative = arena.nonzero_literal(b.src, n.step)
    end
    local abs = '1' -- |step| as digits, when the step is a literal
    local step
    if n.step == nil then
        step = builder.add(b, { tag = 'Int', text = abs }, id)
    elseif literal ~= nil then
        abs = expr.int_text((b.src.nodes[literal] --[[@as SrcLiteral]]).text)
        step = builder.add(b, { tag = 'Int', text = negative and ('-' .. abs) or abs }, n.step)
    else
        step = bound_once(b, n.step, out)
        -- checked even when the loop doesn't run: LuaJIT never ends `for i = 1, 3, 0`, Lua 5.1 `for i = 3, 1, 0`
        local zero = builder.add(b, { tag = 'Int', text = '0' }, id)
        builder.check(b, out, 'for_step', builder.add(b, { tag = 'BinOp', op = '!=', lhs = step, rhs = zero }, id), id)
    end
    local i = builder.name_of(b, n.var)
    builder.var(b, i, 'int', n.var)
    local counter = builder.add(b, { tag = 'Var', name = i }, n.var)
    local last = builder.add(b, { tag = 'BinOp', op = '+', lhs = limit, rhs = step }, id)

    local guard, cond, range
    if n.step == nil or literal ~= nil then
        local up = not negative
        b.counters[id] = { start = start, step = step }
        guard = within(b, up, start, limit, id)
        cond = within(b, up, counter, limit, id)
        range = counter_range(b, up, counter, start, last, id)
        -- every integer is a whole number of steps of 1 from start
        if abs ~= '1' then
            local diff = builder.add(b, { tag = 'BinOp', op = '-', lhs = counter, rhs = start }, id) -- i - start
            local size = builder.add(b, { tag = 'Int', text = abs }, id) -- |step|
            local rem = builder.add(b, { tag = 'BinOp', op = 'mod', lhs = diff, rhs = size }, id) -- (i - start) mod |step|
            local zero = builder.add(b, { tag = 'Int', text = '0' }, id)
            local whole = builder.add(b, { tag = 'BinOp', op = '==', lhs = rem, rhs = zero }, id) -- a whole number of steps from start
            range = builder.add(b, { tag = 'BinOp', op = 'and', lhs = range, rhs = whole }, id) -- lo <= i <= hi and whole steps
        end
    else
        -- linear in either direction; whole steps of a variable size would be nonlinear
        guard = by_sign(b, step, within(b, true, start, limit, id), within(b, false, start, limit, id), id)
        cond = by_sign(b, step, within(b, true, counter, limit, id), within(b, false, counter, limit, id), id)
        local up_range = counter_range(b, true, counter, start, last, id)
        local down_range = counter_range(b, false, counter, start, last, id)
        range = by_sign(b, step, up_range, down_range, id)
    end

    local runs = {}
    -- past ±2^53, `i + step` would round back to `i` and the loop would never end; ghost code has no doubles
    if not b.ghost then
        builder.check(b, runs, 'for_bound', builder.is_int53(b, last, id), id)
    end
    builder.emit(b, runs, { tag = 'Assign', target = i, value = start }, n.var)
    builder.check(b, runs, 'invariant_entry', range, id)
    check_invariants(b, runs, 'invariant_entry', id)
    local label = builder.loop_label(b)
    local inner = {}
    builder.emit(b, inner, { tag = 'Havoc', target = i }, id) -- counter changes in every iteration
    builder.assume(b, inner, 'invariant', range, id) -- is within its range
    local top = loop_head(b, inner, id) -- the writes and invariants; top holds the measure at the head
    local again = {} -- one more iteration
    loop_body(b, n.body, label, again)
    local stepped = builder.add(b, { tag = 'BinOp', op = '+', lhs = counter, rhs = step }, id) -- i + step
    -- i is within limit here, so i + step is between i and limit + step, which `for_bound` keeps within ±2^53
    builder.emit(b, again, { tag = 'Assign', target = i, value = stepped }, id)
    builder.check(b, again, 'invariant_preserved', range, id) -- the stepped counter is within its range
    loop_back(b, again, id, top) -- check the invariants and the measure, then end the path
    -- one more iteration while i is within limit, and otherwise the exit, which falls past the Branch
    builder.emit(b, inner, { tag = 'Branch', cond = cond, then_body = again, else_body = {} }, id)
    builder.emit(b, runs, { tag = 'Block', label = label, body = inner }, id)
    -- an empty loop runs nothing and checks nothing
    builder.emit(b, out, { tag = 'Branch', cond = guard, then_body = runs, else_body = {} }, id)
end

--- Lowers `for i, v in ipairs(t) do body end`: `n = #t` is read once, and the body runs for `i` from 1
--- to `n` with `v` the element at `i`, or an alias of it for tables. The generated invariants
--- `1 <= i <= n + 1` and `#t == n` are checked like written ones. A temporary `t` gets a variable of its
--- own.
--- e.g.
---
---     for i, x in ipairs(t) do
---         s = s + x
---     end
---
--- becomes this core, where R stands for the counter's range
--- `(BinOp and (BinOp <= (Int 1) (Var i)) (BinOp <= (Var i) (BinOp + (Var $t1) (Int 1))))` and L for
--- the length's `(BinOp == (App Seq$int.len [(Var t)]) (Var $t1))`:
---
---     (Assign $t1 (App Seq$int.len [(Var t)]))                ; n, read once
---     (Check 1 (int53 (BinOp + (Var $t1) (Int 1))))           ; for_bound
---     (Branch
---       (BinOp <= (Int 1) (Var $t1))
---       [(Assign i (Int 1))
---        (Check 2 R)                                          ; invariant_entry
---        (Check 3 L)                                          ; invariant_entry
---        (Block loop$1
---          [(Havoc i)
---           (Assume 1 R)                                      ; invariant
---           (Havoc s) ...                                     ; what the loop writes
---           (Assume 3 L)                                      ; invariant
---           (Branch
---             (BinOp <= (Var i) (Var $t1))
---             [(Assign x (App Seq$int.at [(Var t) (Var i)]))
---              ... the body ...
---              (Assign i (BinOp + (Var i) (Int 1)))
---              (Check 5 R)                                    ; invariant_preserved
---              (Check 6 L)                                    ; invariant_preserved
---              (Assume 4 (Bool false))]                       ; back_edge
---             [])])]
---       [])
--- @param b Builder
--- @param id NodeId
--- @param n SrcForin
--- @param out NodeId[]
--- @mut b, out
local function lower_forin(b, id, n, out)
    local source = assert(b.res.ipairs[id])
    local ty = b.typeinfo.types[source]
    local path = b.own.iterated[id]
    local first = expr.lower(b, source, out)
    local held = nil -- the variable of a temporary Seq
    if path ~= nil then
        -- the loop keeps the table it was given, though the body may assign the locals of its indices
        snapshot_keys(b, out, path)
    else
        held = builder.temp(b, coretypes.sort(b.tt, ty), source)
        builder.emit(b, out, { tag = 'Assign', target = held, value = first }, source)
    end

    --- @return NodeId
    local function current()
        if held ~= nil then
            return builder.add(b, { tag = 'Var', name = held }, source)
        end
        return builder.read(b, assert(path), source)
    end

    --- @param text string
    --- @return NodeId
    local function int(text)
        return builder.add(b, { tag = 'Int', text = text }, id)
    end

    local size = builder.temp(b, 'int', source)
    builder.emit(
        b,
        out,
        { tag = 'Assign', target = size, value = builder.add(b, { tag = 'App', fn = coretypes.seq_fn(b.tt, ty, 'len'), args = { first } }, source) },
        source
    )
    local len = builder.add(b, { tag = 'Var', name = size }, source)
    local last = builder.add(b, { tag = 'BinOp', op = '+', lhs = len, rhs = int '1' }, id)
    if not b.ghost then
        builder.check(b, out, 'for_bound', builder.is_int53(b, last, id), id)
    end

    local i = builder.name_of(b, n.names[1])
    builder.var(b, i, 'int', n.names[1])
    local counter = builder.add(b, { tag = 'Var', name = i }, n.names[1])
    -- an element alias's index, as a snapshot is
    b.key_terms[n.names[1]] = counter
    b.snapped[n.names[1]] = true
    b.counters[id] = { start = int '1', step = int '1' }
    local above = builder.add(b, { tag = 'BinOp', op = '<=', lhs = int '1', rhs = counter }, id)
    local below = builder.add(b, { tag = 'BinOp', op = '<=', lhs = counter, rhs = last }, id)
    local range = builder.add(b, { tag = 'BinOp', op = 'and', lhs = above, rhs = below }, id)

    --- @return NodeId
    local function same_length()
        local now = builder.add(b, { tag = 'App', fn = coretypes.seq_fn(b.tt, ty, 'len'), args = { current() } }, source)
        return builder.add(b, { tag = 'BinOp', op = '==', lhs = now, rhs = len }, source)
    end

    local runs = {}
    builder.emit(b, runs, { tag = 'Assign', target = i, value = int '1' }, n.names[1])
    builder.check(b, runs, 'invariant_entry', range, id)
    builder.check(b, runs, 'invariant_entry', same_length(), source)
    check_invariants(b, runs, 'invariant_entry', id)

    local label = builder.loop_label(b)
    local inner = {}
    builder.emit(b, inner, { tag = 'Havoc', target = i }, id)
    builder.assume(b, inner, 'invariant', range, id)
    local top = loop_head(b, inner, id)
    builder.assume(b, inner, 'invariant', same_length(), source)

    local again = {}
    local v = n.names[2]
    if v ~= nil and b.own.aliases[v] == nil then
        local name = builder.name_of(b, v)
        builder.var(b, name, coretypes.sort(b.tt, b.typeinfo.types[v]), v)
        local element = builder.add(b, { tag = 'App', fn = coretypes.seq_fn(b.tt, ty, 'at'), args = { current(), counter } }, v)
        builder.emit(b, again, { tag = 'Assign', target = name, value = element }, v)
    end
    loop_body(b, n.body, label, again)
    local stepped = builder.add(b, { tag = 'BinOp', op = '+', lhs = counter, rhs = int '1' }, id)
    builder.emit(b, again, { tag = 'Assign', target = i, value = stepped }, id)
    builder.check(b, again, 'invariant_preserved', range, id)
    builder.check(b, again, 'invariant_preserved', same_length(), source)
    loop_back(b, again, id, top)

    local cond = builder.add(b, { tag = 'BinOp', op = '<=', lhs = counter, rhs = len }, id)
    builder.emit(b, inner, { tag = 'Branch', cond = cond, then_body = again, else_body = {} }, id)
    builder.emit(b, runs, { tag = 'Block', label = label, body = inner }, id)
    -- an empty Seq runs nothing and checks nothing
    local guard = builder.add(b, { tag = 'BinOp', op = '<=', lhs = int '1', rhs = len }, id)
    builder.emit(b, out, { tag = 'Branch', cond = guard, then_body = runs, else_body = {} }, id)
end

--- Lowers `generalize` over a function literal: its parameters are havoc'd, so that its body runs for arbitrary values of
--- them, and its claim checked at its end. The code after it then knows the claim for every value.
--- @param b Builder
--- @param id NodeId the Call
--- @param out NodeId[]
--- @mut b, out
local function generalize_body(b, id, out)
    local n = b.src.nodes[id] --[[@as SrcCall]]
    local fn = b.src.nodes[n.args[1]] --[[@as SrcFunction]]
    for _, p in ipairs(fn.params) do
        local name = builder.name_of(b, p)
        builder.var(b, name, coretypes.sort(b.tt, b.typeinfo.types[p]), p)
        builder.emit(b, out, { tag = 'Havoc', target = name }, p)
    end
    local block = b.src.nodes[fn.body] --[[@as SrcBlock]]
    for i = 1, #block.statements - 1 do
        statement(b, block.statements[i], out)
    end
    local claim = expr.lower(b, b.res.generalize_claims[id], out)
    builder.check(b, out, 'assert', claim, block.statements[#block.statements])
    -- sound because nothing constrained the parameters in the check above
    builder.assume(b, out, 'generalized', expr.quantifier(b, id), id)
end

--- Lowers `generalize` over a lemma by name, `generalize(lemma)`: the code after it knows the lemma's `---@post`s
--- for every value of its parameters that has their types and meets its `---@pre`s. The lemma's unit
--- proves exactly that, so nothing is checked here.
--- @param b Builder
--- @param id NodeId the Call
--- @param out NodeId[]
--- @mut b, out
local function generalize_lemma(b, id, out)
    local fn = b.src.nodes[b.res.generalize_lemmas[id]] --[[@as SrcFunction]]
    local vars = {}
    for i, p in ipairs(fn.params) do
        vars[i] = builder.add(b, { tag = 'VarDecl', name = builder.name_of(b, p), sort = coretypes.sort(b.tt, b.typeinfo.types[p]) }, p)
    end
    local body = nil
    for _, d in ipairs(arena.directives(b.src, fn, 'ClvPost')) do
        local post = expr.clause(b, (b.src.nodes[d] --[[@as SrcClvPost]]).cond, {})
        body = body and builder.add(b, { tag = 'BinOp', op = 'and', lhs = body, rhs = post }, d) or post
    end
    -- resolve accepts only a lemma with a `---@post`
    body = assert(body)
    local pres = arena.directives(b.src, fn, 'ClvPre')
    for i = #pres, 1, -1 do
        local pre = expr.clause(b, (b.src.nodes[pres[i]] --[[@as SrcClvPre]]).cond, {})
        body = builder.add(b, { tag = 'BinOp', op = '=>', lhs = pre, rhs = body }, pres[i])
    end
    for i = #fn.params, 1, -1 do
        local p = fn.params[i]
        local value = builder.add(b, { tag = 'Var', name = builder.name_of(b, p) }, p)
        local fact = builder.type_fact(b, b.typeinfo.types[p], value, p, false)
        if fact ~= nil then
            body = builder.add(b, { tag = 'BinOp', op = '=>', lhs = fact, rhs = body }, p)
        end
    end
    local terms = {}
    for i, t in ipairs(b.triggers.groups[id]) do
        terms[i] = expr.clause(b, t, {})
    end
    local triggers = { builder.add(b, { tag = 'Trigger', terms = terms }, id) }
    local forall = builder.add(b, { tag = 'Forall', vars = vars, triggers = triggers, body = body }, id)
    builder.assume(b, out, 'generalized', forall, id)
end

--- Lowers a statement and adds its core statements to `out`.
--- @param b Builder
--- @param id NodeId
--- @param out NodeId[]
--- @mut b, out
--- @decrease id
function statement(b, id, out)
    local n = b.src.nodes[id]
    local declares = n.tag == 'ClvSpec' or n.tag == 'ClvLemma' or n.tag == 'ClvClass' or M.forward(b.res, n)
    if b.res.defined[id] ~= nil or declares then -- luacheck: ignore 542
        -- a function definition is a unit of its own, a forward declaration declares only functions, and a
        -- class only a type
    elseif n.tag == 'ClvProof' or n.tag == 'ClvGhost' or n.tag == 'ClvAssert' or n.tag == 'ClvAssume' then
        local ghost = b.ghost
        b.ghost = true
        if n.tag == 'ClvProof' or n.tag == 'ClvGhost' then
            for _, s in ipairs(n.statements) do
                statement(b, s, out)
            end
        elseif n.tag == 'ClvAssert' then
            builder.check(b, out, 'assert', expr.lower(b, n.cond, out), id)
        else -- 'ClvAssume'
            builder.assume(b, out, 'assumed', expr.lower(b, n.cond, out), id)
        end
        b.ghost = ghost
    elseif (n.tag == 'Local' or n.tag == 'Set') and b.res.prelude[n.values[1]] == 'choose' then
        expr.choose(b, id, out)
    elseif n.tag == 'Local' then
        --- @type table<integer, NodeId>
        local terms = {}
        for i, v in ipairs(n.values) do
            local alias = b.own.aliases[n.names[i]]
            local t = expr.settle(b, n.values, i, expr.lower(b, v, out), out)
            if alias == nil then
                terms[i] = t
                if b.ghost then
                    builder.narrow(b, out, b.typeinfo.types[n.names[i]], b.typeinfo.types[v], terms[i], v)
                end
            else
                snapshot_keys(b, out, alias)
            end
        end
        -- the names are fresh, so the values can't refer to them. one without a value is read only
        -- after an assignment, which resolve checks
        for i, name in ipairs(n.names) do
            if b.own.aliases[name] == nil then
                builder.var(b, builder.name_of(b, name), coretypes.sort(b.tt, b.typeinfo.types[name]), name)
            end
            if terms[i] ~= nil then
                builder.emit(b, out, { tag = 'Assign', target = builder.name_of(b, name), value = terms[i] }, id)
            end
        end
    elseif n.tag == 'Set' then
        lower_set(b, id, n, out)
    elseif n.tag == 'Block' then
        for _, s in ipairs(n.statements) do
            statement(b, s, out)
        end
    elseif n.tag == 'If' then
        lower_if(b, n, 1, out)
    elseif n.tag == 'While' then
        lower_while(b, id, n, out)
    elseif n.tag == 'Repeat' then
        lower_repeat(b, id, n, out)
    elseif n.tag == 'Fornum' then
        lower_fornum(b, id, n, out)
    elseif n.tag == 'Forin' then
        lower_forin(b, id, n, out)
    elseif n.tag == 'Break' then
        builder.emit(b, out, { tag = 'Exit', label = assert(b.breaks[#b.breaks]) }, id)
    elseif n.tag == 'Call' and b.res.generalize_claims[id] ~= nil then
        generalize_body(b, id, out)
    elseif n.tag == 'Call' and b.res.generalize_lemmas[id] ~= nil then
        generalize_lemma(b, id, out)
    elseif n.tag == 'Call' and b.typeinfo.ops[id] ~= nil and b.typeinfo.ops[id].op == 'call' then
        expr.call(b, id, out)
    elseif n.tag == 'Call' and b.res.table_calls[id] ~= nil then
        expr.table_call(b, id, out)
    elseif n.tag == 'Call' and b.res.prints[id] then
        expr.print_call(b, id, out)
    elseif n.tag == 'Call' then
        local callee = b.src.nodes[n.func] --[[@as SrcId]]
        if callee.name == 'assert' then
            local cond = expr.settle(b, n.args, 1, expr.lower(b, n.args[1], out), out)
            -- the message and the arguments after it, for their checks
            for i = 2, #n.args do
                expr.lower(b, n.args[i], out)
            end
            builder.check(b, out, 'assert', cond, id)
        elseif callee.name == 'assume' then
            builder.assume(b, out, 'assumed', expr.lower(b, n.args[1], out), id)
        else
            -- `error` must be unreachable, after its arguments' checks
            for _, a in ipairs(n.args) do
                expr.lower(b, a, out)
            end
            builder.check(b, out, 'unreachable', builder.add(b, { tag = 'Bool', value = false }, id), id)
        end
    elseif n.tag == 'Return' then
        local fn = assert(b.fn)
        local v = n.values[1]
        if v ~= nil then
            local value = expr.lower(b, v, out)
            builder.narrow(b, out, b.typeinfo.types[fn.result], b.typeinfo.types[v], value, v)
            -- a spec function's unit only checks its body, and the axioms say what it returns
            if fn.kind ~= 'spec' then
                builder.emit(b, out, { tag = 'Assign', target = builder.name_of(b, assert(fn.result)), value = value }, id)
            end
        end
        check_posts(b, out, id)
        builder.emit(b, out, { tag = 'Exit', label = 'body' }, id)
    else
        error(('elaborate: unhandled statement %s'):format(n.tag))
    end
end

--- Keeps the indices of an alias's path as they are now: each key that no snapshot holds yet goes into
--- a temporary. The alias reads its path wherever it is used, and that path names no call.
--- @param b Builder
--- @param out NodeId[]
--- @param alias FieldPath
--- @mut b, out
function snapshot_keys(b, out, alias)
    for _, step in ipairs(alias.steps) do
        local key = b.key_terms[step]
        if type(step) ~= 'string' and not b.snapped[step] then
            local name = builder.temp(b, 'int', step)
            builder.emit(b, out, { tag = 'Assign', target = name, value = assert(key, 'elaborate: an index with no term') }, step)
            b.key_terms[step] = builder.add(b, { tag = 'Var', name = name }, step)
            b.snapped[step] = true
        end
    end
end

--- Returns the Index node of a target whose key is `key`: the target itself, or one inside it.
--- @param b Builder
--- @param t NodeId
--- @param key NodeId
--- @return NodeId
local function step_index(b, t, key)
    local id = t
    local n = b.src.nodes[id]
    while n.tag == 'Index' do
        if n.key == key then
            return id
        end
        id = n.obj
        n = b.src.nodes[id]
    end
    return t
end

--- Stores `value` at the target `t` of the assignment `id`. A plain write to a Seq's element first checks
--- in exec code that its index is in the Seq. A push `t[#t + 1] = v` appends `v` and, in exec code,
--- assumes the platform's bound on the new length; a pop `t[#t] = nil` checks that the Seq has an element
--- and drops the last one. Only an assignment of one target is a push or a pop.
--- @param b Builder
--- @param out NodeId[]
--- @param id NodeId the Set
--- @param t NodeId
--- @param v NodeId the value's node
--- @param value NodeId|nil its term, nil for a pop
--- @mut b, out
local function store(b, out, id, t, v, value)
    local n = b.src.nodes[id] --[[@as SrcSet]]
    local path = assert(b.own.paths[t])
    -- an index on the way to the place is read, so it must be in its Seq; an alias's is checked already
    for i = 1, #path.steps - 1 do
        local step = path.steps[i]
        if type(step) ~= 'string' and not b.ghost and not b.snapped[step] then
            local up = { root = path.root, steps = { unpack(path.steps, 1, i - 1) } }
            expr.check_index(b, out, builder.path_type(b, up), builder.read(b, up, t), assert(b.key_terms[step]), step_index(b, t, step))
        end
    end
    local last = path.steps[#path.steps]
    if last == nil or type(last) == 'string' then
        -- a field's value goes into the local that holds it
        builder.assign(b, out, path, assert(value), id)
        return
    end

    local container = { root = path.root, steps = { unpack(path.steps, 1, #path.steps - 1) } }
    local ty = builder.path_type(b, container)
    local seq = builder.read(b, container, t)
    local idiom = #n.targets == 1 and support.seq_idiom(b.src, t, v) or nil
    if idiom == 'push' then
        local pushed = builder.add(b, { tag = 'App', fn = coretypes.seq_fn(b.tt, ty, 'push'), args = { seq, assert(value) } }, t)
        if not b.ghost then
            -- keeps every exec Seq within `$wf`'s bound, which types `#t` as `int53` and lets `#t + 1` pass
            -- its range check. LuaJIT raises an error before a table grows that long, so a run that gets
            -- past the push has a shorter Seq. a ghost push never runs, so it gets no bound
            builder.assume_bound(b, out, ty, pushed, t)
        end
        builder.assign(b, out, container, pushed, id)
        return
    elseif idiom == 'pop' then
        local len = builder.add(b, { tag = 'App', fn = coretypes.seq_fn(b.tt, ty, 'len'), args = { seq } }, t)
        if not b.ghost then
            expr.check_index(b, out, ty, seq, len, t)
        end
        local one = builder.add(b, { tag = 'Int', text = '1' }, t)
        local shorter = builder.add(b, { tag = 'BinOp', op = '-', lhs = len, rhs = one }, t)
        local popped = builder.add(b, { tag = 'App', fn = coretypes.seq_fn(b.tt, ty, 'sub'), args = { seq, one, shorter } }, t)
        builder.assign(b, out, container, popped, id)
        return
    elseif not b.ghost then
        expr.check_index(b, out, ty, seq, assert(b.key_terms[last]), t)
    end
    builder.assign(b, out, path, assert(value), id)
end

--- Lowers an assignment. Lua fixes the key of each target's index before it evaluates the values.
--- @param b Builder
--- @param id NodeId
--- @param n SrcSet
--- @param out NodeId[]
--- @mut b, out
function lower_set(b, id, n, out)
    -- the keys, then the values, in the order Lua evaluates them
    local order = {}
    for _, t in ipairs(n.targets) do
        for _, step in ipairs(assert(b.own.paths[t]).steps) do
            -- an alias's key keeps its snapshot, and an `ipairs` loop's counter its variable
            if type(step) ~= 'string' and not b.snapped[step] then
                order[#order + 1] = step
            end
        end
    end
    local key_count = #order
    for _, v in ipairs(n.values) do
        order[#order + 1] = v
    end
    for i = 1, key_count do
        b.key_terms[order[i]] = expr.settle(b, order, i, expr.lower(b, order[i], out), out)
    end

    --- @type table<integer, NodeId>
    local terms = {}
    --- @type table<NodeId, NodeId>
    local values = {}
    for i, v in ipairs(n.values) do
        local vn = b.src.nodes[v]
        -- a pop's `nil` is not a value
        if not (vn.tag == 'Literal' and vn.kind == 'nil') then
            terms[i] = expr.settle(b, order, key_count + i, expr.lower(b, v, out), out)
            values[v] = terms[i]
            if b.ghost then
                builder.narrow(b, out, b.typeinfo.types[n.targets[i]], b.typeinfo.types[v], terms[i], v)
            end
        end
    end
    -- the places that must be apart, now that every key and value is known
    expr.disjoint(b, out, id, values)
    if #n.targets == 1 then
        store(b, out, id, n.targets[1], n.values[1], terms[1])
        return
    end
    -- every value is evaluated before the first assignment
    local temps = {}
    for i, v in ipairs(n.values) do
        temps[i] = builder.temp(b, coretypes.sort(b.tt, b.typeinfo.types[v]), v)
        builder.emit(b, out, { tag = 'Assign', target = temps[i], value = terms[i] }, v)
    end
    -- the targets are distinct and none is inside another, so the order of the stores is free
    for i, t in ipairs(n.targets) do
        store(b, out, id, t, n.values[i], builder.add(b, { tag = 'Var', name = temps[i] }, t))
    end
end

--- Returns how often a unit may unfold each spec function that the `---@reveal_with_fuel`s of `nodes`
--- name: its region and perhaps its function, whose own directive wins.
--- @param b Builder
--- @param nodes (SrcClvRegion|SrcFunction)[] outermost first
--- @return table<NodeId, integer>
local function unit_fuel(b, nodes)
    local fuel = {}
    for _, n in ipairs(nodes) do
        for _, d in ipairs(arena.directives(b.src, n, 'ClvRevealWithFuel')) do
            fuel[b.res.fuel[d]] = (b.src.nodes[d] --[[@as SrcClvRevealWithFuel]]).fuel
        end
    end
    return fuel
end

--- Lowers a verified function, lemma or spec function to a unit named like its Binder. Its body runs in a
--- Block labeled `body`, which `return` exits.
---
--- An exec function's callers are trusted to pass well-typed arguments that meet its `---@pre`s, since
--- some may be outside verification; verified ones check the `---@pre`s. Only proof code calls a lemma,
--- and it checks both. A spec function's unit checks its body without the definitions of its cycle. A
--- unit is nonlinear when its function or the region it is in is `---@proof_by nonlinear_arith`.
--- @param b Builder
--- @param binder NodeId the Binder that the function's definition defines
--- @mut b
--- @return NodeId unit
local function function_unit(b, binder)
    local fn_id = b.res.functions[binder]
    local fn = b.src.nodes[fn_id] --[[@as SrcFunction]]
    local kind = b.res.kinds[fn_id]
    local region = b.index.region[fn_id]
    local around = region ~= 0 and {
        b.src.nodes[region] --[[@as SrcClvRegion]],
        fn,
    } or { fn }
    builder.start_unit(b)
    b.fuel = unit_fuel(b, around)
    local body = {}
    builder.definitions(b, body, kind == 'spec' and fn_id or nil, fn_id)
    --- @type Justification
    local entry_kind = 'precondition'
    if kind == 'exec' then
        entry_kind = 'trusted'
    elseif kind == 'spec' then
        -- its axioms cover only arguments of its parameters' types
        entry_kind = 'type_fact'
    end
    local decl = kind == 'exec' and fn_id or nil
    for _, p in ipairs(fn.params) do
        local ty = b.typeinfo.types[p]
        builder.var(b, builder.name_of(b, p), coretypes.sort(b.tt, ty), p)
        local value = builder.add(b, { tag = 'Var', name = builder.name_of(b, p) }, p)
        local fact = builder.type_fact(b, ty, value, p, kind == 'exec')
        if kind == 'exec' and typetab.is_table(b.tt, ty) then
            -- what a table from outside verification is: a tree of its class's fields, and nothing else
            builder.assume(b, body, 'boundary', fact or builder.add(b, { tag = 'Bool', value = true }, p), p, decl)
        elseif fact ~= nil then
            builder.assume(b, body, entry_kind, fact, p, decl)
        end
    end
    local result = arena.directives(b.src, fn, 'ClvReturn')[1]
    if result ~= nil and kind ~= 'spec' then
        builder.var(b, builder.name_of(b, result), coretypes.sort(b.tt, b.typeinfo.types[result]), result)
    end
    --- @type table<NodeId, NodeId>
    local entry = {}
    -- `old(p)` is the value of a `---@mut` parameter on entry
    --- @type table<NodeId, NodeId>
    local olds = {}
    for _, p in ipairs(fn.params) do
        if b.res.assigned[p] or b.res.mut[p] or b.res.move[p] then
            local t = builder.temp(b, coretypes.sort(b.tt, b.typeinfo.types[p]), p)
            local value = builder.add(b, { tag = 'Var', name = builder.name_of(b, p) }, p)
            builder.emit(b, body, { tag = 'Assign', target = t, value = value }, p)
            local snapshot = builder.add(b, { tag = 'Var', name = t }, p)
            if b.res.assigned[p] or b.res.move[p] then
                -- only scalar param is allowed to be assigned, so record entry value
                -- a move param does not have postcond, so does not have old()
                entry[p] = snapshot
            else -- it is mut table
                olds[p] = snapshot
            end
        end
    end
    b.olds = olds
    for _, pre in ipairs(arena.directives(b.src, fn, 'ClvPre')) do
        local cond = (b.src.nodes[pre] --[[@as SrcClvPre]]).cond
        builder.assume(b, body, entry_kind, expr.clause(b, cond, {}), pre, decl)
    end
    b.fn = { id = fn_id, kind = kind, result = result, posts = arena.directives(b.src, fn, 'ClvPost'), entry = entry }
    b.ghost = kind ~= 'exec'
    local inner = {}
    statement(b, fn.body, inner)
    -- checks after control has reached end; every path through a spec function returns, which resolve checks already
    if result ~= nil and kind ~= 'spec' then
        -- Lua would return nothing here. don't let it happen in verified code
        builder.check(b, inner, 'missing_return', builder.add(b, { tag = 'Bool', value = false }, fn_id), fn_id)
    elseif kind ~= 'spec' then
        -- add post conds for the implicit return
        check_posts(b, inner, fn_id)
    end
    b.fn, b.ghost, b.fuel, b.olds = nil, false, {}, {}
    builder.emit(b, body, { tag = 'Block', label = 'body', body = inner }, fn_id)
    local nonlinear = false
    for _, n in ipairs(around) do
        nonlinear = nonlinear or arena.has_directive(b.src, n, 'ClvProofBy')
    end
    local arith = nonlinear and 'nonlinear' or 'linear'
    return builder.add(b, { tag = 'Unit', name = builder.name_of(b, binder), arith = arith, vars = b.vars, body = body }, fn_id)
end

--- Returns whether a statement is a `local` without values that only declares functions defined below
--- it.
--- @param res Resolution
--- @param n SrcNode
--- @return boolean
function M.forward(res, n)
    return n.tag == 'Local' and #n.values == 0 and res.functions[n.names[1]] ~= nil
end

--- Returns whether a top-level function definition is verified: marked `---@clavius`, or in a region and
--- not `---@unsafe`.
--- @param b Builder
--- @param binder NodeId the Binder that it defines
--- @param in_region boolean
--- @return boolean
local function is_verified(b, binder, in_region)
    local fn = b.src.nodes[b.res.functions[binder]] --[[@as SrcFunction]]
    if arena.has_directive(b.src, fn, 'ClvMarker') then
        return true
    end
    return in_region and not arena.has_directive(b.src, fn, 'ClvUnsafe')
end

--- Declares the sort of fuel and its two functions: `$zero`, and `$succ`, which adds one unfolding.
--- @param b Builder
--- @param origin NodeId
--- @mut b
local function declare_fuel(b, origin)
    local fuel = builder.add(b, { tag = 'VarDecl', name = '$fuel', sort = FUEL }, origin)
    b.decls[#b.decls + 1] = builder.add(b, { tag = 'SortDecl', name = FUEL }, origin)
    b.decls[#b.decls + 1] = builder.add(b, { tag = 'FunDecl', name = '$zero', params = {}, sort = FUEL }, origin)
    b.decls[#b.decls + 1] = builder.add(b, { tag = 'FunDecl', name = '$succ', params = { fuel }, sort = FUEL }, origin)
end

--- Returns the variables that an axiom about a spec function binds, its fuel when it is recursive and
--- its parameters, and the term for each parameter.
--- @param b Builder
--- @param spec BuilderSpec
--- @mut b
--- @return NodeId[] vars
--- @return NodeId[] params
local function bound(b, spec)
    local fn = b.src.nodes[spec.id] --[[@as SrcFunction]]
    local vars = {}
    if spec.recursive then
        vars[1] = builder.add(b, { tag = 'VarDecl', name = '$fuel', sort = FUEL }, spec.id)
    end
    local params = {}
    for _, p in ipairs(fn.params) do
        local name = builder.name_of(b, p)
        vars[#vars + 1] = builder.add(b, { tag = 'VarDecl', name = name, sort = coretypes.sort(b.tt, b.typeinfo.types[p]) }, p)
        params[#params + 1] = builder.add(b, { tag = 'Var', name = name }, p)
    end
    return vars, params
end

--- Returns a spec function's FunDecl applied to `params`, after `fuel` when it is recursive.
--- @param b Builder
--- @param spec BuilderSpec
--- @param fuel NodeId|nil
--- @param params NodeId[]
--- @mut b
--- @return NodeId
local function apply(b, spec, fuel, params)
    local args = { fuel }
    for _, p in ipairs(params) do
        args[#args + 1] = p
    end
    return builder.add(b, { tag = 'App', fn = spec.name, args = args }, spec.id)
end

--- Adds the axiom `guard => (forall vars :: {trigger} body)` about a spec function, or `guard => body`
--- when it binds no variables.
--- @param b Builder
--- @param spec BuilderSpec
--- @param vars NodeId[]
--- @param trigger NodeId
--- @param body NodeId
--- @mut b
local function axiom(b, spec, vars, trigger, body)
    local fact = body
    if #vars > 0 then
        local triggers = { builder.add(b, { tag = 'Trigger', terms = { trigger } }, spec.id) }
        fact = builder.add(b, { tag = 'Forall', vars = vars, triggers = triggers, body = body }, spec.id)
    end
    local guard = builder.add(b, { tag = 'App', fn = spec.guard, args = {} }, spec.id)
    local cond = builder.add(b, { tag = 'BinOp', op = '=>', lhs = guard, rhs = fact }, spec.id)
    b.decls[#b.decls + 1] = builder.add(b, { tag = 'Axiom', cond = cond }, spec.id)
end

--- Declares a spec function: a FunDecl of its parameters, after the fuel when it is recursive, and a
--- constant that guards its axioms.
--- @param b Builder
--- @param binder NodeId
--- @mut b
local function declare_spec(b, binder)
    local fn_id = b.res.functions[binder]
    local fn = b.src.nodes[fn_id] --[[@as SrcFunction]]
    local name = b.res.names[binder]
    --- @type BuilderSpec
    local spec = { id = fn_id, name = name, guard = ('$ok$%s'):format(name), recursive = b.termination.cycle[fn_id] ~= nil }
    local vars = bound(b, spec)
    local result = arena.directives(b.src, fn, 'ClvReturn')[1]
    local sort = coretypes.sort(b.tt, b.typeinfo.types[result])
    -- spec's declaration
    b.decls[#b.decls + 1] = builder.add(b, { tag = 'FunDecl', name = name, params = vars, sort = sort }, fn_id)
    -- it's guard constant
    b.decls[#b.decls + 1] = builder.add(b, { tag = 'FunDecl', name = spec.guard, params = {}, sort = 'bool' }, fn_id)
    b.specs[#b.specs + 1] = spec
    b.spec_of[fn_id] = spec
end

--- Adds the axioms that define a spec function. For a recursive one, one more unit of fuel unfolds it
--- once, and its value is then its body's; calls in its cycle in the body take the smaller fuel, so
--- unfolding stops, and it has the same value at every fuel. Any other one unfolds wherever it is used.
--- @param b Builder
--- @param spec BuilderSpec
--- @mut b
local function define_spec(b, spec)
    local fn = b.src.nodes[spec.id] --[[@as SrcFunction]]
    -- layer axiom: f(succ(fuel), x) == f(fuel, x)
    if spec.recursive then
        local vars, params = bound(b, spec)
        local fuel = builder.add(b, { tag = 'Var', name = '$fuel' }, spec.id)
        local more = apply(b, spec, builder.add(b, { tag = 'App', fn = '$succ', args = { fuel } }, spec.id), params)
        axiom(b, spec, vars, more, builder.add(b, { tag = 'BinOp', op = '==', lhs = more, rhs = apply(b, spec, fuel, params) }, spec.id))
    end

    -- definition axiom: f(succ(fuel), x) == body, whose calls in the cycle take fuel, or f(x) == body
    local vars, params = bound(b, spec)
    local succ = nil
    if spec.recursive then
        succ = builder.add(b, { tag = 'App', fn = '$succ', args = { builder.add(b, { tag = 'Var', name = '$fuel' }, spec.id) } }, spec.id)
    end
    local more = apply(b, spec, succ, params)
    b.axiom = { fn = spec.id, fuel = '$fuel' }
    local body = b.src.nodes[fn.body] --[[@as SrcBlock]]
    local value = expr.spec_term(b, { statements = body.statements, index = 1, next = nil })
    b.axiom = nil
    local defined = builder.add(b, { tag = 'BinOp', op = '==', lhs = more, rhs = value }, spec.id)
    -- only for arguments of the parameters' types
    for i = #fn.params, 1, -1 do
        local fact = builder.type_fact(b, b.typeinfo.types[fn.params[i]], params[i], fn.params[i], false)
        if fact ~= nil then
            defined = builder.add(b, { tag = 'BinOp', op = '=>', lhs = fact, rhs = defined }, spec.id)
        end
    end
    axiom(b, spec, vars, more, defined)

    -- type-fact axiom: f(fuel, x) has the result's type
    local result = arena.directives(b.src, fn, 'ClvReturn')[1]
    local fact_vars, fact_params = bound(b, spec)
    local fuel = spec.recursive and builder.add(b, { tag = 'Var', name = '$fuel' }, spec.id) or nil
    local value_at = apply(b, spec, fuel, fact_params)
    local fact = builder.type_fact(b, b.typeinfo.types[result], value_at, result, false)
    if fact ~= nil then
        axiom(b, spec, fact_vars, value_at, fact)
    end
end

--- Returns the ClvSpec and ClvLemma blocks of a file in source order: at the top level and in regions.
--- @param src SrcArena
--- @param root NodeId
--- @return (SrcClvSpec|SrcClvLemma)[]
local function blocks(src, root)
    local out = {}
    local top = src.nodes[root] --[[@as SrcBlock]]
    for _, id in ipairs(top.statements) do
        local n = src.nodes[id]
        local inner = n.tag == 'ClvRegion' and n.statements or { id }
        for _, s in ipairs(inner) do
            local sn = src.nodes[s]
            if sn.tag == 'ClvSpec' or sn.tag == 'ClvLemma' then
                out[#out + 1] = sn
            end
        end
    end
    return out
end

--- Adds to `units` the units of what a top-level statement defines: a verified function, or the functions
--- of a `--[[@spec` or `--[[@lemma` block. Returns whether it is such a definition.
--- @param b Builder
--- @param id NodeId the statement
--- @param in_region boolean
--- @param units NodeId[]
--- @mut b, units
--- @return boolean
local function definition_units(b, id, in_region, units)
    local n = b.src.nodes[id]
    local binder = b.res.defined[id]
    if binder ~= nil and is_verified(b, binder, in_region) then
        units[#units + 1] = function_unit(b, binder)
        return true
    elseif n.tag == 'ClvSpec' or n.tag == 'ClvLemma' then
        for _, s in ipairs(n.statements) do
            if b.res.defined[s] ~= nil then
                units[#units + 1] = function_unit(b, b.res.defined[s])
            end
        end
        return true
    end
    return false
end

--- Lowers the marked code of a typed file in source order. Each verified function's, lemma's and spec
--- function's unit is named like its Binder, and the units of the regions' other statements `main$1`,
--- `main$2` and so on. The declarations come first: those of the run's types, then the Funs and axioms of
--- the spec functions.
--- @param src SrcArena
--- @param root NodeId
--- @param index NodeIndex
--- @param res Resolution
--- @param consts Constexprs
--- @param typeinfo TypeInfo
--- @param tt TypeTab
--- @param own Ownership
--- @param effects Effects
--- @param termination Termination
--- @param triggers Triggers
--- @param core CoreArena the run's core arena, with the declarations of its types
--- @param declared NodeId[] those declarations, which come first
--- @mut core
--- @return CoreProgram
function M.run(src, root, index, res, consts, typeinfo, tt, own, effects, termination, triggers, core, declared)
    local b = builder.new(src, index, res, consts, typeinfo, tt, own, effects, termination, triggers, core, declared)
    local fueled = false
    for _, block in ipairs(blocks(src, root)) do
        for _, s in ipairs(block.tag == 'ClvSpec' and block.statements or {}) do
            local binder = res.defined[s]
            if binder ~= nil then
                if not fueled and termination.cycle[res.functions[binder]] ~= nil then
                    declare_fuel(b, s)
                    fueled = true
                end
                declare_spec(b, binder)
            end
        end
    end
    for _, spec in ipairs(b.specs) do
        define_spec(b, spec)
    end
    local units = {}
    local regions = 0
    local top = src.nodes[root] --[[@as SrcBlock]]
    for _, id in ipairs(top.statements) do
        local n = src.nodes[id]
        if n.tag == 'ClvRegion' then
            local others = {}
            for _, s in ipairs(n.statements) do
                local sn = src.nodes[s]
                local defined = definition_units(b, s, true, units)
                -- an unverified function, a forward declaration and a class lower to nothing
                if not defined and res.defined[s] == nil and not M.forward(res, sn) and sn.tag ~= 'ClvClass' then
                    others[#others + 1] = s
                end
            end
            if #others > 0 then
                builder.start_unit(b)
                b.fuel = unit_fuel(b, {
                    n --[[@as SrcClvRegion]],
                })
                local body = {}
                builder.definitions(b, body, nil, id)
                for _, s in ipairs(others) do
                    statement(b, s, body)
                end
                b.fuel = {}
                regions = regions + 1
                local arith = arena.has_directive(src, n --[[@as SrcClvRegion]], 'ClvProofBy') and 'nonlinear' or 'linear'
                local unit = { tag = 'Unit', name = ('main$%d'):format(regions), arith = arith, vars = b.vars, body = body }
                units[#units + 1] = builder.add(b, unit, id)
            end
        else
            definition_units(b, id, false, units)
        end
    end
    return { core = b.core, decls = b.decls, units = units, obligations = b.obligations, assumptions = b.assumptions }
end

return M
