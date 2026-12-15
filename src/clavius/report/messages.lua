-- Turns diagnostics and failing obligations into messages in source order.

local arena = require 'clavius.ir.arena'
local hints = require 'clavius.report.hints'
local support = require 'clavius.ir.support'

local M = {}

local UNSUPPORTED = "%s isn't supported in this version; leave this code unmarked"

--- Message templates by code. `PHRASES` first replaces the arguments it names, and the template is then
--- filled in with the diagnostic's arguments in order.
--- @type table<string, string>
local TEMPLATES = {
    ['E-syntax'] = '%s',
    ['E-misplaced-directive'] = '%s',
    ['E-unsupported-feature'] = UNSUPPORTED,
    ['E-unsupported-type'] = "the contents of a value of type %s aren't supported in this version; leave this code unmarked",
    ['E-unsupported-directive'] = UNSUPPORTED:format '`---@%s`',
    ['E-unsupported-call'] = UNSUPPORTED:format '`%s`',
    ['E-banned-call'] = "`%s` can't be used in verified code",
    ['E-banned-global'] = "the global `%s` can't be used in verified code",
    ['E-banned-goto'] = "`goto` and labels can't be used in verified code",
    ['E-type-mismatch'] = 'expected %s, found %s',
    ['E-mode'] = '%s',
    ['E-unassigned'] = 'some path reaches this read of `%s` without assigning it',
    ['E-format'] = "this call's format isn't valid, or has more directives than arguments after it",
    ['E-ownership'] = '%s',
    ['E-trigger'] = '%s',
    ['E-prelude-form'] = '%s',
    ['E-internal-node'] = '%s where a %s belongs',
    ['E-internal-check'] = 'Check O%s has no obligation of a known kind',
    ['E-internal-obligation'] = 'obligation O%s already has a Check',
    ['E-internal-assume'] = 'Assume A%s has no allowed justification',
    ['E-internal-assumption'] = 'assumption A%s already has an Assume',
    ['E-internal-exit'] = 'Exit %s has no enclosing Block with that label',
    ['E-internal-label'] = 'Block label %s is already used in this unit',
    ['E-internal-back-edge'] = 'Assume A%s ends the path but has statements after it',
    ['E-internal-coverage'] = '%s has no %s obligation',
}

--- The codes whose arguments are keys of `PHRASES`. The arguments of other codes are names from the
--- program and must never be read as keys.
--- @type table<string, boolean>
local KEYED = {
    ['E-syntax'] = true,
    ['E-misplaced-directive'] = true,
    ['E-unsupported-feature'] = true,
    ['E-mode'] = true,
    ['E-ownership'] = true,
    ['E-trigger'] = true,
    ['E-prelude-form'] = true,
}

