-- LeetCode 9. Palindrome Number (Easy)
---@clavius begin

---@param x integer
---@pre -2147483648 <= x and x <= 2147483647
---@post x >= 0 or not result
---@post x == 0 or x % 10 ~= 0 or not result
---@return boolean
local function is_palindrome(x)
    if x < 0 or (x % 10 == 0 and x ~= 0) then
        return false
    end
    local n = x
    local rev = 0
    ---@invariant 0 <= n and n <= x and 0 <= rev and rev <= 10 * x + 9
    ---@decrease n
    while n > rev do
        rev = rev * 10 + n % 10
        n = math.floor(n / 10)
    end
    -- an odd number of digits leaves the middle one at the end of rev
    return n == rev or n == math.floor(rev / 10)
end

---@clavius end

assert(is_palindrome(121))
assert(not is_palindrome(-121))
assert(not is_palindrome(10))
assert(is_palindrome(0))
assert(is_palindrome(1221))
assert(not is_palindrome(123))
assert(is_palindrome(2147447412))
