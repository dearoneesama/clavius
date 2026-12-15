-- The coretypes stage: the core declarations for the class and Seq types in use, and the names and
-- facts that the units use for types. Each class's type is a record with one constructor, which a
-- RecordDecl declares. A type's fact is what it promises about a value beyond its sort, and a class
-- whose fields promise something gets a predicate for that, defined by an axiom:
--
--   ---@class P
--   ---@field x integer
--   ---@field q Q        -- with `---@field on boolean`
--
-- becomes
--
--   (RecordDecl Q$ Q$mk [(VarDecl Q$.on bool)])
--   (RecordDecl P$ P$mk [(VarDecl P$.x int) (VarDecl P$.q Q$)])
--   (FunDecl P$wf [(VarDecl v P$)] bool)
--   (Axiom (Forall [(VarDecl v P$)] [(Trigger [(App P$wf [(Var v)])])]
--     (BinOp == (App P$wf [(Var v)]) (int53 (Field P$.x (Var v))))))
--
-- where `(int53 e)` stands for ranges. Q promises nothing, so it has no predicate.
--
-- A Seq of elements of sort E is a SortDecl `Seq$E` with functions such as `Seq$E.len` and `Seq$E.at`,
-- and axioms that say what each gives. An exec Seq also promises the platform's length bound, which
-- ghost values never get. So a type that holds a Seq has two predicates.
--
--   ---@param t integer[]
--
-- becomes
--
--   (SortDecl Seq$int)
--   (FunDecl Seq$int.len [(VarDecl x1 Seq$int)] int)
--   (FunDecl Seq$int.at [(VarDecl x1 Seq$int) (VarDecl x2 int)] int)
--   ...                  -- `empty`, `push`, `update`, `sub`, `concat`, `count`, `perm` and `equal`, then the axioms
--   (FunDecl Seq$int53$wf [(VarDecl v Seq$int)] bool)
--   (Axiom (Forall [(VarDecl v Seq$int)] [(Trigger [(App Seq$int53$wf [(Var v)])])]
--     (BinOp == (App Seq$int53$wf [(Var v)])
--       (BinOp and (BinOp <= (App Seq$int.len [(Var v)]) (Int 201326592))
--         (forall k in 1..len(v) (int53 (App Seq$int.at [(Var v) (Var k)])))))))
--   (FunDecl Seq$int53$gwf [(VarDecl v Seq$int)] bool)
--   (Axiom (Forall [(VarDecl v Seq$int)] [(Trigger [(App Seq$int53$gwf [(Var v)])])]
--     (BinOp == (App Seq$int53$gwf [(Var v)])
--       (forall k in 1..len(v) (int53 (App Seq$int.at [(Var v) (Var k)]))))))
--
-- The sort is named by its elements' sort, which `int53[]`, `Int[]` and `Nat[]` share, and the
-- predicates by their type.
--
-- A string is a Seq of its bytes, so it has the sort of `uint8[]` and that sort's functions and
-- axioms. Its predicates say that each byte is in `0..255`, and for exec strings that the length is
-- within the bound. A string literal is a constant with its length and bytes as an axiom:
--
--   local s = 'hi'
--
-- becomes
--
--   (FunDecl string$lit$hi [] Seq$int)
--   (Axiom (BinOp and (BinOp == (App Seq$int.len [(App string$lit$hi [])]) (Int 2))
--     (BinOp and (BinOp == (App Seq$int.at [(App string$lit$hi []) (Int 1)]) (Int 104))
--       (BinOp == (App Seq$int.at [(App string$lit$hi []) (Int 2)]) (Int 105)))))
--
-- An opaque type is a SortDecl, so nothing is known of its values. A literal of one is a constant of
-- its sort, the same for each literal of the same spelling:
--
--   local half = 1.5
--
-- becomes
--
--   (SortDecl float64$opaque)
--   (FunDecl float64$opaque$1.5 [] float64$opaque)

local arena = require 'clavius.ir.arena'
local typetab = require 'clavius.ir.typetab'

local M = {}

--- Returns `text` as part of a name, as in `fun(x: a.b)` to `fun_28x_3a_20a.b_29`. When it starts a
--- name, a digit there is also spelled, as in `1` to `_31`.
--- @param text string
--- @param first boolean
--- @return string
local function spell(text, first)
    --- @param ch string
    --- @return string
    local function code(ch)
        return ('_%02x'):format(ch:byte())
    end
    local spelled = text:gsub('[^%w.]', code)
    if first then
        spelled = spelled:gsub('^%d', code)
    end
    return spelled
end

--- Returns the core sort of a type.
--- @param tt TypeTab
--- @param ty TypeId
--- @return string
function M.sort(tt, ty)
    if ty == typetab.BOOLEAN then
        return 'bool'
    elseif typetab.is_struct(tt, ty) then
        return typetab.text(tt, ty) .. '$'
    elseif typetab.is_opaque(tt, ty) then
        -- a class's sort is its name and `$`, so `---@class float64` has a sort of its own
        return spell(typetab.text(tt, ty), true) .. '$opaque'
    elseif typetab.has_elems(tt, ty) then
        return 'Seq$' .. M.sort(tt, typetab.elem(tt, ty))
    end
    assert(typetab.INTEGERS[ty], 'coretypes: a type with no sort')
    return 'int'