--- What the keys in diagnostic arguments stand for. An argument that isn't a key, such as one of
--- luacheck's syntax errors, is used as it is.
--- @type table<string, string>
local PHRASES = {
    -- syntax that luacheck accepts and the LuaJIT 2.1 grammar rejects; recent LuaJIT releases accept some of it
    ['lua53-operator'] = "`//` and bit operators aren't supported; use the `bit` library",
    ['compound-assignment'] = "compound assignment isn't supported",
    ['local-attribute'] = 'local attributes are not LuaJIT syntax',
    ['malformed-number'] = 'malformed number',
    ['empty-statement'] = "an empty statement isn't supported",
    ['break-not-last'] = '`break` must be the last statement of its block',
    ['break-outside-loop'] = '`break` outside a loop',
    ['vararg-outside-vararg-function'] = '`...` outside a vararg function',
    ['clavius-args'] = '`---@clavius` takes `begin`, `end` or nothing',
    -- directive arguments
    ['unexpected-text'] = 'unexpected text after the directive',
    ['expected-type'] = 'expected a type',
    ['expected-name'] = 'expected a name',
    ['expected-code'] = 'expected Lua code after the tag',
    ['one-expression'] = 'expected one expression',
    ['unknown-attribute'] = 'unknown attribute',
    ['expected-positive-integer'] = 'expected a positive integer',
    ['expected-string'] = 'expected a string',
    ['expected-fun'] = 'expected a `fun(…)` type',
    ['unknown-theory'] = '`---@proof_by` takes `nonlinear_arith` or `bit_vector`',
    ['expected-('] = 'expected `(`',
    ['expected-)'] = 'expected `)`',
    ['expected-<'] = 'expected `<`',
    ['expected->'] = 'expected `>`',
    ['expected-]'] = 'expected `]`',
    ['expected-}'] = 'expected `}`',
    ['expected-:'] = 'expected `:`',
    ['expected-,'] = 'expected `,`',
    -- region markers
    ['marker-in-block'] = 'a region marker must sit between top-level statements',
    ['nested-begin'] = "regions can't nest",
    ['unpaired-end'] = '`---@clavius end` without a `begin`',
    ['unpaired-begin'] = '`---@clavius begin` without an `end`',
    -- directive placement
    ['no-function-below'] = 'this directive belongs right above a function definition',
    ['no-loop-below'] = 'this directive belongs right above a loop',
    ['no-local-below'] = 'this directive should be right above a `local` declaration',
    ['type-count'] = 'a `---@type` should name one type for each name of the `local` below it',
    ['type-ghost-line'] = "a `---@type` above a ghost line isn't supported; use the block form, `--[[@ghost ... ]]`",
    ['class-above-statement'] = 'a `---@class` and its `---@field`s should stand above no statement, with a blank line below them',
    ['class-not-top-level'] = 'a `---@class` should be between top-level statements, outside ghost code',
    ['field-without-class'] = 'a `---@field` should be right below its `---@class` or another of its `---@field`s',
    ['repeated-class'] = 'another class already has this name',
    ['repeated-field'] = 'this class already has a field of this name',
    ['repeated-mut'] = 'this parameter already has a `---@mut`',
    ['repeated-move'] = 'this parameter already has a `---@move`',
    ['frozen-unnamed'] = "`---@frozen` above a function should name a parameter or the function's value: `---@frozen p`",
    ['no-such-frozen'] = 'neither a parameter nor the return value (`result` unless named) has this name',
    ['repeated-frozen'] = 'this already has a `---@frozen`',
    ['no-such-field'] = 'no field of this class has this name',
    ['frozen-value'] = '`---@frozen` should name a place that holds a table, which it shares; an integer or boolean is copied',
    ['mut-frozen'] = 'a parameter should take one mode: `---@mut` lends the table to write, and `---@frozen` shares one nobody writes',
    ['move-frozen'] = 'a parameter should take one mode: `---@move` gives the table, and `---@frozen` shares one nobody writes',
    ['frozen-local-name'] = '`---@frozen` above a `local` should name nothing: it freezes every name that the `local` declares',
    ['mut-move'] = 'a parameter should take one mode: `---@mut` lends the table to write, and `---@move` gives it',
    ['mut-value'] = '`---@mut` should name a parameter that holds a table, which the function writes; an integer or boolean is copied',
    ['not-above-statement'] = 'a directive must sit on its own line above a statement',
    ['no-such-param'] = 'no parameter has this name',
    ['repeated-param'] = 'this parameter already has a `---@param`',
    ['return-name-clash'] = "a parameter has the name of the function's value",
    ['marked-unsafe'] = "a function can't be both `---@clavius` and `---@unsafe`",
    ['untrusted-flag'] = '`---@no_callback` and `---@may_raise` belong on an `---@unsafe` function',
    ['repeated-decrease'] = 'this loop or function already has a `---@decrease`',
    ['missing-decrease'] = 'a `while` or `repeat` loop needs a `---@decrease` above it',
    ['missing-function-decrease'] = 'a recursive function needs a `---@decrease` above it',
    ['decrease-length'] = 'the measures in a recursion cycle need the same number of expressions; pad the shorter ones with constants',
    ['unsafe-decrease'] = "an `---@unsafe` function's body is never checked, so it takes no `---@decrease`",
    -- `---@meta` files
    ['missing-extern'] = 'a function in a `---@meta` file given with `--meta` needs `---@extern` above it',
    ['marked-meta'] = 'a `---@meta` file holds only specs, so nothing in it can be marked',
    ['spec-meta'] = "`--[[@spec` blocks in a `---@meta` file aren't supported",
    ['ghost-meta'] = "ghost code can't be in a `---@meta` file, which is never verified",
    ['repeated-declaration'] = 'this function is already declared with as many parameters in a `---@meta` file of the run',
    ['library-name'] = "a host function can't have the name of a Lua global or of a library function",
    -- node kinds
    Index = 'indexing',
    Table = 'a table constructor',
    Forin = 'a generic `for` loop other than `for i, v in ipairs(t)`',
    Dots = '`...`',
    -- operators
    div = 'the `/` operator, other than in `math.floor(a / b)`,',
    pow = 'the `^` operator',
    len = 'the `#` operator',
    ['format'] = "a `string.format` call whose format isn't a string literal,",
    -- forms
    ['local-values'] = 'a `local` whose names and values differ in number',
    ['assign-values'] = 'an assignment whose targets and values differ in number',
    ['repeated-target'] = 'assigning a local, field or element twice in one assignment',
    ['call'] = 'a call of anything but `assert`, `error`, a `local function` by its name, or a function that a `---@meta` file declares',
    ['call-args'] = "a call whose arguments and the callee's parameters differ in number",
    ['method-call'] = 'a method call `x:f(…)` on anything but a string',
    ['call-in-contract'] = 'a call of anything but a spec function in a contract or a loop annotation',
    ['unmarked-callee'] = 'a call to a function that is neither `---@clavius` nor `---@unsafe`',
    ['reassigned-function'] = 'a call to a function that is assigned somewhere in the file',
    ['reassigned-alias'] = 'a call through a library alias that is assigned somewhere in the file',
    ['forward-gap'] = 'a call to a function whose `local` declaration and definition have other code between them',
    ['function-value'] = 'a function other than a top-level `local function` or `function f` after `local f`',
    ['function-name'] = "a function's name used other than to call it",
    ['return-outside-function'] = '`return` outside a function',
    ['multiple-returns'] = 'more than one return value',
    ['clause-table'] = "a table constructor with keys, a class's, in a contract, a loop annotation or a measure",
    ['write-target'] = 'an assignment to a field of anything but a local or a field of one',
    ['untyped-table'] = 'a table constructor with no class or Seq type to take from a `---@type`, a parameter, a field, a return, '
        .. "the other side of `==` or a `Seq` function's argument",
    ['computed-key'] = 'a table key other than a field name',
    ['repeated-key'] = 'a table constructor that gives a field twice',
    ['recursive-class'] = 'a class whose fields lead back to it',
    ['generic-class'] = 'a class with type parameters',
    ['class-parent'] = 'a class with parents',
    ['key-field'] = 'a `---@field` with a key type, `[K] V`',
    ['optional-field'] = 'an optional field',
    ['class-name-chars'] = 'a class name with characters other than letters, digits, `_` and `.`',
    ['field-name-chars'] = 'a field name that is no Lua name',
    ['call-value'] = '`assert`, `assume` or `error` used other than as a call statement',
    ['library-value'] = 'a library or host function used as a value',
    ['assume-args'] = '`assume` with arguments other than one condition',
    ['outer-local'] = 'a local declared outside this region',
    ['nil'] = '`nil`',
    ['truthiness'] = 'a condition or an operand of `and`, `or` or `not` that is not a boolean',
    ['loop-variable-write'] = "assigning a `for` loop's variable",
    ['ghost-outside'] = 'ghost code belongs in marked code: a region or the body of a marked function',
    ['not-top-level'] = 'a `--[[@spec` or `--[[@lemma` block belongs between top-level statements',
    ['ghost-in-ghost'] = 'this is already ghost code, so write it without the tag: `assert(e)` for `---@assert e` and `assume(e)` for `---@assume e`',
    ['proof-in-spec'] = "a spec function's body holds no proof code",
    ['ghost-overlap'] = 'ghost code must hold whole statements, apart from the exec code around it',
    ['ghost-line'] = 'a `---@ghost` line holds one `local` or assignment of ghost locals, and an `---@assert` or `---@assume` line one expression',
    ['ghost-statement'] = 'ghost state holds only `local`s and assignments of ghost locals; other ghost code goes in a `--[[@proof` block',
    ['proof-line'] = 'a `---@proof` line holds only lemma calls and `generalize`s; other proof code goes in a `--[[@proof` block',
    ['block-statement'] = 'a `--[[@spec` or `--[[@lemma` block holds only `local function`s and forward declarations of functions it defines',
    ['spec-statement'] = "a spec function's body holds only `if`, `local` and `return`",
    ['spec-missing-return'] = 'every path through a spec function should end in `return`',
    ['spec-directive'] = 'a spec function takes only `---@param`, `---@return` and `---@decrease`',
    ['lemma-directive'] = "a lemma takes a function's contract, `---@proof_by` and `---@reveal_with_fuel`, but no other directive",
    ['fuel-not-spec'] = '`---@reveal_with_fuel` names a spec function declared above',
    ['repeated-fuel'] = 'duplicate `---@reveal_with_fuel` found for this spec function',
    ['ghost-function'] = 'ghost code defines no functions; a lemma goes in a `--[[@lemma` block and a spec function in a `--[[@spec` one',
    ['ghost-after-exit'] = "ghost code can't follow `return` or `break`, which end their block",
    ['ghost-return'] = "ghost code in exec code can't `return`",
    ['ghost-break'] = "a `break` in proof code can't leave a loop outside it",
    ['ghost-name'] = "exec code can't use a ghost name, which doesn't exist at runtime",
    ['exec-write'] = "ghost code can't assign an exec local",
    ['spec-call'] = "exec code can't call a spec function; contracts, spec functions and ghost code can",
    ['assume-call'] = 'only proof code can call `assume`; elsewhere an `---@assume` line states it',
    ['lemma-call'] = 'only proof code can call a lemma in a `---@proof` line or block',
    ['ghost-exec-call'] = "ghost code can't call an exec function, which runs only at runtime",
    ['fresh-string'] = "spec and proof code can't join an integer with `..`, whose spelling no spec gives",
    ['quantifier-return'] = "every path through a quantifier's body should end in `return`",
    ['generalize-claim'] = 'a `generalize` body should end in `assert(claim)`, the fact it proves for every value of its parameters',
    ['generalize-write'] = "a `generalize` body can't assign its parameters, whose arbitrary values its claim is about, "
        .. 'or a local declared outside it, since each value of its parameters proves on its own',
    ['generalize-return'] = "a `generalize` body can't `return`: every path should reach its claim, the final `assert(claim)`",
    ['generalize-place'] = '`generalize` should be a call statement in proof code: `generalize(function(n) … assert(claim) end)`',
    ['claim-local'] = "a `generalize` claim uses this local's value in place of the local, so the local must keep its value, "
        .. 'and the value must call no lemma and be no `choose`',
    ['choose-place'] = '`choose` should be the value of a `local` of one name, or of an assignment to one, in proof code: '
        .. '`local w = choose(function(i) return p(i) end)`',
    ['quantifier-recursion'] = "a call in a quantifier's body that stays in its caller's cycle of recursive calls",
    ['prelude-value'] = '`forall`, `exists`, `implies`, `trigger`, `choose`, `generalize`, `old`, and the `Seq` and `Str` '
        .. 'functions should only be called, as in `forall(function(i) return p(i) end)`',
    ['prelude-statement'] = 'an `exists`, `implies`, `trigger`, `choose`, `Seq` or `Str` call should be used as a value: '
        .. 'as a statement it does nothing',
    ['old-place'] = '`old(p)` should be in a `---@post` or a loop invariant',
    -- ownership
    ['borrowed-write'] = 'a write through a parameter without `---@mut`, which the caller lends read-only',
    ['borrowed-store'] = 'a parameter, or a table in one, stored in a field or a local or passed to a `---@move` parameter, '
        .. 'while the caller still owns it',
    ['borrowed-return'] = 'a parameter, or a table in one, returned while the caller still owns it',
    ['param-assign'] = "a table parameter assigned another table, which would leave the caller's table as it was",
    ['mut-arg'] = 'a `---@mut` parameter should take a local, a `---@mut` parameter or a field of one, which the call writes',
    ['call-overlap'] = 'this argument shares a table with another argument of the same call, and one of the two is `---@mut`',
    ['alias-assign'] = 'an alias, a table local declared with a table at a path, should not be assigned; keep an index or a field name instead',
    ['alias-write'] = 'this replaces a table that an alias still names, which would keep the old table: '
        .. 'replace it after the alias is last used',
    ['use-after-move'] = 'this moves the table to another place, so its old place should not be used afterwards',
    ['path-move'] = 'a table taken from a field or element should be moved by an assignment that also replaces it, '
        .. 'as in `x, s.q = s.q, { … }`, or from a local that is not used afterwards, so that it stays in one place',
    ['moved-twice'] = 'a statement should move each table once, and not a table together with one inside it',
    ['moved-write'] = 'this writes a table that the same statement moves to another place',
    ['target-overlap'] = 'an assignment target should not be inside another target, which replaces the table it writes into',
    ['target-call'] = 'this call may replace the table that a target of the assignment writes into: call it in a statement of its own',
    ['frozen-write'] = 'a write to a frozen table, which may be at other places too and is never written',
    ['frozen-store'] = 'a frozen table should go only to a place that holds frozen ones: a `---@frozen` local, parameter, '
        .. 'field or function value, or one of a `---@frozen` class',
    ['frozen-arg'] = 'a `---@frozen` parameter should take a frozen table or a new one, since the callee may keep it: '
        .. 'freeze a local with `---@frozen local`',
    ['frozen-eq'] = '`==` and `~=` should not compare a frozen table, which may be at many places: compare an index or an `id` field',
    ['borrowed-eq'] = '`==` and `~=` should not compare the tables of two parameters lent read-only, '
        .. 'which a caller may pass as one table: compare an index or an `id` field instead',
    ['alias-call'] = 'this call may replace a table that an alias still names, which would keep the old table: '
        .. 'pass the alias, or call after the alias is last used',
    ['iterated-write'] = 'this replaces the table that an `ipairs` loop around it iterates, or one that holds it',
    ['iterated-call'] = 'this call may replace the table that an `ipairs` loop around it iterates, or change its length',
    ['frozen-length'] = 'this changes the length of an array that an `ipairs` loop around it iterates: '
        .. 'collect the changes, and make them after the loop',
    ['old-args'] = '`old` should take one `---@mut` parameter: `old(p)`, with its fields written `old(p).f`',
    ['forall-statement'] = 'a `forall` call should be used as a value: as a statement it does nothing, '
        .. 'and `generalize(function(n) … assert(claim) end)` proves a `forall`',
    ['quantifier-args'] = '`forall` and `exists` should take one function literal or a spec function by name, '
        .. 'whose parameters are the bound variables',
    ['quantifier-binders'] = "a quantifier's function should name its bound variables as parameters: at least one, and no `...`",
    ['implies-args'] = '`implies` should take two conditions: `implies(p, q)` says `q` holds wherever `p` does',
    ['trigger-args'] = '`trigger` should take one term: `trigger(f(i))`',
    ['seq-args-push'] = '`Seq.push` should take a Seq and an element: `Seq.push(s, v)`',
    ['seq-args-update'] = '`Seq.update` should take a Seq, an index and an element: `Seq.update(s, i, v)`',
    ['seq-args-sub'] = '`Seq.sub` should take a Seq and two indices: `Seq.sub(s, i, j)`',
    ['seq-args-concat'] = '`Seq.concat` should take two Seqs: `Seq.concat(a, b)`',
    ['seq-args-count'] = '`Seq.count` should take a Seq and an element: `Seq.count(s, x)`',
    ['seq-args-perm'] = '`Seq.perm` should take two Seqs: `Seq.perm(a, b)`',
    ['seq-args-drop_last'] = '`Seq.drop_last` should take one Seq: `Seq.drop_last(s)`',
    ['seq-args-last'] = '`Seq.last` should take one Seq: `Seq.last(s)`',
    ['string-args-len'] = '`Str.len` should take one string: `Str.len(s)`',
    ['string-args-byte'] = '`Str.byte` should take a string and an index: `Str.byte(s, i)`',
    ['string-args-sub'] = '`Str.sub` should take a string and two indices: `Str.sub(s, i, j)`',
    ['string-args-bytes'] = '`Str.bytes` should take one string: `Str.bytes(s)`',
    ['string-args-join'] = '`Str.join` should take an array of strings and a separator: `Str.join(t, sep)`',
    ['generalize-args'] = '`generalize` should take one function literal, whose body proves its claim for arbitrary values '
        .. 'of its parameters, or by name a lemma with `---@post` and no `---@return`',
    ['choose-args'] = '`choose` should take a function literal or a spec function by name, of one parameter: `choose(function(i) return p(i) end)`',
    ['trigger-outside'] = "`trigger(e)` should be in a quantifier's body, since it marks a term of that quantifier's trigger",
    ['trigger-term'] = 'a trigger term should be a spec function call or an elem `t[i]` that mentions a bound variable of a quantifier around it',
    ['trigger-cover'] = "the terms this quantifier's `trigger(e)` marks should mention every one of its bound variables",
    ['no-trigger'] = 'this quantifier has no trigger: no spec function call or elem `t[i]` in it mentions every bound variable '
        .. 'without arithmetic over it; '
        .. 'call one, or write nested quantifiers as one, `function(i, j)`',
}

