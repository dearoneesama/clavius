-- LeetCode 70. Climbing Stairs (Easy)
---@clavius begin

--[[@spec
---@param k Nat
---@return Nat
---@decrease k
local function fib(k)
    if k <= 1 then
        return k
    end
    return fib(k - 1) + fib(k - 2)
end

---@param k Nat
---@return Nat
---@decrease k
local function pow2(k)
    if k == 0 then
        return 1
    end
    return 2 * pow2(k - 1)
end
]]

--[[@lemma
---@reveal_with_fuel pow2, 2
---@param k Nat
---@post fib(k) <= pow2(k)
---@decrease k
local function lemma_fib_le_pow2(k)
    if k >= 2 then
        lemma_fib_le_pow2(k - 1)
        lemma_fib_le_pow2(k - 2)
    end
end

---@param k Nat
---@pre k <= 52
---@post pow2(k) <= pow2(52)
---@decrease 52 - k
local function lemma_pow2_le_52(k)
    if k < 52 then
        lemma_pow2_le_52(k + 1)
    end
end

---@reveal_with_fuel pow2, 5
---@param k Nat
---@post pow2(k + 4) == 16 * pow2(k)
local function lemma_pow2_step(k) end

-- 2^52 in thirteen steps of 2^4
---@post pow2(52) == 4503599627370496
local function lemma_pow2_52()
    lemma_pow2_step(0)
    lemma_pow2_step(4)
    lemma_pow2_step(8)
    lemma_pow2_step(12)
    lemma_pow2_step(16)
    lemma_pow2_step(20)
    lemma_pow2_step(24)
    lemma_pow2_step(28)
    lemma_pow2_step(32)
    lemma_pow2_step(36)
    lemma_pow2_step(40)
    lemma_pow2_step(44)
    lemma_pow2_step(48)
end
]]

---@param n integer
---@pre 1 <= n and n <= 50
---@post result == fib(n + 1)
---@return integer
local function climb_stairs(n)
    local a, b = 0, 1
    ---@invariant a == fib(i - 1) and b == fib(i) and 0 <= a and a <= b and b <= 4503599627370496
    for i = 1, n do
        ---@proof lemma_fib_le_pow2(i + 1)
        ---@proof lemma_pow2_le_52(i + 1)
        ---@proof lemma_pow2_52()
        a, b = b, a + b
    end
    return b
end

---@clavius end

assert(climb_stairs(1) == 1)
assert(climb_stairs(2) == 2)
assert(climb_stairs(3) == 3)
assert(climb_stairs(5) == 8)
assert(climb_stairs(50) == 20365011074)