end

--- Returns the name of the constant that a literal of the opaque type or string type `ty` spelled
--- `text` is.
--- @param tt TypeTab
--- @param ty TypeId
--- @param text string
--- @return string
function M.literal(tt, ty, text)
    if ty == typetab.STRING then
        -- apart from the string predicates, `string$wf` and `string$gwf`
        return 'string$lit$' .. spell(text, false)
    end
    return ('%s$%s'):format(M.sort(tt, ty), spell(text, false))
end

--- Returns the name of a function of a Seq type's sort, such as `Seq$int.len`.
--- @param tt TypeTab
--- @param ty TypeId the Seq type, or the string type
--- @param name string
--- @return string
function M.seq_fn(tt, ty, name)
    return ('%s.%s'):format(M.sort(tt, ty), name)
end

--- Returns the name of a class type's constructor.
--- @param tt TypeTab
--- @param ty TypeId
--- @return string
function M.ctor(tt, ty)
    return typetab.text(tt, ty) .. '$mk'
end

--- Returns the core name of a class type's field.
--- @param tt TypeTab
--- @param ty TypeId
--- @param name string
--- @return string
function M.field(tt, ty, name)
    return ('%s$.%s'):format(typetab.text(tt, ty), name)
end

--- Returns whether a value of type `ty` satisfies a fact that not every value of its sort does, which
--- `fact` gives. An `int53`, `Nat`, `uint8`, string or exec Seq always does: its value, its bytes or
--- its length is bounded.
--- @param tt TypeTab
--- @param ty TypeId|nil
--- @param exec boolean whether the value is exec code's
--- @return boolean
function M.has_fact(tt, ty, exec)
    if ty == typetab.INT53 or ty == typetab.NAT or ty == typetab.UINT8 or ty == typetab.STRING then
        return true
    elseif ty == nil then
        return false
    elseif typetab.is_seq(tt, ty) then
        return exec or M.has_fact(tt, typetab.elem(tt, ty), exec)
    elseif not typetab.is_struct(tt, ty) then
        return false
    end
    local desc = tt.types[ty] --[[@as TypeStruct]]
    for _, f in ipairs(desc.fields) do
        if M.has_fact(tt, f.type, exec) then
            return true
        end
    end
    return false
end

--- Returns the term `-2^53 <= t and t <= 2^53`.
--- @param core CoreArena
--- @param t NodeId
--- @param span Span
--- @mut core
--- @return NodeId
function M.is_int53(core, t, span)
    local lo = arena.add_core(core, { tag = 'Int', text = '-' .. typetab.INT53_MAX }, span)
    local hi = arena.add_core(core, { tag = 'Int', text = typetab.INT53_MAX }, span)
    local above = arena.add_core(core, { tag = 'BinOp', op = '<=', lhs = lo, rhs = t }, span)
    local below = arena.add_core(core, { tag = 'BinOp', op = '<=', lhs = t, rhs = hi }, span)
    return arena.add_core(core, { tag = 'BinOp', op = 'and', lhs = above, rhs = below }, span)
end

--- Returns the term that the Seq or string `t` of type `ty` is within the platform's bound on its
--- length.
--- @param core CoreArena
--- @param tt TypeTab
--- @param ty TypeId
--- @param t NodeId
--- @param span Span
--- @mut core
--- @return NodeId
function M.within_bound(core, tt, ty, t, span)
    local len = arena.add_core(core, { tag = 'App', fn = M.seq_fn(tt, ty, 'len'), args = { t } }, span)
    local bound = ty == typetab.STRING and typetab.STRING_LEN_MAX or typetab.SEQ_LEN_MAX
    local max = arena.add_core(core, { tag = 'Int', text = bound }, span)
    return arena.add_core(core, { tag = 'BinOp', op = '<=', lhs = len, rhs = max }, span)
end

--- Returns the name of a type in its predicates' names.
--- @param tt TypeTab
--- @param ty TypeId
--- @return string
local function type_name(tt, ty)
    if typetab.is_seq(tt, ty) then
        return 'Seq$' .. type_name(tt, typetab.elem(tt, ty))
    end
    return typetab.text(tt, ty)
end

--- Returns the name of a type's predicate for exec or ghost values.
--- @param tt TypeTab
--- @param ty TypeId
--- @param exec boolean
--- @return string
local function predicate_name(tt, ty, exec)
    if exec or not typetab.holds_length(tt, ty) then
        return type_name(tt, ty) .. '$wf'
    end
    return type_name(tt, ty) .. '$gwf'
end