--- What a failing obligation of each kind means. `%s` is the source text of its clause's condition or
--- measure, if it has one, or else of its node.
--- @type table<string, string>
local FAILURES = {
    range = '%s may leave ±2^53',
    assert = 'this assertion may fail',
    unreachable = 'this `error` may be reached',
    pre = 'this call may not satisfy its precondition `%s`',
    post = 'the function may return here without satisfying its postcondition `%s`',
    missing_return = 'the end of this function may be reached, where it returns no value',
    invariant_entry = 'the loop invariant `%s` may not hold when the loop starts',
    invariant_preserved = 'the loop invariant `%s` may not hold again after an iteration',
    decrease = 'an iteration may start with the measure `%s` negative, or may not decrease it',
    for_bound = "this loop's limit plus its step may leave ±2^53",
    for_step = "this loop's step may be 0",
    div_zero = 'the divisor of `%s` may be 0',
    mod_range = '`%s` may be computed inexactly, since the dividend minus the remainder may leave ±2^53',
    nat = '%s may be negative where a `Nat` is expected',
    byte = '%s may be outside 0..255 where a byte is expected',
    disjoint = '`%s` and `%s` may be one place, since their indices may be equal',
}

--- What a failing `index` obligation of an element `t[i]` means: a read, a plain write, or a pop
--- `t[#t] = nil`, or of a `table` call: a position, or the range `i..j` of `table.concat`.
--- @type table<string, string>
local INDEX_FAILURES = {
    read = '`%s` may index outside its array',
    write = '`%s` may write outside its array; to append, write `t[#t + 1] = v`',
    pop = '`%s = nil` may pop an empty array',
    call = '`%s` may take a position outside its array, or remove from an empty one',
    range = '`%s` may join elements outside its array: `i` and `j` should be within ±2^31, and when `i <= j`, both should be in `1..#t`',
}

