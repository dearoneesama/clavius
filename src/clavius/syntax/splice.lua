-- Places annotations in the source tree while the converter builds it: the directives above a function,
-- a loop or a `local` become its directive nodes, each `---@class` at the top level becomes a statement
-- with its `---@field`s, and the top-level statements between `---@clavius begin` and `end` become
-- regions, optionally with directives. It reports misplaced directives, and the annotations in marked
-- code that it doesn't place.

local arena = require 'clavius.ir.arena'
local comments = require 'clavius.syntax.comments'
local diag = require 'clavius.ir.diag'
local directive = require 'clavius.syntax.directive'

--- A region found from its markers: the top-level statements `first` to `last`, and the span from its
--- `begin` to its `end`.
--- @class SpliceRegion
--- @field first integer
--- @field last integer
--- @field span Span

--- A span where the marking changes: a region, a spec or lemma block, or a function whose body is
--- marked differently from the code around it.
--- @class MarkedSpan
--- @field span Span
--- @field marked boolean

--- A file's directives, and how far the converter has taken them.
--- @class SpliceCursor
--- @field src SrcArena
--- @field text string
--- @field directives Directive[] in source order
--- @field next integer the first directive not taken yet
--- @field code_parser CodeParser
--- @field diags Diag[]
--- @field ghosts GhostRange[] the unmasked ghost comments
--- @field regions table<integer, NodeId[]> the directive nodes of each region, by the offset of its `begin`
--- @field classes NodeId[] the ClvClass nodes of the top level in source order
--- @field meta boolean whether the file is a `---@meta` file

--- The directive nodes of a function or a loop, and whether a function's body is marked code.
--- @class Placement
--- @field directives NodeId[]
--- @field marked boolean

--- What a statement is to the directives above it: a function definition, a loop, any other `local`
--- declaration, or anything else.
--- @alias SpliceBelow 'function' | 'loop' | 'local' | 'other'

local M = {}

-- tags that annotate only the function below them
local FUNCTION_TAGS = {
    clavius = true,
    unsafe = true,
    pre = true,
    post = true,
    param = true,
    ['return'] = true,
    mut = true,
    move = true,
    len = true,
    disjoint = true,
    entry = true,
    no_callback = true,
    may_raise = true,
    proof_by = true,
    reveal_with_fuel = true,
    rlimit = true,
    generic = true,
    overload = true,
    vararg = true,
}

-- tags that annotate the function below them when there is one, and otherwise something else
local MAYBE_FUNCTION_TAGS = { decrease = true, frozen = true, extern = true, closure_invariant = true }

-- tags that annotate the loop below them
local LOOP_TAGS = { invariant = true, decrease = true }

-- tags that annotate the `local` declaration below them
local LOCAL_TAGS = { type = true, frozen = true }

-- tags of the lines of a class block, below its `---@class`
local CLASS_TAGS = { field = true, frozen = true }

-- tags of ghost code, which is unmasked in marked code unless it is ghost code already
local GHOST_TAGS = { ghost = true, proof = true, assert = true, assume = true }

-- the tags of the long comments that hold ghost code
local BLOCK_TAGS = { spec = true, lemma = true, proof = true, ghost = true }

--- Returns whether `d` is `---@clavius begin` or `end`.
--- @param d Directive
--- @return boolean
local function is_region_marker(d)
    return d.tag == 'clavius' and (d.args == 'begin' or d.args == 'end')
end

--- Returns whether `d` marks the function below it.
--- @param d Directive
--- @return boolean
local function is_function_mark(d)
    return (d.tag == 'clavius' and d.args == '') or d.tag == 'unsafe'
end