--- Returns the fact that the value `t` of type `ty` satisfies, or nil when every value of its sort does:
--- an `int53` is within ±2^53, a `Nat` is non-negative, a `uint8` is in `0..255`, and a class's, Seq's
--- or string's value satisfies its predicate. `exec` says whether the value is exec code's, which
--- bounds the length of each Seq and string in it.
--- @param core CoreArena
--- @param tt TypeTab
--- @param ty TypeId|nil
--- @param t NodeId
--- @param span Span
--- @param exec boolean
--- @mut core
--- @return NodeId|nil
function M.fact(core, tt, ty, t, span, exec)
    if not M.has_fact(tt, ty, exec) then
        return nil
    end
    --- @cast ty TypeId
    if ty == typetab.INT53 then
        return M.is_int53(core, t, span)
    elseif ty == typetab.NAT or ty == typetab.UINT8 then
        local zero = arena.add_core(core, { tag = 'Int', text = '0' }, span)
        local above = arena.add_core(core, { tag = 'BinOp', op = '<=', lhs = zero, rhs = t }, span)
        if ty == typetab.NAT then
            return above
        end
        local max = arena.add_core(core, { tag = 'Int', text = typetab.UINT8_MAX }, span)
        local below = arena.add_core(core, { tag = 'BinOp', op = '<=', lhs = t, rhs = max }, span)
        return arena.add_core(core, { tag = 'BinOp', op = 'and', lhs = above, rhs = below }, span)
    end
    return arena.add_core(core, { tag = 'App', fn = predicate_name(tt, ty, exec), args = { t } }, span)
end

--- Builds core terms at one span.
--- @class CoreTermBuilder
--- @field core CoreArena
--- @field span Span

--- @param c CoreTermBuilder
--- @param name string
--- @return NodeId
local function var(c, name)
    return arena.add_core(c.core, { tag = 'Var', name = name }, c.span)
end

--- @param c CoreTermBuilder
--- @param text string
--- @return NodeId
local function int(c, text)
    return arena.add_core(c.core, { tag = 'Int', text = text }, c.span)
end

--- @param c CoreTermBuilder
--- @param op '+' | '-' | '<=' | '==' | 'and' | '=>'
--- @param lhs NodeId
--- @param rhs NodeId
--- @return NodeId
local function bin(c, op, lhs, rhs)
    return arena.add_core(c.core, { tag = 'BinOp', op = op, lhs = lhs, rhs = rhs }, c.span)
end

--- @param c CoreTermBuilder
--- @param fn string
--- @param args NodeId[]
--- @return NodeId
local function app(c, fn, args)
    return arena.add_core(c.core, { tag = 'App', fn = fn, args = args }, c.span)
end

--- @param c CoreTermBuilder
--- @param cond NodeId
--- @param if_true NodeId
--- @param if_false NodeId
--- @return NodeId
local function ite(c, cond, if_true, if_false)
    return arena.add_core(c.core, { tag = 'Ite', cond = cond, if_true = if_true, if_false = if_false }, c.span)
end

--- Returns `lo <= t and t <= hi`.
--- @param c CoreTermBuilder
--- @param lo NodeId
--- @param t NodeId
--- @param hi NodeId
--- @return NodeId
local function between(c, lo, t, hi)
    return bin(c, 'and', bin(c, '<=', lo, t), bin(c, '<=', t, hi))
end

