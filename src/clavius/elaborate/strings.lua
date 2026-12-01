-- Lowers strings. A string is a value of the sort `$Str`, specified through its bytes:
-- `$str_len(s)`, and `$str_byte(s, i)` for each `i` in `1..$str_len(s)`.
-- `s:sub(i, j)` and `a .. b` are functions with axioms over those two, and `==` on strings is `$str_eq`,
-- which holds exactly when the lengths and the bytes agree.
--
-- In exec code, `s:byte(i)` and `s:sub(i, j)` check their indices, since Lua would otherwise return no
-- value or clamp the range silently. In spec and proof code they are total, and unspecified outside
-- their domain. Each exec `#s` and exec result of `..` is within the platform bound on a length,
-- `2^53 - 1`, which ghost strings don't get.

local builder = require 'clavius.elaborate.builder'

local M = {}

local SORT = builder.STRING_SORT
local LEN = '$str_len'
local BYTE = '$str_byte'
local SUB = '$str_sub'
local CAT = '$str_cat'
local EQ = '$str_eq'
local DIFF = '$str_diff'
local CHR = '$str_chr'

-- the platform bound on an exec string's length
local MAX_LEN = '9007199254740991'

--- Builds core terms that all come from one source node.
--- @class StringTerms
--- @field b Builder
--- @field origin NodeId

--- @param b Builder
--- @param origin NodeId
--- @return StringTerms
local function terms(b, origin)
    return { b = b, origin = origin }
end

--- @param t StringTerms
--- @param node CoreNode
--- @return NodeId
local function add(t, node)
    return builder.add(t.b, node, t.origin)
end

--- @param t StringTerms
--- @param name string
--- @return NodeId
local function var(t, name)
    return add(t, { tag = 'Var', name = name })
end

--- @param t StringTerms
--- @param text string
--- @return NodeId
local function int(t, text)
    return add(t, { tag = 'Int', text = text })
end

--- @param t StringTerms
--- @param fn string
--- @param args NodeId[]
--- @return NodeId
local function app(t, fn, args)
    return add(t, { tag = 'App', fn = fn, args = args })
end

--- @param t StringTerms
--- @param op string
--- @param lhs NodeId
--- @param rhs NodeId
--- @return NodeId
local function bin(t, op, lhs, rhs)
    return add(t, { tag = 'BinOp', op = op, lhs = lhs, rhs = rhs })
end

--- Returns the conjunction of `conds`, which holds at least one.
--- @param t StringTerms
--- @param conds NodeId[]
--- @return NodeId
local function all(t, conds)
    local cond = conds[1]
    for i = 2, #conds do
        cond = bin(t, 'and', cond, conds[i])
    end
    return cond
end

--- Returns `forall vars :: {triggers} body`, with each trigger a list of terms.
--- @param t StringTerms
--- @param vars [string, string][] each variable's name and sort
--- @param triggers NodeId[][]
--- @param body NodeId
--- @return NodeId
local function forall(t, vars, triggers, body)
    local decls, trigs = {}, {}
    for i, v in ipairs(vars) do
        decls[i] = add(t, { tag = 'VarDecl', name = v[1], sort = v[2] })
    end
    for i, terms_ in ipairs(triggers) do
        trigs[i] = add(t, { tag = 'Trigger', terms = terms_ })
    end
    return add(t, { tag = 'Forall', vars = decls, triggers = trigs, body = body })
end