--- What a failing generated invariant that the counter of a numeric `for` or an `ipairs` loop stays in
--- its range means. It has no clause. It can't fail normally.
--- @type table<string, string>
local COUNTER_FAILURES = {
    invariant_entry = "the loop counter's range may not hold when the loop starts",
    invariant_preserved = "the loop counter's range may not hold again after an iteration",
}

--- What a failing generated invariant of a loop about a Seq that it writes means: its length, its
--- elements' unwritten fields, or its elements on entry. It can't fail normally.
--- @type table<string, string>
local FRAME_FAILURES = {
    invariant_entry = 'what the loop keeps of an array it writes may not hold when the loop starts',
    invariant_preserved = 'what the loop keeps of an array it writes may change in an iteration',
}

--- What a failing generated invariant that an `ipairs` loop's Seq keeps its length means. It has no
--- clause, and sits at the Seq. It can't fail normally.
--- @type table<string, string>
local ITERATED_FAILURES = {
    invariant_entry = 'the length of `%s` may not be what the loop starts with',
    invariant_preserved = 'the length of `%s` may change in an iteration',
}

--- What a failing obligation on a call that stays in its caller's cycle of recursive calls means.
--- @type table<string, string>
local CALL_FAILURES = {
    decrease = 'this call may not decrease the measure `%s`, or the measure may be negative on entry',
}

