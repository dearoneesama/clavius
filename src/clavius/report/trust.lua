-- The trust report: what a run assumed rather than proved, with where each assumption comes from. For
-- example:
--
--   Trust report: prog.lua
--
--     @unsafe functions
--       bump      prog.lua:8
--       load      prog.lua:10  tables
--
--     @extern functions
--       host.log  game.meta.lua:12  @no_callback
--
--     callers outside verification
--       inc       prog.lua:15
--       move      prog.lua:22  tables
--
--     assumptions
--       n > 0     prog.lua:30
--
--     stdlib specs (clavius dev)
--       math.min  clavius/meta/math.lua:14
--
--     stdlib unchanged
--       nothing outside verification replaces a library function
--
--     tables
--       the tables that the functions marked `tables` take from callers outside verification, or return
--       or write when they are trusted, hold their classes' fields and no other keys, have no metatable,
--       and share no table with another place. A trusted function writes only the tables it takes as
--       `---@mut` or `---@move`, and keeps only those it takes as `---@move`
--
--     arrays
--       a `T[]` among those tables holds a `T` at each index in `1..#t` and nothing else
--
--     length bound
--       an array that exec code holds has at most 2^53 - 1 elements
-- means:
--
-- - `bump`, defined on line 8, is `---@unsafe`. Its body isn't verified, yet verified code that calls it
--   relies on its `---@post`s and its value's type.
-- - `host.log` is a host function that a `---@meta` file declares. Verified code relies on its contract
--   and its flags.
-- - `load` is passed a table, returns one or writes one it takes as `---@mut`. Verified code that calls
--   it relies on that table having the shape of its class, and on `load` writing no other table and
--   keeping none, as the last section says.
-- - `inc` is verified, assuming its parameters' types and its `---@pre`s on entry. A verified caller
--   proves those at each call, but a caller in unmarked code doesn't, so they are trusted to hold there.
-- - `move` takes a table, which a caller in unmarked code is trusted to pass in the shape of its
--   class: its fields and nothing else, no metatable, and no table in two places.
-- - The `---@assume n > 0` on line 30 is a fact that nothing proves.
-- - `math.min`'s shipped spec is trusted, as written by the Clavius version named.
-- - Verified code that calls a library function, `math.floor(a / b)` included, relies on nothing outside
--   verification replacing it, as `math.min = f` would.
-- - The arrays among those tables have no gaps, and those that exec code holds fit the length bound.

local arena = require 'clavius.ir.arena'
local clavius = require 'clavius'
local hints = require 'clavius.report.hints'
local support = require 'clavius.ir.support'

local M = {}

--- A function in the report, with where it is defined and the flags it is trusted for, or an
--- assumption's condition.
--- @class TrustEntry
--- @field name string
--- @field file string
--- @field line integer
--- @field flags string

