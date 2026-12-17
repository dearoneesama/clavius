# clavius

Clavius is a tool to check that LuaJIT programs are correct. One states what their code should do as LuaLS-style
comment annotations, and Clavius checks, without running the code, that it does so on every possible
execution. Clavius handles a subset of LuaJIT, and it can prove facts that LuaJIT itself never checks, such
as that integer arithmetic stays within ±2^53, where doubles hold every integer exactly.

## Usage

Clavius checks only marked code. A pair of `---@clavius begin` and `---@clavius end` marks a region, or `---@clavius` above a single `local function` marks that function. Code outside them isn't checked and may use all of Lua.

```lua
--- bucket.lua
local CAPACITY = 100
local RATE = 5

--- A rate limiter that allows bursts of CAPACITY requests and refills RATE a second.
---@clavius
---@param tokens integer
---@param elapsed integer seconds since the last refill
---@pre tokens >= 0 and tokens <= CAPACITY
---@pre elapsed >= 0 and elapsed <= 3600
---@post result >= tokens and result <= CAPACITY
---@return integer
local function refill(tokens, elapsed)
    local added = elapsed * RATE
    if added > CAPACITY then
        return CAPACITY
    end
    return tokens + added
end

return {
    refill = refill
}
```

```bash
$ clavius verify bucket.lua
bucket.lua:17:5: post: the function may return here without satisfying its postcondition `result >= tokens and result <= CAPACITY` [O4]
```

Clavius cannot prove the postcondition, implying there is a bug in the implementation. Changing `added > CAPACITY` to `tokens + added > CAPACITY` fixes it and the error disappears.

### Supported feature matrix

Clavius is being developed, so this table may change over time and may not reflect the current state accurately.

|Lua/Clavius features|Supported?|
|-|-|
|Number as safe integer|Yes|
|Booleans|Yes|
|Function contracts (`---@pre` and `---@post`)|Yes|
|`---@unsafe` functions and trust reports|Yes|
|Nil, optional types and Lua truthiness|-|
|Floats|-|
|Strings|Yes|
|Arrays|As stratified table|
|Maps|-|
|Structures|As stratified table|
|Function types|-|
|LuaLS Unions, enums and casts|-|
|LuaLS Generics|-|
|Unsupported types checked as opaque values|Yes|
|Loops with invariants (`---@invariant`) and termination measures (`---@decrease`)|Yes|
|Custom iterators|-|
|Recursion with termination measures|Yes|
|Varargs and multiple return values|-|
|Module state and closures|-|
|Standard library calls, including integer division (`math.floor(a / b)`) and modulo (`%`)|Partial|
|Host functions (`---@meta`, `---@extern`)|Yes|
|Multiple files and modules|-|
|OOP and classes|-|
|Ownership modes (`---@mut`, `---@frozen` and `---@move`)|Yes|
|Quantifiers (`forall`, `exists`, `implies`, `choose` and `generalize`) with automatic and marked (`trigger`) triggers|Yes|
|Ghost code (`---@ghost`, `---@proof`, `---@assert` and `---@assume`) |Yes|
|Ghost functions (`--[[@spec` and `--[[@lemma`)|Yes|
|Solver theories|Function and region level `---@proof_by nonlinear_arith`|
|Reporting counterexamples for failed checks|-|
|Bit operations|-|
|LuaJIT FFI|-|
|LuaJIT Complex numbers|-|
|LuaJIT 3.0 syntax backports|-|
|Coroutines|-|
|Error handling with `pcall`|-|
|Metatables beyond classes, weak tables and finalizers|-|
|Globals, `goto`, `load`, `setfenv`, `rawget`, `getmetatable`, `debug` and the like|-|

## Getting started

You need the following prerequisites:
* [LuaJIT](https://luajit.org/) 2.1
* [LuaRocks](https://luarocks.org/)
* [Boogie](https://github.com/boogie-org/boogie) as the verification backend
* [Z3](https://github.com/Z3Prover/z3) as the SMT solver used by Boogie

Clavius runs the executable named by `BOOGIE`/`boogie` from `PATH`. Boogie runs the Z3 named
by `Z3`/`z3` from `PATH`.

Then install Clavius from LuaRocks and run it:

```bash
luarocks install --dev clavius
clavius verify <program>.lua
```

### From a clone

Install the dependencies and run Clavius from the repository:

```bash
luarocks --tree lua_modules install --only-deps clavius-dev-1.rockspec
./bin/clavius verify <program>.lua
```
[This folder](./tests/e2e/verify/) contains some example programs.

### For developing

Install the development dependencies:
```bash
make dev
```

Run tests and lint:
```bash
make test # UPDATE_SNAPSHOTS=1 rewrites tests
make e2e
make lint
```

## Architecture

Clavius is a compiler that checks the source file, translates its marked code into a Boogie program
(`.bpl`), and has Boogie verify that program with the Z3 SMT solver.

```
program.lua
    │
    ▼
 parse ─────── parses annotated source code into a Clavius AST using luacheck
    │
    ▼
 interfaces ── resolves and types meta specs of library and host functions
    │
    ▼
 resolve ───── resolves symbols and declarations, and checks for unsupported code
    │
    ▼
 constexprs ── folds values of locals that are never assigned
    │
    ▼
 assignment ── checks that every path assigns a local declared without a value
    │          before reading it
    ▼
 types ─────── fill in type information for expressions and declarations
    │
    ▼
 liveness ──── finds the locals that later code may still read
    │
    ▼
 ownership ─── checks each table has one owner, aliases are valid, and tables are
    │          written only through mutable parameters
    ▼
 effects ───── finds locals and fields each loop writes, which its encoding havocs
    │
    ▼
 termination ─ finds recursion cycles, and checks that they and every applicable
    │          loops have a termination measure
    ▼
 triggers ──── picks the terms that tell the solver when to use each quantifier
    │
    ▼
 coretypes ─── declares a record for each class
    │
    ▼
 elaborate ─── converts the Clavius AST into Core IL: an intermediate
    │          representation for command (Assign, Assume, Check, Havoc, etc.)
    │          sequences and source code mappings.
    ▼
 validate ──── tries to spot inconsistencies in the Core IL
    │
    ▼
 lower ─────── converts the Core IL into a Boogie program
    │
    ▼
 Boogie ────── constructs verification conditions and find counterexamples
    │
    ▼
 report ────── failing ids back to messages
```

`clavius dump` command prints the program after any stage up to `validate`,
and `clavius lower` command prints the Boogie program for a core program.
