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

--- Returns the diagnostics in a compiler context as markers on the lines of `file`. One in another
--- file is on line 0, which no marker names.
--- @param c CompilerContext
--- @param file FileId
--- @return Marker[]
function M.diags(c, file)
    local out = {}
    for i, d in ipairs(c.diags) do
        local span = d.span or c.spans[d.node]
        out[i] = { line = span.file == file and line_of(c.files[file].text, span.start) or 0, name = d.code }
    end
    return sorted(out)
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
        out[i] = { line = line_of(c.files[c.file].text, c.src.spans[o.node].start), name = o.kind }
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

--- Dedents an indented Lua source, runs the stages up to `stage` on it, and checks that the diagnostics
--- are exactly those its markers name. With `is_meta`, the source is the run's one `---@meta` file, beside
--- an empty Lua file. `load_stdlib` adds the shipped specs to the run. Returns the compiler context.
--- @param stage string
--- @param source string
--- @param is_meta boolean|nil
--- @param load_stdlib boolean|nil
--- @return CompilerContext
function M.expect_diags(stage, source, is_meta, load_stdlib)
    local text = stringx.dedent(source)
    local lua, metas = text, nil
    if is_meta then
        lua, metas = '', { { name = 'meta.lua', text = text } }
    end
    local c = driver.run_until(stage, lua, 1, metas, nil, load_stdlib)
    -- the project's `---@meta` files come after the shipped specs
    luassert.are.same(M.read(text), M.diags(c, is_meta and #c.files or c.file))
    return c
end

return M
