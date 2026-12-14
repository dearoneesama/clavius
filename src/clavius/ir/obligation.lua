-- Obligation and assumption records. Each `Check` in the core names an obligation: what the check
-- proves and the source node it covers. Each `Assume` names an assumption: the fact's justification
-- and the source node it comes from.

--- What a check proves.
--- @alias ObligationKind
--- | 'range' # an integer result stays within ±2^53
--- | 'assert' # an `assert` call holds
--- | 'unreachable' # the code never runs, as with `error`
--- | 'pre' # a call meets one of the callee's `---@pre`s
--- | 'post' # a function's value and parameters meet one of its `---@post`s where it returns
--- | 'missing_return' # a function with a `---@return` never reaches the end of its body
--- | 'invariant_entry' # a loop's `---@invariant`, or the range of a numeric `for`'s counter, holds when the loop starts
--- | 'invariant_preserved' # a loop's invariant, or the counter's range, holds again after an iteration
--- | 'decrease' # a `---@decrease` measure decreases, on a loop's back edge or at a recursive call
--- | 'for_bound' # a numeric `for`'s limit plus its step stays within ±2^53, so the counter can pass it
--- | 'for_step' # a numeric `for`'s step is not 0
--- | 'div_zero' # the divisor of `%` or of `math.floor(a / b)` isn't 0
--- | 'mod_range' # `a - a % b` stays within ±2^53, so LuaJIT computes `a % b` exactly
--- | 'nat' # a value that ghost code passes or returns as a `Nat` is non-negative
--- | 'byte' # a byte that `string.char` takes, or a value that ghost code passes or stores as a `uint8`, is in `0..255`
--- | 'index' # the index of an element `t[i]` that exec code reads or writes is in `1..#t`, and a pop's Seq has an element
--- | 'disjoint' # two paths through Seqs that the ownership rules need apart have different indices

--- Why an assumption may be made. Nothing proves a `trusted`, `boundary` or `assumed` one, so the trust report
--- lists each. A table's shape is its class's fields, no other keys and no metatable, and no table shared
--- with another place.
---
--- Why 'precondition' is a justification for lemma not exec functions: unmarked code may call an exec
--- function, so nothing checks what it assumes on entry and that is `trusted`, but only proof code calls
--- a lemma, and every call there checks the lemma's `---@pre`s and its parameters' types.
--- @alias Justification
--- | 'type_fact' # a value of a declared type satisfies that type's predicate
--- | 'branch' # the condition of the branch being taken
--- | 'callee_post' # a verified callee's `---@post`, proved where the callee returns or, at a recursive call, by induction on the measure
--- | 'trusted' # what a trusted callee promises, or what a verified function assumes on entry about outside callers
--- | 'stdlib' # that a library function that Clavius builds in which nothing replaced
--- | 'length_bound' # that an exec Seq or string that grows is within the platform's length bound
--- | 'boundary' # the shape of a table from outside callers or a trusted callee
--- | 'assumed' # the condition of an `---@assume` line, or of an `assume` call in proof code
--- | 'invariant' # a loop invariant at the loop's head, checked on entry and after each iteration
--- | 'back_edge' # `false` at the end of an iteration that iterates again
--- | 'definition' # the axioms that define a spec function
--- | 'precondition' # a lemma's `---@pre`s and its parameters' types on entry, which every call proves, since only proof code calls it
--- | 'generalized' # a `generalize` claim for every value of its parameters, which its body or lemma proved
--- | 'witness' # that `choose`'s value satisfies its condition when some value does, which an arbitrary value can always be made to

--- @class Obligation
--- @field kind ObligationKind
--- @field node NodeId the source node it covers
--- @field clause NodeId|nil the ClvPre, ClvPost, ClvInvariant or ClvDecrease it is for
--- @field pending integer|nil the number of the pending obligation of a checking pass at `node` that it checks
--- @field places NodeId[]|nil for a `disjoint` one, the two nodes whose places may be one; it is reported at the last
--- @field frame boolean|nil whether it checks a loop's generated invariant about a Seq that the loop writes

--- @class Assumption
--- @field kind Justification
--- @field node NodeId the source node it comes from
--- @field decl NodeId|nil for a trusted one, the Function whose contract or callers it trusts

local M = {}

--- The obligation kinds as a set.
--- @type table<string, boolean>
M.OBLIGATION_KINDS = {
    range = true,
    assert = true,
    unreachable = true,
    pre = true,
    post = true,
    missing_return = true,
    invariant_entry = true,
    invariant_preserved = true,
    decrease = true,
    for_bound = true,
    for_step = true,
    div_zero = true,
    mod_range = true,
    nat = true,
    byte = true,
    index = true,
    disjoint = true,
}

--- The justifications an `Assume` may have as a set.
--- @type table<string, boolean>
M.JUSTIFICATIONS = {
    type_fact = true,
    branch = true,
    callee_post = true,
    trusted = true,
    stdlib = true,
    length_bound = true,
    boundary = true,
    assumed = true,
    invariant = true,
    back_edge = true,
    definition = true,
    precondition = true,
    witness = true,
    generalized = true,
}

return M
