-- The trigger report: the trigger of each quantifier, which tells the solver the terms whose values
-- it instantiates the quantifier with. For example:
--
--   prog.lua:12:10: forall trigger: { tri(i), tri(j) }
--   prog.lua:20:10: exists trigger: { cost(i) } (marked)
--   prog.lua:31:5: generalize trigger: { sorted_at(n) }
--
-- means the `forall` on line 12 holds for `i` and `j` once both `tri(i)` and `tri(j)` appear, and the
-- `exists` on line 20 has the trigger that its `trigger(e)` marks. A trigger's terms are shown as written.

local arena = require 'clavius.ir.arena'
local support = require 'clavius.ir.support'

local M = {}

--- Returns a line for each quantifier of a run, in source order, with its trigger. A quantifier over a
--- spec function by name triggers on its call over the function's parameters.
--- @param src SrcArena
--- @param res Resolution
--- @param triggers Triggers
--- @param files table<FileId, SourceFile> every file of the run
--- @return string[]
function M.report(src, res, triggers, files)
    local calls = {}
    for id, name in pairs(res.prelude) do
        if support.BINDING[name] then
            calls[#calls + 1] = id
        end
    end
    arena.sort_by_start(src, calls)

    --- @type table<FileId, integer[]>
    local starts = {}
    local out = {}
    for _, id in ipairs(calls) do
        local at = src.spans[id].file
        local text = files[at].text
        starts[at] = starts[at] or arena.line_starts(text)
        local terms = {}
        for i, t in ipairs(triggers.groups[id] or {}) do
            local span = src.spans[t]
            terms[i] = text:sub(span.start, span.finish)
        end
        if triggers.groups[id] == nil then
            -- a spec function by name
            local arg = (src.nodes[id] --[[@as SrcCall]]).args[1]
            local fn = src.nodes[res.functions[res.decl[arg]]] --[[@as SrcFunction]]
            local params = {}
            for i, p in ipairs(fn.params) do
                params[i] = (src.nodes[p] --[[@as SrcBinder]]).name
            end
            terms[1] = ('%s(%s)'):format((src.nodes[arg] --[[@as SrcId]]).name, table.concat(params, ', '))
        end
        local line, col = arena.line_col(text, starts[at], src.spans[id].start)
        local trigger = ('{ %s }%s'):format(table.concat(terms, ', '), triggers.marked[id] and ' (marked)' or '')
        out[#out + 1] = ('%s:%d:%d: %s trigger: %s'):format(files[at].name, line, col, res.prelude[id], trigger)
    end
    return out
end

return M