--- @param t StringTerms
--- @param name string
--- @param params [string, string][]
--- @param sort string
local function declare_fun(t, name, params, sort)
    local decls = {}
    for i, p in ipairs(params) do
        decls[i] = add(t, { tag = 'VarDecl', name = p[1], sort = p[2] })
    end
    t.b.decls[#t.b.decls + 1] = add(t, { tag = 'FunDecl', name = name, params = decls, sort = sort })
end

--- @param t StringTerms
--- @param cond NodeId
local function axiom(t, cond)
    t.b.decls[#t.b.decls + 1] = add(t, { tag = 'Axiom', cond = cond })
end

--- Returns `lo <= x and x <= hi`.
--- @param t StringTerms
--- @param lo NodeId
--- @param x NodeId
--- @param hi NodeId
--- @return NodeId
local function between(t, lo, x, hi)
    return bin(t, 'and', bin(t, '<=', lo, x), bin(t, '<=', x, hi))
end

--- Returns the condition under which `s:sub(i, j)` is defined: `1 <= i <= j + 1 <= #s + 1`.
--- @param t StringTerms
--- @param s NodeId
--- @param i NodeId
--- @param j NodeId
--- @return NodeId
local function sub_range(t, s, i, j)
    local one = int(t, '1')
    return all(t, { bin(t, '<=', one, i), bin(t, '<=', i, bin(t, '+', j, int(t, '1'))), bin(t, '<=', j, app(t, LEN, { s })) })
end

--- Declares the string sort, its functions and their axioms, once per program.
--- @param b Builder
--- @param origin NodeId
--- @mut b
function M.declare(b, origin)
    if b.string_theory then
        return
    end
    b.string_theory = true
    local t = terms(b, origin)
    b.decls[#b.decls + 1] = add(t, { tag = 'SortDecl', name = SORT })
    declare_fun(t, LEN, { { '$s', SORT } }, 'int')
    declare_fun(t, BYTE, { { '$s', SORT }, { '$i', 'int' } }, 'int')
    declare_fun(t, SUB, { { '$s', SORT }, { '$i', 'int' }, { '$j', 'int' } }, SORT)
    declare_fun(t, CAT, { { '$a', SORT }, { '$b', SORT } }, SORT)
    declare_fun(t, EQ, { { '$a', SORT }, { '$b', SORT } }, 'bool')
    declare_fun(t, DIFF, { { '$a', SORT }, { '$b', SORT } }, 'int')
    declare_fun(t, CHR, { { '$i', 'int' } }, SORT)

    local s, a, bb = var(t, '$s'), var(t, '$a'), var(t, '$b')
    local i, j, k = var(t, '$i'), var(t, '$j'), var(t, '$k')
    local len_s, len_a, len_b = app(t, LEN, { s }), app(t, LEN, { a }), app(t, LEN, { bb })

    -- a length is never negative, and a byte is in 0..255
    axiom(t, forall(t, { { '$s', SORT } }, { { len_s } }, bin(t, '<=', int(t, '0'), len_s)))
    local byte_si = app(t, BYTE, { s, i })
    axiom(t, forall(t, { { '$s', SORT }, { '$i', 'int' } }, { { byte_si } }, between(t, int(t, '0'), byte_si, int(t, '255'))))

    -- s:sub(i, j) holds the bytes i..j of s
    local sub = app(t, SUB, { s, i, j })
    local len_sub = app(t, LEN, { sub })
    local sub_len = bin(t, '==', len_sub, bin(t, '+', bin(t, '-', j, i), int(t, '1')))
    local sij = { { '$s', SORT }, { '$i', 'int' }, { '$j', 'int' } }
    axiom(t, forall(t, sij, { { sub } }, bin(t, '=>', sub_range(t, s, i, j), sub_len)))
    local byte_sub = app(t, BYTE, { sub, k })
    local in_sub = all(t, { sub_range(t, s, i, j), between(t, int(t, '1'), k, bin(t, '+', bin(t, '-', j, i), int(t, '1'))) })
    local from_s = bin(t, '==', byte_sub, app(t, BYTE, { s, bin(t, '-', bin(t, '+', i, k), int(t, '1')) }))
    local sijk = { { '$s', SORT }, { '$i', 'int' }, { '$j', 'int' }, { '$k', 'int' } }
    axiom(t, forall(t, sijk, { { byte_sub } }, bin(t, '=>', in_sub, from_s)))

    -- a .. b holds the bytes of a, then those of b
    local cat = app(t, CAT, { a, bb })
    local ab = { { '$a', SORT }, { '$b', SORT } }
    axiom(t, forall(t, ab, { { cat } }, bin(t, '==', app(t, LEN, { cat }), bin(t, '+', len_a, len_b))))
    local byte_cat = app(t, BYTE, { cat, k })
    local in_a = bin(t, '=>', between(t, int(t, '1'), k, len_a), bin(t, '==', byte_cat, app(t, BYTE, { a, k })))
    local after_a = all(t, { bin(t, '<', len_a, k), bin(t, '<=', k, bin(t, '+', len_a, len_b)) })
    local in_b = bin(t, '=>', after_a, bin(t, '==', byte_cat, app(t, BYTE, { bb, bin(t, '-', k, len_a) })))
    axiom(t, forall(t, { { '$a', SORT }, { '$b', SORT }, { '$k', 'int' } }, { { byte_cat } }, bin(t, 'and', in_a, in_b)))

    -- string.char(i) is the one byte i, for i in 0..255
    local chr = app(t, CHR, { i })
    local one_byte = bin(t, 'and', bin(t, '==', app(t, LEN, { chr }), int(t, '1')), bin(t, '==', app(t, BYTE, { chr, int(t, '1') }), i))
    axiom(t, forall(t, { { '$i', 'int' } }, { { chr } }, bin(t, '=>', between(t, int(t, '0'), i, int(t, '255')), one_byte)))

    -- two strings are equal exactly when their lengths and bytes are. Equal strings have equal lengths
    -- and bytes anyway, and two different ones of one length differ at the index `$str_diff` gives
    local eq = app(t, EQ, { a, bb })
    axiom(t, forall(t, ab, { { eq } }, bin(t, '==', eq, bin(t, '==', a, bb))))
    local d = app(t, DIFF, { a, bb })
    local differ = all(t, { between(t, int(t, '1'), d, len_a), bin(t, '!=', app(t, BYTE, { a, d }), app(t, BYTE, { bb, d })) })
    local apart = bin(t, 'and', bin(t, '!=', a, bb), bin(t, '==', len_a, len_b))
    axiom(t, forall(t, ab, { { eq } }, bin(t, '=>', apart, differ)))
end

--- Returns the constant that stands for a string literal, declaring it and the axiom that gives its
--- bytes the first time.
--- @param b Builder
--- @param text string the literal's value
--- @param origin NodeId
--- @mut b
--- @return NodeId term
function M.literal(b, text, origin)
    M.declare(b, origin)
    local t = terms(b, origin)
    local name = b.string_literals[text]
    if name == nil then
        b.string_count = b.string_count + 1
        name = ('$lit%d'):format(b.string_count)
        b.string_literals[text] = name
        declare_fun(t, name, {}, SORT)
        local c = app(t, name, {})
        local facts = { bin(t, '==', app(t, LEN, { c }), int(t, tostring(#text))) }
        for at = 1, #text do
            facts[#facts + 1] = bin(t, '==', app(t, BYTE, { c, int(t, tostring(at)) }), int(t, tostring(text:byte(at))))
        end
        axiom(t, all(t, facts))
        if #text > 0 then
            -- each byte as a case of its index, so that a byte at an index the solver hasn't fixed, such
            -- as one in an `==`, still has a value in every case
            local k = var(t, '$k')
            local value = int(t, tostring(text:byte(#text)))
            for at = #text - 1, 1, -1 do
                local here = bin(t, '==', k, int(t, tostring(at)))
                value = add(t, { tag = 'Ite', cond = here, if_true = int(t, tostring(text:byte(at))), if_false = value })
            end
            local byte = app(t, BYTE, { c, k })
            local body = bin(t, '=>', between(t, int(t, '1'), k, int(t, tostring(#text))), bin(t, '==', byte, value))
            axiom(t, forall(t, { { '$k', 'int' } }, { { byte } }, body))
        end
    end
    return app(t, name, {})
end

--- Returns the platform bound on an exec string's length, `#s <= 2^53 - 1`, which the type fact of an
--- exec string holds.
--- @param b Builder
--- @param s NodeId
--- @param origin NodeId
--- @mut b
--- @return NodeId term
function M.length_bound(b, s, origin)
    M.declare(b, origin)
    local t = terms(b, origin)
    return bin(t, '<=', app(t, LEN, { s }), int(t, MAX_LEN))
end

--- Assumes, in exec code, that the string `s` is within the platform bound on a length.
--- @param b Builder
--- @param out NodeId[]
--- @param s NodeId
--- @param origin NodeId
--- @mut b
--- @mut out
local function bounded(b, out, s, origin)
    if b.spec or b.ghost then
        return
    end
    builder.assume(b, out, 'type_fact', M.length_bound(b, s, origin), origin)
end

--- Returns `#s`.
--- @param b Builder
--- @param s NodeId
--- @param out NodeId[]
--- @param origin NodeId
--- @mut b
--- @mut out
--- @return NodeId term
function M.len(b, s, out, origin)
    M.declare(b, origin)
    bounded(b, out, s, origin)
    return app(terms(b, origin), LEN, { s })
end

--- Returns `a .. b` on strings.
--- @param b Builder
--- @param l NodeId
--- @param r NodeId
--- @param out NodeId[]
--- @param origin NodeId
--- @mut b
--- @mut out
--- @return NodeId term
function M.concat(b, l, r, out, origin)
    M.declare(b, origin)
    local cat = app(terms(b, origin), CAT, { l, r })
    bounded(b, out, cat, origin)
    return cat
end

--- Returns `a == b` on strings.
--- @param b Builder
--- @param l NodeId
--- @param r NodeId
--- @param origin NodeId
--- @mut b
--- @return NodeId term
function M.eq(b, l, r, origin)
    M.declare(b, origin)
    return app(terms(b, origin), EQ, { l, r })
end

--- Returns the integer `k` of an index written as a negative literal, `-k` or `(-k)`, or nil.
--- @param b Builder
--- @param id NodeId
--- @return integer|nil
local function negative_literal(b, id)
    local n = b.src.nodes[id]
    while n.tag == 'Paren' do
        n = b.src.nodes[n.expr]
    end
    if n.tag ~= 'UnOp' or n.op ~= 'unm' then
        return nil
    end
    local arg = b.src.nodes[n.arg]
    while arg.tag == 'Paren' do
        arg = b.src.nodes[arg.expr]
    end
    if arg.tag ~= 'Literal' or arg.kind ~= 'number' then
        return nil
    end
    local k = assert(tonumber(arg.text))
    -- `-0` is the index 0, which counts from the start as Lua does
    if k == 0 then
        return nil
    end
    return -k
end

--- Lowers the index `id` of a call on the string `s`. A negative literal counts from the end: `-k` is
--- `#s + 1 - k`.
--- @param b Builder
--- @param s NodeId
--- @param id NodeId
--- @param out NodeId[]
--- @param lower fun(b: Builder, id: NodeId, out: NodeId[]): NodeId
--- @mut b
--- @mut out
--- @return NodeId term
local function index(b, s, id, out, lower)
    local k = negative_literal(b, id)
    if k == nil then
        return lower(b, id, out)
    end
    local t = terms(b, id)
    local len = app(t, LEN, { s })
    if k == -1 then
        return len
    end
    return bin(t, '-', len, int(t, ('%.0f'):format(-k - 1)))
end

--- Returns a fresh string, of which nothing is known but, in exec code, the bound on its length: the
--- result of a string function with no content spec.
--- @param b Builder
--- @param out NodeId[]
--- @param origin NodeId
--- @mut b
--- @mut out
--- @return NodeId term
function M.fresh(b, out, origin)
    M.declare(b, origin)
    local name = builder.temp(b, SORT, origin)
    builder.emit(b, out, { tag = 'Havoc', target = name }, origin)
    local s = var(terms(b, origin), name)
    bounded(b, out, s, origin)
    return s
end

--- Returns `string.char(…)` of the terms `codes`: the bytes `codes` in order. In exec code, each is
--- checked to be in 0..255, where LuaJIT raises "invalid value" otherwise.
--- @param b Builder
--- @param id NodeId
--- @param codes NodeId[]
--- @param out NodeId[]
--- @mut b
--- @mut out
--- @return NodeId term
local function char(b, id, codes, out)
    if #codes == 0 then
        return M.literal(b, '', id)
    end
    local t = terms(b, id)
    local value
    for _, c in ipairs(codes) do
        if not b.spec and not b.ghost then
            builder.check(b, out, 'char', between(t, int(t, '0'), c, int(t, '255')), id)
        end
        local one = app(t, CHR, { c })
        value = value and app(t, CAT, { value, one }) or one
    end
    return value
end

--- Lowers a call of a string function, in either form. `s:byte()` reads byte 1, and `s:sub(i)` runs to
--- the end. In exec code, the indices are checked.
--- @param b Builder
--- @param id NodeId
--- @param out NodeId[]
--- @param lower fun(b: Builder, id: NodeId, out: NodeId[]): NodeId lowers an expression
--- @mut b
--- @mut out
--- @return NodeId term
function M.call(b, id, out, lower)
    M.declare(b, id)
    local str = b.res.strings[id]
    local op = b.info.ops[id].op
    if op == 'str.char' then
        local codes = {}
        for i, a in ipairs(str.args) do
            codes[i] = lower(b, a, out)
        end
        return char(b, id, codes, out)
    end
    local s = lower(b, assert(str.str), out)
    if op == 'str.same' then
        return s
    elseif op == 'str.fresh' then
        -- the arguments still run, with their checks
        for _, a in ipairs(str.args) do
            lower(b, a, out)
        end
        return M.fresh(b, out, id)
    elseif str.name == 'len' then
        return M.len(b, s, out, id)
    end
    local t = terms(b, id)
    local i = str.args[1] and index(b, s, str.args[1], out, lower) or int(t, '1')
    local exec = not b.spec and not b.ghost
    if str.name == 'byte' then
        if exec then
            builder.check(b, out, 'index', between(t, int(t, '1'), i, app(t, LEN, { s })), id)
        end
        return app(t, BYTE, { s, i })
    end
    local j = str.args[2] and index(b, s, str.args[2], out, lower) or app(t, LEN, { s })
    if exec then
        builder.check(b, out, 'index', sub_range(t, s, i, j), id)
    end
    return app(t, SUB, { s, i, j })
end

return M
