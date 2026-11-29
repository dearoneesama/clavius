-- The quantifier profile: how often the solver instantiated each quantifier, most first. For example:
--
--   prog.lua:12:10: forall: 40213 instances, depth 20
--   prog.lua:3:1: axiom: 120 instances, depth 2
--
-- The depth is the longest chain of instances that each match a term the one before made, so a deep
-- one suggests a matching loop. An `axiom` line counts the axioms of the spec function on its line.
-- The counts come from Z3, so they change with its version and options. For a core file, which has no
-- Lua source, each line is at the quantifier in that file and named by its kind.

local arena = require 'clavius.ir.arena'
local support = require 'clavius.ir.support'

--- One line of the profile: a quantifier's or a spec function's instances, by where it starts.
--- @class ProfileEntry
--- @field start integer
--- @field label string
--- @field instances integer
--- @field depth integer

local M = {}

--- Returns a line for each quantifier that the solver instantiated. A quantifier lowered in several
--- places, such as a `---@pre` assumed in its function and checked at each call, is one line, and so
--- are the axioms of one spec function. `src` and `res` are nil for a core file.
--- @param src SrcArena|nil
--- @param res Resolution|nil
--- @param prog CoreProgram
--- @param profile BoogieProfile[]
--- @param text string
--- @param file string the file's name as the report shows it
--- @return string[]
function M.report(src, res, prog, profile, text, file)
    -- a quantifier starts where the prelude call it is lowered from does, and an axiom's where its
    -- spec function does
    local calls = nil
    if src and res then
        calls = {}
        for id, name in pairs(res.prelude) do
            if support.BINDING[name] then
                calls[src.spans[id].start] = name
            end
        end
    end
    --- @type table<integer, ProfileEntry>
    local by_start = {}
    --- @type ProfileEntry[]
    local entries = {}
    for _, p in ipairs(profile) do
        local start = prog.core.spans[p.node].start
        local e = by_start[start]
        if e == nil then
            local label = calls and (calls[start] or 'axiom') or prog.core.nodes[p.node].tag:lower()
            e = { start = start, label = label, instances = 0, depth = 0 }
            by_start[start] = e
            entries[#entries + 1] = e
        end
        e.instances = e.instances + p.instances
        e.depth = math.max(e.depth, p.depth)
    end
    --- @param a ProfileEntry
    --- @param b ProfileEntry
    --- @return boolean
    local function before(a, b)
        if a.instances ~= b.instances then
            return a.instances > b.instances
        end
        return a.start < b.start
    end
    table.sort(entries, before)

    local starts = arena.line_starts(text)
    local out = {}
    for i, e in ipairs(entries) do
        local line, col = arena.line_col(text, starts, e.start)
        local plural = e.instances == 1 and '' or 's'
        out[i] = ('%s:%d:%d: %s: %d instance%s, depth %d'):format(file, line, col, e.label, e.instances, plural, e.depth)
    end
    return out
end

return M
