local cli = require 'clavius.cli'
local dir = require 'pl.dir'

-- Every LeetCode program under examples/leetcode/. Each one must run on LuaJIT without an error, and Clavius must
-- verify it. A program that uses a feature this version doesn't verify yet is pending, as long as every
-- diagnostic it gets is an `E-unsupported-*` one; any other diagnostic or failed obligation fails it.

--- Runs `clavius verify` on a file.
--- @param path string
--- @return integer status
--- @return string out what it printed
local function verify(path)
    local out, err = assert(io.tmpfile()), assert(io.tmpfile())
    local status = cli.main({ 'verify', path }, out, err)
    out:seek 'set'
    err:seek 'set'
    return status, out:read '*a' .. err:read '*a'
end

--- Returns whether a diagnostic is `E-misplaced-directive` on a `---@class` or `---@field` line. A class
--- declared on its own counts as an unsupported feature until classes are supported.
--- @param path string
--- @param diag string
--- @return boolean
local function class_line(path, diag)
    local at = diag:match ':(%d+):%d+: E%-misplaced%-directive'
    if at == nil then
        return false
    end
    local n = 0
    for source in io.lines(path) do
        n = n + 1
        if n == tonumber(at) then
            return source:match '^%-%-%-@class' ~= nil or source:match '^%-%-%-@field' ~= nil
        end
    end
    return false
end

describe('leetcode', function()
    local inputs = {}
    for _, path in ipairs(dir.getallfiles('examples/leetcode', '*.lua')) do
        if not path:match '_test%.lua$' then
            inputs[#inputs + 1] = path
        end
    end
    table.sort(inputs)

    for _, input in ipairs(inputs) do
        describe(input, function()
            it('runs on LuaJIT', function()
                assert(loadfile(input))()
            end)

            it('verifies', function()
                local status, text = verify(input)
                if status == cli.EXIT_OK then
                    return
                end
                local only_unsupported = status == cli.EXIT_ERROR and text ~= ''
                for line in text:gmatch '[^\n]+' do
                    if not line:match 'E%-unsupported%-' and not class_line(input, line) then
                        only_unsupported = false
                    end
                end
                if only_unsupported then
                    pending(text:match '[^\n]+')
                    return
                end
                assert(false, 'clavius verify exited ' .. status .. ':\n' .. text)
            end)
        end)
    end
end)