--- Adds the axiom `forall vars :: {trigger} body`.
--- @param c CoreTermBuilder
--- @param decls NodeId[]
--- @param vars string[][] each variable's name and sort
--- @param trigger NodeId[]
--- @param body NodeId
--- @mut decls
local function axiom(c, decls, vars, trigger, body)
    local decl_ids = {}
    for i, v in ipairs(vars) do
        decl_ids[i] = arena.add_core(c.core, { tag = 'VarDecl', name = v[1], sort = v[2] }, c.span)
    end
    local cond = body
    if #vars > 0 then
        local t = arena.add_core(c.core, { tag = 'Trigger', terms = trigger }, c.span)
        cond = arena.add_core(c.core, { tag = 'Forall', vars = decl_ids, triggers = { t }, body = body }, c.span)
    end
    decls[#decls + 1] = arena.add_core(c.core, { tag = 'Axiom', cond = cond }, c.span)
end

--- Adds a function's FunDecl. Its parameters are named `x1`, `x2` and so on, or by `names`.
--- @param c CoreTermBuilder
--- @param decls NodeId[]
--- @param name string
--- @param params string[] the sorts of its parameters
--- @param sort string
--- @param names string[]|nil
--- @mut decls
local function fun(c, decls, name, params, sort, names)
    local ids = {}
    for i, p in ipairs(params) do
        local param = names and names[i] or ('x%d'):format(i)
        ids[i] = arena.add_core(c.core, { tag = 'VarDecl', name = param, sort = p }, c.span)
    end
    decls[#decls + 1] = arena.add_core(c.core, { tag = 'FunDecl', name = name, params = ids, sort = sort }, c.span)
end

--- Declares `join` of a Seq of strings, `Str.join(t, sep)`: the elements of `t` with `sep` between
--- each two, with axioms for the empty Seq, one element and a push.
--- @param c CoreTermBuilder
--- @param decls NodeId[]
--- @param tt TypeTab
--- @param ty TypeId the Seq type
--- @mut decls
local function declare_join(c, decls, tt, ty)
    local s = M.sort(tt, ty)
    local str = M.sort(tt, typetab.STRING)
    local join = M.seq_fn(tt, ty, 'join')
    local len = M.seq_fn(tt, ty, 'len')
    local concat = M.seq_fn(tt, typetab.STRING, 'concat')
    fun(c, decls, join, { s, str }, str)
    local vars = { { 's', s }, { 'sep', str } }
    -- #s == 0 ==> join(s, sep) == ''
    local joined = app(c, join, { var(c, 's'), var(c, 'sep') })
    local none = bin(c, '==', app(c, len, { var(c, 's') }), int(c, '0'))
    local empty = bin(c, '==', joined, app(c, M.seq_fn(tt, typetab.STRING, 'empty'), {}))
    axiom(c, decls, vars, { joined }, bin(c, '=>', none, empty))
    -- #s == 1 ==> join(s, sep) == s[1]
    local joined1 = app(c, join, { var(c, 's'), var(c, 'sep') })
    local one = bin(c, '==', app(c, len, { var(c, 's') }), int(c, '1'))
    local first = bin(c, '==', joined1, app(c, M.seq_fn(tt, ty, 'at'), { var(c, 's'), int(c, '1') }))
    axiom(c, decls, vars, { joined1 }, bin(c, '=>', one, first))
    -- #s >= 1 ==> join(push(s, x), sep) == join(s, sep) .. sep .. x
    local pushed = app(c, join, { app(c, M.seq_fn(tt, ty, 'push'), { var(c, 's'), var(c, 'x') }), var(c, 'sep') })
    local some = bin(c, '<=', int(c, '1'), app(c, len, { var(c, 's') }))
    local before = app(c, concat, { app(c, join, { var(c, 's'), var(c, 'sep') }), var(c, 'sep') })
    local appended = bin(c, '==', pushed, app(c, concat, { before, var(c, 'x') }))
    axiom(c, decls, { { 's', s }, { 'x', str }, { 'sep', str } }, { pushed }, bin(c, '=>', some, appended))
end

--- Declares the sort of a Seq type, or of the string type, and its functions `len`, `at`, `empty`,
--- `push`, `update`, `sub`, `concat`, `count`, `perm` and `equal`, with the axioms that say what each
--- gives.
--- @param c CoreTermBuilder
--- @param decls NodeId[]
--- @param tt TypeTab
--- @param ty TypeId
--- @mut decls
local function declare_seq(c, decls, tt, ty)
    local s = M.sort(tt, ty)
    local e = M.sort(tt, typetab.elem(tt, ty))
    local len = M.seq_fn(tt, ty, 'len')
    local at = M.seq_fn(tt, ty, 'at')
    local push = M.seq_fn(tt, ty, 'push')
    local update = M.seq_fn(tt, ty, 'update')
    local sub = M.seq_fn(tt, ty, 'sub')
    local empty = M.seq_fn(tt, ty, 'empty')
    local concat = M.seq_fn(tt, ty, 'concat')
    local count = M.seq_fn(tt, ty, 'count')
    local perm = M.seq_fn(tt, ty, 'perm')
    local equal = M.seq_fn(tt, ty, 'equal')
    decls[#decls + 1] = arena.add_core(c.core, { tag = 'SortDecl', name = s }, c.span)
    fun(c, decls, len, { s }, 'int')
    fun(c, decls, at, { s, 'int' }, e)
    fun(c, decls, empty, {}, s)
    fun(c, decls, push, { s, e }, s)
    fun(c, decls, update, { s, 'int', e }, s)
    fun(c, decls, sub, { s, 'int', 'int' }, s)
    fun(c, decls, concat, { s, s }, s)
    fun(c, decls, count, { s, e }, 'int')
    fun(c, decls, perm, { s, s }, 'bool')
    fun(c, decls, equal, { s, s }, 'bool')

    -- 0 <= #s
    local len_s = app(c, len, { var(c, 's') })
    axiom(c, decls, { { 's', s } }, { len_s }, bin(c, '<=', int(c, '0'), len_s))
    -- #{} == 0
    axiom(c, decls, {}, {}, bin(c, '==', app(c, len, { app(c, empty, {}) }), int(c, '0')))

    -- #push(s, v) == #s + 1
    local pushed = app(c, push, { var(c, 's'), var(c, 'v') })
    local len_pushed = app(c, len, { pushed })
    local grown = bin(c, '+', app(c, len, { var(c, 's') }), int(c, '1'))
    axiom(c, decls, { { 's', s }, { 'v', e } }, { pushed }, bin(c, '==', len_pushed, grown))
    -- (i == #s + 1 ==> push(s, v)[i] == v) and (i <= #s ==> push(s, v)[i] == s[i])
    local at_pushed = app(c, at, { pushed, var(c, 'i') })
    local last = bin(c, '==', var(c, 'i'), bin(c, '+', app(c, len, { var(c, 's') }), int(c, '1')))
    local upto = bin(c, '<=', var(c, 'i'), bin(c, '+', app(c, len, { var(c, 's') }), int(c, '1')))
    local value = ite(c, last, var(c, 'v'), app(c, at, { var(c, 's'), var(c, 'i') }))
    axiom(c, decls, { { 's', s }, { 'v', e }, { 'i', 'int' } }, { at_pushed }, bin(c, '=>', upto, bin(c, '==', at_pushed, value)))

    -- #update(s, i, v) == #s
    local updated = app(c, update, { var(c, 's'), var(c, 'i'), var(c, 'v') })
    local len_updated = app(c, len, { updated })
    axiom(c, decls, { { 's', s }, { 'i', 'int' }, { 'v', e } }, { updated }, bin(c, '==', len_updated, app(c, len, { var(c, 's') })))
    -- 1 <= i and i <= #s ==> (j == i ==> update(s, i, v)[j] == v) and (j ~= i ==> update(s, i, v)[j] == s[j])
    local in_s = between(c, int(c, '1'), var(c, 'i'), app(c, len, { var(c, 's') }))
    local at_updated = app(c, at, { updated, var(c, 'j') })
    local elem = ite(c, bin(c, '==', var(c, 'j'), var(c, 'i')), var(c, 'v'), app(c, at, { var(c, 's'), var(c, 'j') }))
    axiom(c, decls, { { 's', s }, { 'i', 'int' }, { 'v', e }, { 'j', 'int' } }, { at_updated }, bin(c, '=>', in_s, bin(c, '==', at_updated, elem)))

    --- @return NodeId
    local function range()
        local lo = bin(c, '<=', int(c, '1'), var(c, 'i'))
        local mid = bin(c, '<=', var(c, 'i'), bin(c, '+', var(c, 'j'), int(c, '1')))
        local hi = bin(c, '<=', var(c, 'j'), app(c, len, { var(c, 's') }))
        return bin(c, 'and', lo, bin(c, 'and', mid, hi))
    end

    -- 1 <= i and i <= j + 1 and j <= #s ==> #sub(s, i, j) == j - i + 1
    local cut = app(c, sub, { var(c, 's'), var(c, 'i'), var(c, 'j') })
    local len_cut = app(c, len, { cut })
    local size = bin(c, '+', bin(c, '-', var(c, 'j'), var(c, 'i')), int(c, '1'))
    axiom(c, decls, { { 's', s }, { 'i', 'int' }, { 'j', 'int' } }, { cut }, bin(c, '=>', range(), bin(c, '==', len_cut, size)))
    -- 1 <= i and i <= j + 1 and j <= #s and 1 <= k and k <= j - i + 1 ==> sub(s, i, j)[k] == s[i + k - 1]
    local at_cut = app(c, at, { cut, var(c, 'k') })
    local size2 = bin(c, '+', bin(c, '-', var(c, 'j'), var(c, 'i')), int(c, '1'))
    local in_cut = bin(c, 'and', range(), between(c, int(c, '1'), var(c, 'k'), size2))
    local from = bin(c, '-', bin(c, '+', var(c, 'i'), var(c, 'k')), int(c, '1'))
    local moved = bin(c, '==', at_cut, app(c, at, { var(c, 's'), from }))
    axiom(c, decls, { { 's', s }, { 'i', 'int' }, { 'j', 'int' }, { 'k', 'int' } }, { at_cut }, bin(c, '=>', in_cut, moved))

    -- #concat(a, b) == #a + #b
    local ab = { { 'a', s }, { 'b', s } }
    local joined = app(c, concat, { var(c, 'a'), var(c, 'b') })
    local sum = bin(c, '+', app(c, len, { var(c, 'a') }), app(c, len, { var(c, 'b') }))
    axiom(c, decls, ab, { joined }, bin(c, '==', app(c, len, { joined }), sum))
    -- k <= #a + #b ==> (k <= #a ==> concat(a, b)[k] == a[k]) and (k > #a ==> concat(a, b)[k] == b[k - #a])
    local at_joined = app(c, at, { joined, var(c, 'k') })
    local in_a = bin(c, '<=', var(c, 'k'), app(c, len, { var(c, 'a') }))
    local in_joined = bin(c, '<=', var(c, 'k'), sum)
    local in_b = app(c, at, { var(c, 'b'), bin(c, '-', var(c, 'k'), app(c, len, { var(c, 'a') })) })
    local from_either = ite(c, in_a, app(c, at, { var(c, 'a'), var(c, 'k') }), in_b)
    axiom(c, decls, { { 'a', s }, { 'b', s }, { 'k', 'int' } }, { at_joined }, bin(c, '=>', in_joined, bin(c, '==', at_joined, from_either)))

    -- equal(a, b) == (#a == #b and (forall k: 1 <= k and k <= #a ==> a[k] == b[k]))
    local eq = app(c, equal, { var(c, 'a'), var(c, 'b') })
    local k = arena.add_core(c.core, { tag = 'VarDecl', name = 'k', sort = 'int' }, c.span)
    local at_a = app(c, at, { var(c, 'a'), var(c, 'k') })
    local at_b = app(c, at, { var(c, 'b'), var(c, 'k') })
    local triggers = {
        arena.add_core(c.core, { tag = 'Trigger', terms = { at_a } }, c.span),
        arena.add_core(c.core, { tag = 'Trigger', terms = { at_b } }, c.span),
    }
    local in_both = between(c, int(c, '1'), var(c, 'k'), app(c, len, { var(c, 'a') }))
    local body = bin(c, '=>', in_both, bin(c, '==', app(c, at, { var(c, 'a'), var(c, 'k') }), app(c, at, { var(c, 'b'), var(c, 'k') })))
    local elementwise = arena.add_core(c.core, { tag = 'Forall', vars = { k }, triggers = triggers, body = body }, c.span)
    local one_len = bin(c, '==', app(c, len, { var(c, 'a') }), app(c, len, { var(c, 'b') }))
    axiom(c, decls, ab, { eq }, bin(c, '==', eq, bin(c, 'and', one_len, elementwise)))
    -- equal(a, b) ==> a == b
    local eq2 = app(c, equal, { var(c, 'a'), var(c, 'b') })
    axiom(c, decls, ab, { eq2 }, bin(c, '=>', eq2, bin(c, '==', var(c, 'a'), var(c, 'b'))))

    --- @param cond NodeId
    --- @return NodeId
    local function one_if(cond)
        return ite(c, cond, int(c, '1'), int(c, '0'))
    end

    -- count(s, x) is how many elements of s equal x
    -- count({}, x) == 0
    local none = app(c, count, { app(c, empty, {}), var(c, 'x') })
    axiom(c, decls, { { 'x', e } }, { none }, bin(c, '==', none, int(c, '0')))
    -- count(push(s, v), x) == count(s, x) + (v == x and 1 or 0)
    local count_pushed = app(c, count, { app(c, push, { var(c, 's'), var(c, 'v') }), var(c, 'x') })
    local added = bin(c, '+', app(c, count, { var(c, 's'), var(c, 'x') }), one_if(bin(c, '==', var(c, 'v'), var(c, 'x'))))
    axiom(c, decls, { { 's', s }, { 'v', e }, { 'x', e } }, { count_pushed }, bin(c, '==', count_pushed, added))
    -- 1 <= i and i <= #s ==> count(update(s, i, v), x) == count(s, x) - (s[i] == x and 1 or 0) + (v == x and 1 or 0)
    local count_updated = app(c, count, { app(c, update, { var(c, 's'), var(c, 'i'), var(c, 'v') }), var(c, 'x') })
    local dropped =
        bin(c, '-', app(c, count, { var(c, 's'), var(c, 'x') }), one_if(bin(c, '==', app(c, at, { var(c, 's'), var(c, 'i') }), var(c, 'x'))))
    local replaced = bin(c, '+', dropped, one_if(bin(c, '==', var(c, 'v'), var(c, 'x'))))
    local in_s3 = between(c, int(c, '1'), var(c, 'i'), app(c, len, { var(c, 's') }))
    axiom(
        c,
        decls,
        { { 's', s }, { 'i', 'int' }, { 'v', e }, { 'x', e } },
        { count_updated },
        bin(c, '=>', in_s3, bin(c, '==', count_updated, replaced))
    )
    -- count(concat(a, b), x) == count(a, x) + count(b, x)
    local count_joined = app(c, count, { app(c, concat, { var(c, 'a'), var(c, 'b') }), var(c, 'x') })
    local both = bin(c, '+', app(c, count, { var(c, 'a'), var(c, 'x') }), app(c, count, { var(c, 'b'), var(c, 'x') }))
    axiom(c, decls, { { 'a', s }, { 'b', s }, { 'x', e } }, { count_joined }, bin(c, '==', count_joined, both))
    -- 0 <= count(s, x) and count(s, x) <= #s
    local count_s = app(c, count, { var(c, 's'), var(c, 'x') })
    local bounded = bin(c, 'and', bin(c, '<=', int(c, '0'), count_s), bin(c, '<=', count_s, app(c, len, { var(c, 's') })))
    axiom(c, decls, { { 's', s }, { 'x', e } }, { count_s }, bounded)
    -- (1 <= count(s, x)) == exists(function(i) return 1 <= i and i <= #s and s[i] == x end)
    local at_i = app(c, at, { var(c, 's'), var(c, 'i') })
    local i_decl = arena.add_core(c.core, { tag = 'VarDecl', name = 'i', sort = 'int' }, c.span)
    local found = bin(c, 'and', between(c, int(c, '1'), var(c, 'i'), app(c, len, { var(c, 's') })), bin(c, '==', at_i, var(c, 'x')))
    local at_trigger = arena.add_core(c.core, { tag = 'Trigger', terms = { at_i } }, c.span)
    local somewhere = arena.add_core(c.core, { tag = 'Exists', vars = { i_decl }, triggers = { at_trigger }, body = found }, c.span)
    axiom(c, decls, { { 's', s }, { 'x', e } }, { count_s }, bin(c, '==', bin(c, '<=', int(c, '1'), count_s), somewhere))

    -- perm(a, b) == forall(function(x) return count(a, x) == count(b, x) end)
    local permuted = app(c, perm, { var(c, 'a'), var(c, 'b') })
    local x_decl = arena.add_core(c.core, { tag = 'VarDecl', name = 'x', sort = e }, c.span)
    local count_a = app(c, count, { var(c, 'a'), var(c, 'x') })
    local count_b = app(c, count, { var(c, 'b'), var(c, 'x') })
    local by_count = {
        arena.add_core(c.core, { tag = 'Trigger', terms = { count_a } }, c.span),
        arena.add_core(c.core, { tag = 'Trigger', terms = { count_b } }, c.span),
    }
    local same_counts =
        arena.add_core(c.core, { tag = 'Forall', vars = { x_decl }, triggers = by_count, body = bin(c, '==', count_a, count_b) }, c.span)
    axiom(c, decls, ab, { permuted }, bin(c, '==', permuted, same_counts))
end

--- Adds the predicate of a type whose values promise something: a FunDecl, and the axiom that it holds
--- exactly when the fact of each field's type holds of the field, or of a Seq or string when its length
--- is within the bound, for exec values, and the fact of its element type holds of each element.
--- @param c CoreTermBuilder
--- @param decls NodeId[]
--- @param tt TypeTab
--- @param ty TypeId
--- @param exec boolean
--- @mut decls
local function predicate(c, decls, tt, ty, exec)
    local sort = M.sort(tt, ty)
    local name = predicate_name(tt, ty, exec)
    fun(c, decls, name, { sort }, 'bool', { 'v' })
    local v = var(c, 'v')
    local body = nil
    --- @param fact NodeId|nil
    local function add(fact)
        if fact ~= nil and body ~= nil then
            body = bin(c, 'and', body, fact)
        elseif fact ~= nil then
            body = fact
        end
    end
    if typetab.has_elems(tt, ty) then
        local elem = typetab.elem(tt, ty)
        if exec then
            add(M.within_bound(c.core, tt, ty, v, c.span))
        end
        local at = app(c, M.seq_fn(tt, ty, 'at'), { v, var(c, 'k') })
        local fact = M.fact(c.core, tt, elem, at, c.span, exec)
        if fact ~= nil then
            local k = arena.add_core(c.core, { tag = 'VarDecl', name = 'k', sort = 'int' }, c.span)
            local in_v = between(c, int(c, '1'), var(c, 'k'), app(c, M.seq_fn(tt, ty, 'len'), { v }))
            local trigger = arena.add_core(c.core, { tag = 'Trigger', terms = { at } }, c.span)
            add(arena.add_core(c.core, { tag = 'Forall', vars = { k }, triggers = { trigger }, body = bin(c, '=>', in_v, fact) }, c.span))
        end
    else
        local desc = tt.types[ty] --[[@as TypeStruct]]
        for _, f in ipairs(desc.fields) do
            local value = arena.add_core(c.core, { tag = 'Field', name = M.field(tt, ty, f.name), record = v }, c.span)
            add(M.fact(c.core, tt, f.type, value, c.span, exec))
        end
    end
    local p = app(c, name, { v })
    axiom(c, decls, { { 'v', sort } }, { p }, bin(c, '==', p, assert(body)))
end

--- Adds a type to `used`, with the types of its fields or elements, each at the span of the first node
--- that holds it.
--- @param tt TypeTab
--- @param ty TypeId
--- @param used table<TypeId, Span>
--- @param span Span
--- @mut used
local function mark(tt, ty, used, span)
    if used[ty] then
        return
    end
    used[ty] = span
    local desc = tt.types[ty]
    if desc.tag == 'struct' then
        for _, f in ipairs(desc.fields) do
            mark(tt, f.type, used, span)
        end
    elseif desc.tag == 'seq' then
        mark(tt, desc.elem, used, span)
    end
end

--- Returns the types in use, each at the span of the first node that holds it: those of the Lua file's
--- nodes, with the types of their fields and elements.
--- @param src SrcArena
--- @param file FileId the Lua file
--- @param typeinfo TypeInfo
--- @param tt TypeTab
--- @return table<TypeId, Span>
local function in_use(src, file, typeinfo, tt)
    --- @type table<TypeId, Span>
    local used = {}
    for id = 1, #src.nodes do
        local ty = typeinfo.types[id]
        if ty and src.spans[id].file == file then
            mark(tt, ty, used, src.spans[id])
        end
    end
    return used
end

--- Adds the constant of a string literal, and the axiom that gives its length and each of its bytes.
--- @param c CoreTermBuilder
--- @param decls NodeId[]
--- @param tt TypeTab
--- @param text string the literal's value
--- @mut decls
local function string_literal(c, decls, tt, text)
    local name = M.literal(tt, typetab.STRING, text)
    fun(c, decls, name, {}, M.sort(tt, typetab.STRING))
    --- @return NodeId
    local function lit()
        return app(c, name, {})
    end
    local body = bin(c, '==', app(c, M.seq_fn(tt, typetab.STRING, 'len'), { lit() }), int(c, tostring(#text)))
    -- the last byte is innermost, so the conjunction reads in order
    local bytes = nil
    for k = #text, 1, -1 do
        local at = app(c, M.seq_fn(tt, typetab.STRING, 'at'), { lit(), int(c, tostring(k)) })
        local byte = bin(c, '==', at, int(c, tostring(text:byte(k))))
        bytes = bytes and bin(c, 'and', byte, bytes) or byte
    end
    if bytes ~= nil then
        body = bin(c, 'and', body, bytes)
    end
    axiom(c, decls, {}, {}, body)
end

--- Declares the class, Seq, string and opaque types in use in the run's core arena, each where its class
--- or first type expression is: a RecordDecl for each class, the declarations of each Seq sort and the
--- string sort, and a SortDecl for each opaque type, then the predicates and the constants of the
--- opaque and string literals. Returns the declaration nodes.
--- @param src SrcArena
--- @param file FileId the Lua file
--- @param typeinfo TypeInfo
--- @param tt TypeTab
--- @param core CoreArena
--- @mut core
--- @return NodeId[] decls
function M.run(src, file, typeinfo, tt, core)
    local used = in_use(src, file, typeinfo, tt)
    --- @type NodeId[]
    local decls = {}
    --- @type TypeId[]
    local tables = {}
    --- @type table<string, boolean>
    local sorts = {}
    -- the sorts of Seqs of strings whose `join` is declared
    --- @type table<string, boolean>
    local joins = {}
    --- @type table<TypeId, Span>
    local spans = {}
    for ty, desc in ipairs(tt.types) do
        if not used[ty] then -- luacheck: ignore 542
            -- no unit names it
        elseif desc.tag == 'struct' then
            tables[#tables + 1] = ty
            local span = src.spans[desc.class]
            spans[ty] = span
            local fields = {}
            for i, f in ipairs(desc.fields) do
                fields[i] = arena.add_core(core, { tag = 'VarDecl', name = M.field(tt, ty, f.name), sort = M.sort(tt, f.type) }, span)
            end
            local record = { tag = 'RecordDecl', name = M.sort(tt, ty), ctor = M.ctor(tt, ty), fields = fields }
            decls[#decls + 1] = arena.add_core(core, record, span)
        elseif typetab.has_elems(tt, ty) then
            tables[#tables + 1] = ty
            spans[ty] = desc.tag == 'seq' and src.spans[desc.node] or used[ty]
            -- Seqs of `int53`, `Int`, `Nat` and `uint8` and strings share a sort
            local sort = M.sort(tt, ty)
            if not sorts[sort] then
                sorts[sort] = true
                declare_seq({ core = core, span = spans[ty] }, decls, tt, ty)
            end
            if desc.tag == 'seq' and desc.elem == typetab.STRING and not joins[sort] then
                joins[sort] = true
                declare_join({ core = core, span = spans[ty] }, decls, tt, ty)
            end
        elseif desc.tag == 'opaque' then
            decls[#decls + 1] = arena.add_core(core, { tag = 'SortDecl', name = M.sort(tt, ty) }, src.spans[desc.node])
        end
    end
    for _, ty in ipairs(tables) do
        local c = { core = core, span = spans[ty] }
        if M.has_fact(tt, ty, true) then
            predicate(c, decls, tt, ty, true)
        end
        if typetab.holds_length(tt, ty) and M.has_fact(tt, ty, false) then
            predicate(c, decls, tt, ty, false)
        end
    end
    --- @type table<string, boolean>
    local literals = {}
    for id, n in ipairs(src.nodes) do
        local ty = typeinfo.types[id]
        local opaque = n.tag == 'Literal' and ty ~= nil and typetab.is_opaque(tt, ty)
        local str = n.tag == 'Literal' and ty == typetab.STRING
        local name = (opaque or str) and M.literal(tt, assert(ty), n.text) or nil
        if name ~= nil and not literals[name] then
            literals[name] = true
            local c = { core = core, span = src.spans[id] }
            if str then
                string_literal(c, decls, tt, n.text)
            else
                fun(c, decls, name, {}, M.sort(tt, assert(ty)))
            end
        end
    end
    return decls
end

return M
