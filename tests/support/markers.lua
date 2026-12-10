-- Expected results written into Lua test sources as `--!` comments. Each name after `--!` is a
-- diagnostic code or an obligation kind expected on that line. A marker alone on its line is for the
-- line above. A directive is itself a comment, so that is how it gets one:
--
--   local x = y + 1 --! E-banned-global
--   ---@clavius end
--   --! E-misplaced-directive
--
-- A program that runs with the shipped specs says so on its first line: `-- with: stdlib`.

local arena = require 'clavius.ir.arena'
local driver = require 'clavius.driver'
local luassert = require 'luassert'
local messages = require 'clavius.report.messages'
local stringx = require 'pl.stringx'

--- A diagnostic code or obligation kind on a line.
--- @class Marker
--- @field line integer
--- @field name string

local M = {}

--- @param list Marker[]
--- @return Marker[]
local function sorted(list)
    --- @param a Marker
    --- @param b Marker
    --- @return boolean
    local function before(a, b)
        if a.line ~= b.line then
            return a.line < b.line
        end
        return a.name < b.name
    end
    table.sort(list, before)
    return list
end

--- @param text string
--- @param offset integer
--- @return integer
local function line_of(text, offset)
    return (arena.line_col(text, arena.line_starts(text), offset))
end

--- Returns the markers in `text` ordered by line and name.
--- @param text string
--- @return Marker[]
function M.read(text)
    local out = {}
    local line = 0
    for l in (text .. '\n'):gmatch '([^\n]*)\n' do
        line = line + 1
        local code, names = l:match '^(.-)%-%-!%s*(.-)%s*$'
        local target = (code and code:match '^%s*$') and line - 1 or line
        for name in (names or ''):gmatch '%S+' do
            out[#out + 1] = { line = target, name = name }
        end
    end
    return sorted(out)
end

--- Checks that the diagnostics in each file of a run are exactly those that the file's markers name. A
--- file with no markers, such as a shipped spec, gets none.
--- @param c CompilerContext
function M.match_diags(c)
    --- @type Marker[][]
    local want = {}
    --- @type Marker[][]
    local found = {}
    for id, f in ipairs(c.files) do
        want[id] = M.read(f.text)
        found[id] = {}
    end
    for _, d in ipairs(c.diags) do
        local span = d.span or c.spans[d.node]
        local list = found[span.file]
        list[#list + 1] = { line = line_of(c.files[span.file].text, span.start), name = d.code }
    end
    for id, list in ipairs(found) do
        found[id] = sorted(list)
    end
    luassert.are.same(want, found)
end

--- Returns failing obligations as markers.
--- @param c CompilerContext
--- @param failed integer[] obligation ids
--- @return Marker[]
function M.failures(c, failed)
    local prog = assert(c.prog)
    local out = {}
    for i, id in ipairs(failed) do
        local o = prog.obligations[id]
        out[i] = { line = line_of(c.files[c.file].text, c.src.spans[messages.location(o)].start), name = o.kind }
    end
    return sorted(out)
end

--- Returns whether a test source runs with the shipped specs, which it asks for with a first line
--- `-- with: stdlib`.
--- @param text string
--- @return boolean
function M.with_stdlib(text)
    return text:match '^%-%-%s*with: stdlib\n' ~= nil
end

--- Dedents a Lua source and an optional `---@meta` file, runs the stages up to `stage` on them, and checks
--- that the run gets to `stage` and that each file gets exactly the diagnostics its markers name.
--- `load_stdlib` adds the shipped specs to the run. Returns the compiler context.
--- @param stage string
--- @param source string
--- @param meta string|nil
--- @param load_stdlib boolean|nil
--- @return CompilerContext
function M.expect_diags(stage, source, meta, load_stdlib)
    local metas = meta and { { name = 'meta.lua', text = stringx.dedent(meta) } } or nil
    local c = driver.run_until(stage, stringx.dedent(source), 1, metas, nil, load_stdlib)
    luassert.are.equal(stage, c.stage)
    M.match_diags(c)
    return c
end

return M