-- what a failure adds when its unit leaves products of two variables opaque
local OPAQUE_PRODUCT = 'the solver knows nothing about a product of two variables here; try `---@proof_by nonlinear_arith` or a lemma'

--- @param text string
--- @param offset integer
--- @return string `line:col`
local function position(text, offset)
    local line, col = arena.line_col(text, arena.line_starts(text), offset)
    return ('%d:%d'):format(line, col)
end

--- Formats a diagnostic as `line:col: code: message`, with `(see line:col)` after it for its related
--- nodes.
--- @param d Diag
--- @param spans Span[] belong to the arena that the node is in
--- @param text string the file that the spans point into
--- @return string
function M.diag(d, spans, text)
    local span = d.span or spans[d.node]
    local template = assert(TEMPLATES[d.code], ('messages: no template for %s'):format(d.code))
    local args = {}
    for i, a in ipairs(d.args) do
        args[i] = KEYED[d.code] and PHRASES[a] or a
    end
    local out = ('%s: %s: %s'):format(position(text, span.start), d.code, template:format(unpack(args)))
    if #d.related > 0 then
        local at = {}
        for i, r in ipairs(d.related) do
            at[i] = position(text, spans[r].start)
        end
        out = ('%s (see %s)'):format(out, table.concat(at, ', '))
    end
    return out
