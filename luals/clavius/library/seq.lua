---@meta

-- Declares the Seq type and the prelude's functions on Seqs.

--- A dense array of values of `T`, indexed from 1.
---@alias Seq<T> T[]

--[[@spec
--- Holds the prelude's functions on Seqs.
Seq = {}

--- Returns `s` with `v` after its last element.
---@generic T
---@param s T[]
---@param v T
---@return T[]
function Seq.push(s, v) end

--- Returns `s` with `v` at index `i`, which should be in `s`.
---@generic T
---@param s T[]
---@param i integer
---@param v T
---@return T[]
function Seq.update(s, i, v) end

--- Returns the elements of `s` from index `i` to index `j`, both included.
---@generic T
---@param s T[]
---@param i integer
---@param j integer
---@return T[]
function Seq.sub(s, i, j) end

--- Returns the elements of `a`, then those of `b`.
---@generic T
---@param a T[]
---@param b T[]
---@return T[]
function Seq.concat(a, b) end

--- Returns how many elements of `s` equal `x`.
---@generic T
---@param s T[]
---@param x T
---@return Int
function Seq.count(s, x) end

--- Holds when `b` is a reordering of `a`: each value occurs in both the same number of times.
---@generic T
---@param a T[]
---@param b T[]
---@return boolean
function Seq.perm(a, b) end

--- Returns `s` without its last element.
---@generic T
---@param s T[]
---@return T[]
function Seq.drop_last(s) end

--- Returns the last element of `s`.
---@generic T
---@param s T[]
---@return T
function Seq.last(s) end
]]