--- @param cur SpliceCursor
--- @param code DiagCode
--- @param d Directive
--- @param args string[]
--- @mut cur
local function report(cur, code, d, args)
    cur.diags[#cur.diags + 1] = diag.at_span(code, d.span, args)
end

--- Pairs the region markers. A marker must sit between top-level statements, and markers must pair up
--- without nesting. Reports `---@clavius` with other arguments too.
--- @param spans Span[] the top-level statements'
--- @param directives Directive[]
--- @param diags Diag[]
--- @mut diags
--- @return SpliceRegion[]
function M.regions(spans, directives, diags)
    local regions = {}
    --- @type Directive|nil
    local open = nil
    local first = 1 -- of the open region
    local before = 0 -- top-level statements that end before the current marker
    for _, d in ipairs(directives) do
        if d.tag == 'clavius' and d.args ~= '' and not is_region_marker(d) then
            diags[#diags + 1] = diag.at_span('E-syntax', d.span, { 'clavius-args' })
        elseif is_region_marker(d) then
            while before < #spans and spans[before + 1].finish < d.span.start do
                before = before + 1
            end
            if before < #spans and arena.contains(spans[before + 1], d.span.start) then
                diags[#diags + 1] = diag.at_span('E-misplaced-directive', d.span, { 'marker-in-block' })
            elseif d.args == 'begin' and open then
                diags[#diags + 1] = diag.at_span('E-misplaced-directive', d.span, { 'nested-begin' })
            elseif d.args == 'begin' then
                open, first = d, before + 1
            elseif not open then
                diags[#diags + 1] = diag.at_span('E-misplaced-directive', d.span, { 'unpaired-end' })
            else
                local s = arena.span(d.span.file, open.span.start, d.span.finish)
                regions[#regions + 1] = { first = first, last = before, span = s }
                open = nil
            end
        end
    end
    if open then
        diags[#diags + 1] = diag.at_span('E-misplaced-directive', open.span, { 'unpaired-begin' })
    end
    return regions
end

--- Returns whether `offset` is in marked code. The innermost span that holds it says so, and code that
--- none holds is unmarked.
--- @param marks MarkedSpan[] each after the spans that hold it
--- @param offset integer
--- @return boolean
function M.marked_at(marks, offset)
    local marked = false
    for _, m in ipairs(marks) do
        if arena.contains(m.span, offset) then
            marked = m.marked
        end
    end
    return marked
end

--- Returns whether the `i`-th top-level statement is in one of the regions.
--- @param regions SpliceRegion[]
--- @param i integer
--- @return boolean
function M.in_region(regions, i)
    for _, r in ipairs(regions) do
        if r.first <= i and i <= r.last then
            return true
        end
    end
    return false
end

--- Makes a cursor at the first of a file's directives.
--- @param src SrcArena
--- @param text string the file
--- @param directives Directive[]
--- @param code_parser CodeParser
--- @param diags Diag[] where the cursor reports
--- @param ghosts GhostRange[]
--- @param meta boolean whether the file is a `---@meta` file
--- @return SpliceCursor
function M.cursor(src, text, directives, code_parser, diags, ghosts, meta)
    return {
        src = src,
        text = text,
        directives = directives,
        next = 1,
        code_parser = code_parser,
        diags = diags,
        ghosts = ghosts,
        regions = {},
        classes = {},
        meta = meta,
    }
end

--- Returns why a ghost line or block at `offset` was left a comment: `proof-in-spec` or `ghost-in-ghost`
--- when it sits inside another ghost comment, and `ghost-outside` when it sits outside marked code,
--- such as among the directives above a marked function.
--- @param ghosts GhostRange[]
--- @param offset integer
--- @return string
local function nested_ghost(ghosts, offset)
    local gr = comments.ghost_at(ghosts, offset)
    if gr == nil then
        return 'ghost-outside'
    end
    return gr.kind == 'spec' and 'proof-in-spec' or 'ghost-in-ghost'
end

--- Returns whether code precedes `d` on its line. LuaLS attaches such a directive to that code.
--- e.g. `local x = 1 ---@type integer` has type integer by LuaLS but Clavius does not support it (yet).
--- @param cur SpliceCursor
--- @param d Directive
--- @return boolean
local function after_code(cur, d)
    local i = d.span.start - 1
    while i >= 1 and cur.text:byte(i) ~= 10 do -- 10 = \n
        if not cur.text:sub(i, i):match '%s' then
            return true
        end
        i = i - 1
    end
    return false
end

--- Returns whether a blank line separates the directives `a` and `b`.
--- @param cur SpliceCursor
--- @param a Directive
--- @param b Directive the one below `a`
--- @return boolean
local function apart(cur, a, b)
    return cur.text:sub(a.span.finish + 1, b.span.start - 1):find '\n[ \t\r]*\n' ~= nil
end

--- Parses `list[first]`, a `---@class`, with the `---@field`s and `---@frozen`s `list[first + 1]`
--- to `list[last]` into a ClvClass node, and adds it to the classes of the top level.
--- @param cur SpliceCursor
--- @param list Directive[]
--- @param first integer
--- @param last integer
--- @mut cur
local function read_class(cur, list, first, last)
    local fields = {}
    local frozen = {}
    for i = first + 1, last do
        local nodes, diags = directive.parse(cur.src, list[i], cur.code_parser)
        for _, id in ipairs(nodes) do
            local into = cur.src.nodes[id].tag == 'ClvFrozen' and frozen or fields
            into[#into + 1] = id
        end
        for _, e in ipairs(diags) do
            cur.diags[#cur.diags + 1] = e
        end
    end
    local nodes, diags = directive.parse(cur.src, list[first], cur.code_parser)
    for _, id in ipairs(nodes) do
        -- the fields were parsed first, so they come before the class in the arena
        local class = cur.src.nodes[id] --[[@as SrcClvClass]]
        class.fields = fields
        class.frozen = frozen
        cur.classes[#cur.classes + 1] = id
    end
    for _, e in ipairs(diags) do
        cur.diags[#cur.diags + 1] = e
    end
end

--- Takes the classes out of `list`, each a `---@class` with the `---@field`s and `---@frozen`s
--- right below it, and returns the other directives. A class at the top level is read, unless it
--- sits right above a statement in marked code, where LuaLS would give the statement its type. Any
--- other class, and a field with no class above it, is reported in marked code and is LuaLS's
--- elsewhere. A `---@meta` file reports none: it reads each class that stands alone at its top
--- level, and leaves the others to LuaLS.
--- @param cur SpliceCursor
--- @param list Directive[]
--- @param active boolean whether `list` is read: in marked code, or above a marked function
--- @param top boolean whether `list` is at the top level
--- @param above boolean whether a statement is right below `list`
--- @mut cur
--- @return Directive[]
local function take_out_classes(cur, list, active, top, above)
    local rest = {}
    -- a `---@meta` file's annotations are LuaLS's, so what Clavius can't read there isn't an error
    local reports = active and not cur.meta
    local i = 1
    while i <= #list do
        local d = list[i]
        local last = i
        if d.tag == 'class' then
            while last < #list and CLASS_TAGS[list[last + 1].tag] and not apart(cur, list[last], list[last + 1]) do
                last = last + 1
            end
            -- the top level of a spec or lemma block is ghost code, which declares only functions
            local outside = top and comments.ghost_at(cur.ghosts, d.span.start) == nil
            if reports and outside and above then
                report(cur, 'E-misplaced-directive', d, { 'class-above-statement' })
            elseif reports and not outside then
                report(cur, 'E-misplaced-directive', d, { 'class-not-top-level' })
            elseif outside and not (cur.meta and above) then
                -- in a `---@meta` file, one right above a statement, such as `host = {}`, types the statement
                read_class(cur, list, i, last)
            end
        elseif d.tag == 'field' and reports then
            report(cur, 'E-misplaced-directive', d, { 'field-without-class' })
        elseif d.tag ~= 'field' then
            rest[#rest + 1] = d
        end
        i = last + 1
    end
    return rest
end

--- Reports directives that sit above no statement. In marked code, every directive needs one; elsewhere
--- only the function marks do. A class needs none.
--- e.g. a `---@type` inside a table constructor, a `---@pre` after the last statement of a function's body,
--- or a `---@param` that a blank line separates from its function.
--- @param cur SpliceCursor
--- @param list Directive[]
--- @param marked boolean
--- @param top boolean whether `list` is at the top level
--- @mut cur
local function dangling(cur, list, marked, top)
    for _, d in ipairs(take_out_classes(cur, list, marked, top, false)) do
        if is_function_mark(d) or (marked and directive.is_tag(d.tag)) then
            if after_code(cur, d) then
                report(cur, 'E-unsupported-directive', d, { d.tag })
            elseif GHOST_TAGS[d.tag] then
                report(cur, 'E-misplaced-directive', d, { nested_ghost(cur.ghosts, d.span.start) })
            else
                report(cur, 'E-misplaced-directive', d, { 'not-above-statement' })
            end
        end
    end
end

--- Returns the index of the first directive in `list` with only comment lines between it and `offset`.
--- As in LuaLS, a blank line between a directive and what follows leaves the directive above nothing.
--- @param cur SpliceCursor
--- @param list Directive[] in source order, all before `offset`
--- @param offset integer
--- @return integer
local function first_attached(cur, list, offset)
    local first = #list + 1
    while first > 1 and not cur.text:sub(list[first - 1].span.finish + 1, offset - 1):find '\n[ \t\r]*\n' do
        first = first - 1
    end
    return first
end

--- Parses the directives right above a `---@clavius begin` into its region's directives, and returns
--- the other directives of `above`.
--- @param cur SpliceCursor
--- @param above Directive[]
--- @param marker Directive
--- @mut cur
--- @return Directive[]
local function begin_directives(cur, above, marker)
    local first = first_attached(cur, above, marker.span.start)
    local ids, rest = {}, {}
    for i, d in ipairs(above) do
        if i >= first and (d.tag == 'proof_by' or d.tag == 'reveal_with_fuel') then
            local nodes, diags = directive.parse(cur.src, d, cur.code_parser)
            for _, id in ipairs(nodes) do
                ids[#ids + 1] = id
            end
            for _, e in ipairs(diags) do
                cur.diags[#cur.diags + 1] = e
            end
        else
            rest[#rest + 1] = d
        end
    end
    cur.regions[marker.span.start] = ids
    return rest
end

--- Takes the directives that end before `offset` and returns them. At the top level, a region marker
--- splits them: those before it are above no statement, except a `begin`'s own directives.
--- @param cur SpliceCursor
--- @param offset number
--- @param top boolean
--- @mut cur
--- @return Directive[]
local function take_all(cur, offset, top)
    local above = {}
    while cur.next <= #cur.directives and cur.directives[cur.next].span.finish < offset do
        local d = cur.directives[cur.next]
        cur.next = cur.next + 1
        -- `regions` has reported every `---@clavius` with arguments that is out of place
        if d.tag == 'clavius' and d.args ~= '' then
            if top and is_region_marker(d) then
                if d.args == 'begin' then
                    above = begin_directives(cur, above, d)
                end
                dangling(cur, above, d.args == 'end', true)
                above = {}
            end
        else
            above[#above + 1] = d
        end
    end
    return above
end

--- Takes the directives that end before `offset`, where a statement starts, and returns those above it.
--- As in LuaLS, a blank line between a directive and the statement leaves the directive above no
--- statement, and so does a region marker at the top level.
--- @param cur SpliceCursor
--- @param offset integer
--- @param top boolean
--- @param marked boolean whether the statement is marked code
--- @mut cur
--- @return Directive[]
function M.take(cur, offset, top, marked)
    local above = take_all(cur, offset, top)
    local first = first_attached(cur, above, offset)
    local before, attached = {}, {}
    for i, d in ipairs(above) do
        if i < first then
            before[#before + 1] = d
        else
            attached[#attached + 1] = d
        end
    end
    dangling(cur, before, marked, top)
    return attached
end

--- Takes the directives that start at or before `finish`, the end of a statement or a function body,
--- and reports them as above no statement.
--- e.g. in marked code
---
---     local t = { 1,
---         ---@type integer
---         2 }
---
--- no statement of its own takes the `---@type`, so dangling the end of the `local` reports it. The
--- converter also dangles the end of a function's parameter list, and the `end` of its body.
--- @param cur SpliceCursor
--- @param finish integer
--- @param marked boolean whether the code that holds them is marked
--- @mut cur
function M.dangle(cur, finish, marked)
    local list = {}
    while cur.next <= #cur.directives and cur.directives[cur.next].span.start <= finish do
        local d = cur.directives[cur.next]
        cur.next = cur.next + 1
        if not (d.tag == 'clavius' and d.args ~= '') then
            list[#list + 1] = d
        end
    end
    dangling(cur, list, marked, false)
end

--- Takes the directives after the last top-level statement and reports them.
--- @param cur SpliceCursor
--- @mut cur
function M.finish(cur)
    dangling(cur, take_all(cur, math.huge, true), false, true)
end

--- Places the directives above a statement and returns the nodes for the function it defines, the
--- loop it is or the `local` it declares.
---
--- Marked code is the statements of regions and the bodies of functions marked `---@clavius`. There, and
--- above a function marked `---@clavius` or `---@unsafe`, directives become nodes. In a `---@meta` file,
--- the directives above every function definition do too, since they are its contract. Elsewhere only
--- those two marks are read, since the other annotations there are LuaLS's.
--- @param cur SpliceCursor
--- @param above Directive[]
--- @param below SpliceBelow
--- @param at integer where the statement starts
--- @param marked boolean whether the statement is marked code
--- @param top boolean whether the statement is a top-level one
--- @mut cur
--- @return Placement
function M.place(cur, above, below, at, marked, top)
    local has_function = below == 'function'
    local marker, unsafe = false, false
    for _, d in ipairs(above) do
        marker = marker or d.tag == 'clavius'
        unsafe = unsafe or d.tag == 'unsafe'
    end
    local active = marked or (has_function and (marker or unsafe or cur.meta))
    local ids = {}
    -- a tag that Clavius doesn't read is ignored wherever it sits
    local known = {}
    for _, d in ipairs(above) do
        -- a `---@meta` file's own tag may sit right above its first function
        if directive.is_tag(d.tag) and not (cur.meta and d.tag == 'meta') then
            known[#known + 1] = d
        end
    end
    for _, d in ipairs(take_out_classes(cur, known, active, top, true)) do
        local tag = d.tag
        -- whether the tag annotates the statement below
        local fits = (has_function and (FUNCTION_TAGS[tag] or MAYBE_FUNCTION_TAGS[tag]))
            or (below == 'loop' and LOOP_TAGS[tag])
            or (below == 'local' and LOCAL_TAGS[tag])
        if (active or is_function_mark(d)) and after_code(cur, d) then
            report(cur, 'E-unsupported-directive', d, { tag })
        elseif is_function_mark(d) and not has_function then
            report(cur, 'E-misplaced-directive', d, { 'no-function-below' })
        elseif active and GHOST_TAGS[tag] then
            report(cur, 'E-misplaced-directive', d, { nested_ghost(cur.ghosts, d.span.start) })
        elseif active and fits and LOCAL_TAGS[tag] and comments.ghost_at(cur.ghosts, d.span.start) ~= comments.ghost_at(cur.ghosts, at) then
            -- LuaLS reads only what is outside ghost comments, so it would type the next real `local` when there is
            report(cur, 'E-misplaced-directive', d, { 'type-ghost-line' })
        elseif active and fits then
            local nodes, diags = directive.parse(cur.src, d, cur.code_parser)
            for _, id in ipairs(nodes) do
                ids[#ids + 1] = id
            end
            for _, e in ipairs(diags) do
                cur.diags[#cur.diags + 1] = e
            end
        elseif active and FUNCTION_TAGS[tag] then
            report(cur, 'E-misplaced-directive', d, { 'no-function-below' })
        elseif active and LOOP_TAGS[tag] then
            report(cur, 'E-misplaced-directive', d, { 'no-loop-below' })
        elseif active and LOCAL_TAGS[tag] then
            report(cur, 'E-misplaced-directive', d, { 'no-local-below' })
        elseif active then
            report(cur, 'E-unsupported-directive', d, { tag })
        end
    end
    -- an `---@unsafe` function's body is never marked code
    return { directives = ids, marked = marker or (marked and not unsafe) }
end

--- Builds the root Block over the top-level statements and classes, and the ClvRegion node of each
--- region, which holds those between its markers. Returns
--- the root and what it reports about the long-comment annotations that are still comments: a ghost
--- block inside ghost code, and in marked code LuaLS directives such as `--[[@as T]]`.
--- @param src SrcArena
--- @param chunk Chunk
--- @param root_span Span the whole file
--- @mut src
--- @return NodeId root
--- @return Diag[] diags
function M.run(src, chunk, root_span)
    local diags = {}
    for _, a in ipairs(chunk.annotations) do
        if BLOCK_TAGS[a.tag] and comments.ghost_at(chunk.ghosts, a.span.start) then
            diags[#diags + 1] = diag.at_span('E-misplaced-directive', a.span, { nested_ghost(chunk.ghosts, a.span.start) })
        elseif not BLOCK_TAGS[a.tag] and M.marked_at(chunk.marks, a.span.start) then
            diags[#diags + 1] = diag.at_span('E-unsupported-directive', a.span, { a.tag })
        end
    end

    -- merge top-level statements and classes in source order, as classes were taken out of statement list
    local items = {}
    local c = 1
    for _, id in ipairs(chunk.statements) do
        while c <= #chunk.classes and src.spans[chunk.classes[c]].start < src.spans[id].start do
            items[#items + 1] = chunk.classes[c]
            c = c + 1
        end
        items[#items + 1] = id
    end
    for k = c, #chunk.classes do
        items[#items + 1] = chunk.classes[k]
    end

    local top = {}
    local i = 1
    for _, r in ipairs(chunk.regions) do
        while i <= #items and src.spans[items[i]].start < r.span.start do
            top[#top + 1] = items[i]
            i = i + 1
        end
        local body = {}
        while i <= #items and src.spans[items[i]].start <= r.span.finish do
            body[#body + 1] = items[i]
            i = i + 1
        end
        local directives = chunk.region_directives[r.span.start] or {}
        top[#top + 1] = arena.add_src(src, { tag = 'ClvRegion', directives = directives, statements = body }, r.span)
    end
    while i <= #items do
        top[#top + 1] = items[i]
        i = i + 1
    end
    return arena.add_src(src, { tag = 'Block', statements = top }, root_span), diags
end

return M