end

--- Returns the node that a failing obligation is reported at: the later of a `disjoint` one's two places,
--- or the node it covers.
--- @param o Obligation
--- @return NodeId
function M.location(o)
    return o.places and o.places[2] or o.node
end

--- Formats the failing obligation `id` as `line:col: kind: message [O17]`. The clause it quotes may sit in
--- another file of the run, such as a library spec's `---@pre`. With `opaque`, the message says that the
--- solver knows nothing about a product of two variables in its unit. `stores` says which elements are
--- assignment targets, a plain write or a pop, and which calls insert into or remove from a Seq.
--- @param id integer
--- @param o Obligation
--- @param src SrcArena
--- @param files table<FileId, SourceFile>
--- @param opaque boolean|nil
--- @param stores table<NodeId, 'write'|'pop'|'call'|'range'>
--- @return string
function M.failure(id, o, src, files, opaque, stores)
    local span = src.spans[M.location(o)]
    local template = FAILURES[o.kind]
    if o.frame then
        template = FRAME_FAILURES[o.kind]
    elseif o.kind == 'index' and (src.nodes[o.node].tag == 'Index' or stores[o.node] == 'call' or stores[o.node] == 'range') then
        template = INDEX_FAILURES[stores[o.node] or 'read']
    elseif src.nodes[o.node].tag == 'Call' and CALL_FAILURES[o.kind] then
        template = CALL_FAILURES[o.kind]
    elseif o.clause == nil and COUNTER_FAILURES[o.kind] and support.LOOPS[src.nodes[o.node].tag] then
        template = COUNTER_FAILURES[o.kind]
    elseif o.clause == nil and ITERATED_FAILURES[o.kind] then
        template = ITERATED_FAILURES[o.kind]
    end
    -- a clause is quoted without its tag
    local quoted = span
    if o.clause ~= nil then
        local clause = src.nodes[o.clause]
        if clause.tag == 'ClvDecrease' then
            local first = src.spans[clause.measures[1]]
            quoted = arena.span(first.file, first.start, src.spans[clause.measures[#clause.measures]].finish)
        elseif clause.tag == 'ClvPre' or clause.tag == 'ClvPost' or clause.tag == 'ClvInvariant' then
            quoted = src.spans[clause.cond]
        end
    end
    --- @param q Span
    --- @return string
    local function quote(q)
        return (files[q.file].text:sub(q.start, q.finish):gsub('%s+', ' '))
    end
    template = assert(template, ('messages: no message for %s'):format(o.kind))
    local message
    if o.places ~= nil then
        message = template:format(quote(src.spans[o.places[1]]), quote(src.spans[o.places[2]]))
    else
        message = template:format(quote(quoted))
    end
    if opaque then
        message = ('%s; hint: %s'):format(message, OPAQUE_PRODUCT)
    end
    return ('%s: %s: %s [O%d]'):format(position(files[span.file].text, span.start), o.kind, message, id)
end

--- A message with its sort key.
--- @class SortedMessage
--- @field start integer
--- @field key string
--- @field text string

--- @param list SortedMessage[]
--- @return string[]
local function in_order(list)
    --- @param a SortedMessage
    --- @param b SortedMessage
    --- @return boolean
    local function before(a, b)
        if a.start ~= b.start then
            return a.start < b.start
        end
        return a.key < b.key
    end
    table.sort(list, before)
    local out = {}
    for i, m in ipairs(list) do
        out[i] = m.text
    end
    return out
end

--- Formats diagnostics in source order: by span start, then code.
--- @param diags Diag[]
--- @param spans Span[]
--- @param text string
--- @return string[]
function M.diags(diags, spans, text)
    local list = {}
    for i, d in ipairs(diags) do
        local span = d.span or spans[d.node]
        -- table.sort isn't stable, so the index keeps equal keys in order
        list[i] = { start = span.start, key = ('%s %08d'):format(d.code, i), text = M.diag(d, spans, text) }
    end
    return in_order(list)
end

--- Formats failing obligations in source order: by span start, then kind. Unless `nonlinear` is set, a
--- failure in a linear unit that multiplies two variables says that the product is opaque.
--- @param failed integer[] obligation ids
--- @param prog CoreProgram
--- @param src SrcArena
--- @param files table<FileId, SourceFile> every file of the run
--- @param nonlinear boolean|nil whether every unit used nonlinear arithmetic
--- @return string[]
function M.failures(failed, prog, src, files, nonlinear)
    local opaque = nonlinear and {} or hints.opaque_products(prog.core, prog.units)
    local stores = hints.stores(src)
    local list = {}
    for i, id in ipairs(failed) do
        local o = prog.obligations[id]
        local message = M.failure(id, o, src, files, opaque[id], stores)
        list[i] = { start = src.spans[M.location(o)].start, key = ('%s %08d'):format(o.kind, id), text = message }
    end
    return in_order(list)
end

--- Formats the failing obligations of a core file in order, each as `line:col: kind: this check may
--- fail [O3]` at its `Check`. A core file has no Lua source to quote.
--- @param failed integer[]
--- @param prog CoreProgram
--- @param text string the core file
--- @return string[]
function M.core_failures(failed, prog, text)
    local check = {}
    for id, n in ipairs(prog.core.nodes) do
        if n.tag == 'Check' then
            check[n.obligation] = id
        end
    end
    local list = {}
    for i, id in ipairs(failed) do
        local start = prog.core.spans[check[id]].start
        local kind = prog.obligations[id].kind
        local message = ('%s: %s: this check may fail [O%d]'):format(position(text, start), kind, id)
        list[i] = { start = start, key = ('%s %08d'):format(kind, id), text = message }
    end
    return in_order(list)
end

return M
