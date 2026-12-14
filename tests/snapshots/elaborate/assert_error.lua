-- `assert` checks its condition, after its message's own checks. `error` must be unreachable.
---@clavius begin
local x = 1
assert(x == 1)
assert(x + 1 == 2, 'message')
assert(x == 1, x * 2, x - 2)
if x > 1 then
    error('message', 2)
elseif x > 2 then
    error(x - 1)
end
error()
---@clavius end
