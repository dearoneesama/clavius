---@meta _

-- Trusted specs for the global functions that verified code may call.

---
---Converts an integer, boolean or string to a string in a human-readable format.
---
---[View documents](https://www.lua.org/manual/5.1/manual.html#pdf-tostring)
---
---@param v integer|boolean|string
---@return string
---@nodiscard
function tostring(v) end

---
---Receives any number of integers, booleans or strings and prints their values to `stdout`, converting
---each argument to a string following the same rules of `tostring`.
---
---[View documents](https://www.lua.org/manual/5.1/manual.html#pdf-print)
---
---@param ... integer|boolean|string
function print(...) end

---
---Raises an error if the value of its argument `v` is false. The error object is
---`"assertion failed!"`.
---
---[View documents](https://www.lua.org/manual/5.1/manual.html#pdf-assert)
---
---@param v boolean
function assert(v) end

---
---Raises an error if the value of its argument `v` is false, with `message` as the error object.
---
---[View documents](https://www.lua.org/manual/5.1/manual.html#pdf-assert)
---
---@param v boolean
---@param message any
---@param ... any
function assert(v, message, ...) end

---
---Terminates the last protected function called and returns `message` as the error object. Usually,
---`error` adds some information about the error position at the beginning of the message.
---
---[View documents](https://www.lua.org/manual/5.1/manual.html#pdf-error)
---
---@param message any
function error(message) end

---
---Terminates the last protected function called and returns `message` as the error object. The
---`level` argument specifies how to get the error position.
---
---[View documents](https://www.lua.org/manual/5.1/manual.html#pdf-error)
---
---@param message any
---@param level integer
function error(message, level) end
