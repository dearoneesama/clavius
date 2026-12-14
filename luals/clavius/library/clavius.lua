---@meta

-- Declares Clavius's integer types and its prelude.

--- An integer from -2^53 to 2^53.
---@alias int53 integer

--[[@spec
--- An integer of any size.
---@alias Int integer

--- An `Int` that is at least 0.
---@alias Nat Int

--- A byte, an integer from 0 to 255.
---@alias uint8 integer

--- Holds when `p` holds for every value of its parameters, the bound variables. `p` is a function
--- literal or a spec function by name.
---@param p fun(...): boolean
---@return boolean
function forall(p) end

--- Holds when `p` holds for some value of its parameters, the bound variables. `p` is a function
--- literal or a spec function by name.
---@param p fun(...): boolean
---@return boolean
function exists(p) end

--- Holds when `q` holds wherever `p` does.
---@param p boolean
---@param q boolean
---@return boolean
function implies(p, q) end

--- Returns `e`, and marks it as a term of the trigger of the quantifier around it.
---@generic T
---@param e T
---@return T
function trigger(e) end

--- Returns, in proof code, a value for which `p` holds, when there is one. `p` is a function literal
--- or a spec function by name of one parameter.
---@generic T
---@param p fun(x: T): boolean
---@return T
function choose(p) end

--- Proves, in proof code, a `forall` over the parameters of `body`, whose claim is the `assert(claim)`
--- that ends `body`: `body` proves it for arbitrary values of them. `body` may also be a lemma by name
--- with a `---@post` and no `---@return`.
---@param body fun(...)
function generalize(body) end

--- Returns the value of the `---@mut` parameter `p` on entry, in a `---@post`.
---@generic T
---@param p T
---@return T
function old(p) end
]]