--- Adds a section to `out`: a blank line, its heading indented by 2, and an entry per line indented by
--- 4, with the names padded to `width` so the locations line up.
--- @param out string[]
--- @param heading string
--- @param entries TrustEntry[]
--- @param width integer
--- @mut out
local function section(out, heading, entries, width)
    if #entries == 0 then
        return
    end
    out[#out + 1] = ''
    out[#out + 1] = ('  %s'):format(heading)
    for _, e in ipairs(entries) do
        local line = ('    %s%s  %s:%d'):format(e.name, (' '):rep(width - #e.name), e.file, e.line)
        if e.flags ~= '' then
            line = ('%s  %s'):format(line, e.flags)
        end
        out[#out + 1] = line
    end
end

--- Returns the name that a trusted Function is called by: the name of the local that a `local function f`
--- or, after `local f`, a `function f` defines, or the name that a `---@meta` file declares it under, such
--- as `math.min`.
--- @param src SrcArena
--- @param index NodeIndex
--- @param id NodeId
--- @return string
local function name_of(src, index, id)
    local def = src.nodes[index.parent[id]]
    if def.tag == 'LocalFunction' then
        return (src.nodes[def.binder] --[[@as SrcBinder]]).name
    end
    -- `function f(…) end` after `local f`, or `function a.b(…) end` in a `---@meta` file
    local set = def --[[@as SrcSet]]
    local _, path = support.global_path(src, set.targets[1])
    return assert(path)
end

--- Returns the trust report of a run as lines, or no lines when it trusted nothing. The trusted
--- assumptions name their Functions: a trusted one, whose contract its callers rely on, or a verified
--- one, whose callers outside verification are trusted to meet its boundary assumptions.
--- assumed ones are `---@assume` lines and `assume` calls, each listed by its condition.
--- @param prog CoreProgram
--- @param src SrcArena
--- @param index NodeIndex
--- @param typeinfo TypeInfo
--- @param tt TypeTab
--- @param files table<FileId, SourceFile> every file of the run
--- @param main FileId the Lua file that was verified
--- @return string[]
function M.report(prog, src, index, typeinfo, tt, files, main)
    local seen, fns, assumes = {}, {}, {}
    -- a library function that Clavius builds in relies on the library's, as a stdlib spec does
    local builtin = false
    -- the functions whose tables cross the boundary
    local tables = {}
    -- whether arrays cross it, and whether exec code grows one
    local crossing, grown = false, false
    for _, a in ipairs(prog.assumptions) do
        if a.kind == 'trusted' and a.decl ~= nil and not seen[a.decl] then
            seen[a.decl] = true
            fns[#fns + 1] = a.decl
        elseif a.kind == 'boundary' then
            local decl = assert(a.decl)
            tables[decl] = true
            crossing = crossing or hints.holds_arrays(src, typeinfo, tt, decl)
            if not seen[decl] then
                seen[decl] = true
                fns[#fns + 1] = decl
            end
        elseif a.kind == 'assumed' and not seen[a.node] then
            seen[a.node] = true
            assumes[#assumes + 1] = a.node
        elseif a.kind == 'stdlib' then
            builtin = true
        elseif a.kind == 'length_bound' then
            grown = true
        end
    end
    if #fns == 0 and #assumes == 0 and not builtin and not grown then
        return {}
    end

    arena.sort_by_start(src, fns)
    arena.sort_by_start(src, assumes)
    local starts = {}
    --- @type TrustEntry[]
    local unsafe = {}
    --- @type TrustEntry[]
    local externs = {}
    --- @type TrustEntry[]
    local callers = {}
    --- @type TrustEntry[]
    local stdlib = {}
    -- the longest name, so the locations line up across the sections
    local width = 0
    for _, id in ipairs(fns) do
        local def_span = src.spans[index.parent[id]]
        local f = files[def_span.file]
        starts[def_span.file] = starts[def_span.file] or arena.line_starts(f.text)
        local fn = src.nodes[id] --[[@as SrcFunction]]
        local flags = {}
        for _, d in ipairs(fn.directives) do
            local tag = src.nodes[d].tag
            if support.TRUST_FLAGS[tag] then
                flags[#flags + 1] = '@' .. support.DIRECTIVE_TAGS[tag]
            end
        end
        if tables[id] then
            flags[#flags + 1] = 'tables'
        end
        local entry = {
            name = name_of(src, index, id),
            file = f.name,
            line = (arena.line_col(f.text, starts[def_span.file], def_span.start)),
            flags = table.concat(flags, ' '),
        }
        if f.kind == 'stdlib' then
            stdlib[#stdlib + 1] = entry
        elseif f.kind == 'extern' then
            externs[#externs + 1] = entry
        elseif arena.has_directive(src, fn, 'ClvUnsafe') then
            unsafe[#unsafe + 1] = entry
        else
            callers[#callers + 1] = entry
        end
        width = math.max(width, #entry.name)
    end
    --- @type TrustEntry[]
    local assumed = {}
    for _, id in ipairs(assumes) do
        -- an `---@assume` line, or an `assume` call in proof code
        local n = src.nodes[id] --[[@as SrcClvAssume|SrcCall]]
        local span = src.spans[id]
        local f = files[span.file]
        starts[span.file] = starts[span.file] or arena.line_starts(f.text)
        local cond = src.spans[n.tag == 'Call' and n.args[1] or n.cond]
        local name = (f.text:sub(cond.start, cond.finish):gsub('%s+', ' '))
        local line = (arena.line_col(f.text, starts[span.file], span.start))
        assumed[#assumed + 1] = { name = name, file = f.name, line = line, flags = '' }
        width = math.max(width, #name)
    end
    local out = { ('Trust report: %s'):format(files[main].name) }
    section(out, '@unsafe functions', unsafe, width)
    section(out, '@extern functions', externs, width)
    section(out, 'callers outside verification', callers, width)
    section(out, 'assumptions', assumed, width)
    section(out, ('stdlib specs (clavius %s)'):format(clavius.VERSION), stdlib, width)
    if #stdlib > 0 or builtin then
        out[#out + 1] = ''
        out[#out + 1] = '  stdlib unchanged'
        out[#out + 1] = '    nothing outside verification replaces a library function'
    end
    if next(tables) ~= nil then
        out[#out + 1] = ''
        out[#out + 1] = '  tables'
        out[#out + 1] = '    the tables that the functions marked `tables` take from callers outside verification, or return'
        out[#out + 1] = "    or write when they are trusted, hold their classes' fields and no other keys, have no metatable,"
        out[#out + 1] = '    and share no table with another place. A trusted function writes only the tables it takes as'
        out[#out + 1] = '    `---@mut` or `---@move`, and keeps only those it takes as `---@move`'
    end
    if crossing then
        out[#out + 1] = ''
        out[#out + 1] = '  arrays'
        out[#out + 1] = '    a `T[]` among those tables holds a `T` at each index in `1..#t` and nothing else'
    end
    if crossing or grown then
        out[#out + 1] = ''
        out[#out + 1] = '  length bound'
        out[#out + 1] = '    an array that exec code holds has at most 2^53 - 1 elements'
    end
    return out
end

return M
