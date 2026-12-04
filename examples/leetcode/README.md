# LeetCode programs for Clavius

Well-known algorithms that use integers and booleans, functions with contracts, loops, recursion,
structs, arrays without `nil`, strings without patterns, quantifiers and ghost code. None uses `nil` or
optional values, maps, floats, string patterns, multiple returns, closures, classes or module state.

Each file has three parts: a first line with the problem's name and difficulty, the code with its
annotations inside one `---@clavius begin` … `---@clavius end` region, and plain Lua tests.
`luajit FILE` runs the tests, `luajit bin/clavius verify FILE` verifies the code, and `make leetcode`
does both for every file.

| Program | Difficulty | Technique | Features | Verifies now |
|---|---|---|---|---|
| 9 Palindrome Number | Easy | palindromes | loops, `%`, `math.floor(a / b)` | yes |
| 20 Valid Parentheses | Easy | stack | strings, arrays, `---@type` | waits for structs and arrays |
| 28 Find the Index of the First Occurrence in a String | Easy | string matching | `s:sub(i, j)`, `==` on strings, a spec function over strings | yes |
| 42 Trapping Rain Water | Hard | two pointers | arrays, recursive spec functions | waits for arrays |
| 53 Maximum Subarray | Medium | maximum subarray | arrays, `forall` and `exists` | waits for arrays |
| 58 Length of Last Word | Easy | scanning from the end | `s:byte(i)`, `forall` and `exists` over bytes | yes |
| 70 Climbing Stairs | Easy | dynamic programming | spec functions, lemmas, `---@proof` | yes |
| 121 Best Time to Buy and Sell Stock | Easy | one pass | arrays | waits for arrays |
| 622 Design Circular Queue | Medium | ring buffer | a struct with `---@mut`, arrays, `old(q)` | waits for structs and arrays |
| 704 Binary Search | Easy | binary search | arrays, `forall` | waits for arrays |
| 709 To Lower Case | Easy | building a string | `..`, `string.char`, bytes of the result | yes |
| 912 Sort an Array | Medium | insertion sort | `---@mut` arrays, `Seq.perm` | waits for structs and arrays |
| 1480 Running Sum of 1d Array | Easy | prefix sums | building an array, `---@type` | waits for structs and arrays |
| 1979 Find Greatest Common Divisor of Array | Easy | GCD | recursion, arrays | waits for arrays |

206 Reverse Linked List was left out: a linked list has no integer measure for its recursion.
