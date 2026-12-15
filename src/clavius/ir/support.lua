-- What Clavius verifies: the node kinds, operators, types, directives and library functions that marked
-- code may use. Marked code is a `---@clavius begin` … `end` region or a function marked `---@clavius`.
-- Anything else is reported as unsupported, or as banned when it is listed here among the features that
-- verified code must never use.

local M = {}

--- Source kinds that marked code may use.
--- @type table<string, boolean>
M.KINDS = {
    ClvRegion = true,
    Block = true,
    Local = true,
    LocalFunction = true,
    Function = true,
    Return = true,
    While = true,
    Repeat = true,
    Fornum = true,
    Forin = true,
    Break = true,
    Set = true,
    Call = true,
    If = true,
    IfArm = true,
    Binder = true,
    Id = true,
    Literal = true,
    BinOp = true,
    UnOp = true,
    Paren = true,
    Table = true,
    TableField = true,
    Index = true,
    ClvSpec = true,
    ClvLemma = true,
    ClvProof = true,
    ClvGhost = true,
    ClvAssert = true,
    ClvAssume = true,
}

--- The loop kinds.
--- @type table<string, boolean>
M.LOOPS = { While = true, Repeat = true, Fornum = true, Forin = true }

--- Source kinds that marked code must never use.
--- @type table<string, boolean>
M.BANNED_KINDS = { Goto = true, Label = true }

--- Binary operators that marked code may use.
--- @type table<string, boolean>
M.BINOPS = {
    add = true,
    sub = true,
    mul = true,
    mod = true,
    concat = true,
    eq = true,
    ne = true,
    lt = true,
    le = true,
    gt = true,
    ge = true,
    ['and'] = true,
    ['or'] = true,
}

--- Unary operators that marked code may use.
--- @type table<string, boolean>
M.UNOPS = { unm = true, ['not'] = true, len = true }

--- The arithmetic binary operators, which take and give integers.
--- @type table<string, boolean>
M.ARITH = { add = true, sub = true, mul = true, mod = true }

--- The binary operators that give booleans: the comparisons, `and` and `or`.
--- @type table<string, boolean>
M.BOOLEAN_BINOPS = { eq = true, ne = true, lt = true, le = true, gt = true, ge = true, ['and'] = true, ['or'] = true }

--- Source kinds that hold ghost code.
--- @type table<string, boolean>
M.GHOST_CODE = { ClvSpec = true, ClvLemma = true, ClvProof = true, ClvGhost = true, ClvAssert = true, ClvAssume = true }

--- Statement kinds that a spec function's body may hold, since the body is one term.
--- @type table<string, boolean>
M.SPEC_STATEMENTS = { If = true, Local = true, Return = true, Block = true }

--- Primitive types that marked code may use.
--- @type table<string, boolean>
M.TYPES = { int53 = true, boolean = true, string = true }

--- Library functions that marked code may call and that Clavius encodes itself rather than by a spec, and
--- `assume`, which only proof code may call.
--- @type table<string, boolean>
M.CALLS = { assert = true, assume = true, error = true }

--- The fewest and most arguments that a call of a function may pass.
--- @class FunctionArityLimit
--- @field min integer
--- @field max integer|nil nil for any number

--- The `table` functions that exec code may call and that Clavius encodes itself for now, since their specs
--- take Seqs of any element type. A run has those that the shipped specs declare.
--- @type table<string, FunctionArityLimit>
M.TABLE_FUNCTIONS = {
    ['table.insert'] = { min = 2, max = 3 },
    ['table.remove'] = { min = 1, max = 2 },
    ['table.maxn'] = { min = 1, max = 1 },
    ['table.concat'] = { min = 1, max = 4 },
}

--- The library table whose functions a string's methods are: `s:sub(i)` is `string.sub(s, i)`.
M.STRING_METHODS = 'string'

--- The functions on strings that exec code may call and that Clavius encodes itself, since no spec can
--- type their arguments. A run has those that the shipped specs declare.
--- @type table<string, FunctionArityLimit>
M.STRING_BUILTINS = {
    ['string.char'] = { min = 0, max = nil },
    ['string.format'] = { min = 1, max = nil },
    tostring = { min = 1, max = 1 },
}

--- The function that exec code may call and that Clavius encodes itself, since it takes any number of
--- values. A run has it when the shipped specs declare it.
M.PRINT = 'print'

--- The library function whose call `math.floor(a / b)` is integer division rather than a call.
M.FLOORDIV = 'math.floor'

--- Directive kinds that a function in a `---@meta` file may have.
--- @type table<string, boolean>
M.META_DIRECTIVES = {
    ClvPre = true,
    ClvPost = true,
    ClvParam = true,
    ClvReturn = true,
    ClvMut = true,
    ClvFrozen = true,
    ClvExtern = true,
    ClvNoCallback = true,
    ClvMayRaise = true,
}

--- The spec functions that Clavius provides, which spec and proof code may call where no local of the
--- same name, or of the name before the dot, is in scope.
--- @type table<string, boolean>
M.PRELUDE = {
    forall = true,
    exists = true,
    implies = true,
    trigger = true,
    choose = true,
    generalize = true,
    old = true,
    ['Seq.push'] = true,
    ['Seq.update'] = true,
    ['Seq.sub'] = true,
    ['Seq.concat'] = true,
    ['Seq.count'] = true,
    ['Seq.perm'] = true,
    ['Seq.drop_last'] = true,
    ['Seq.last'] = true,
    ['Str.len'] = true,
    ['Str.byte'] = true,
    ['Str.sub'] = true,
    ['Str.bytes'] = true,
    ['Str.join'] = true,
}

--- The prelude's functions on Seqs, by the number of arguments each takes.
--- @type table<string, integer>
M.SEQ_FUNCTIONS = {
    ['Seq.push'] = 2,
    ['Seq.update'] = 3,
    ['Seq.sub'] = 3,
    ['Seq.concat'] = 2,
    ['Seq.count'] = 2,
    ['Seq.perm'] = 2,
    ['Seq.drop_last'] = 1,
    ['Seq.last'] = 1,
}

--- The prelude's functions on strings, by the number of arguments each takes.
--- @type table<string, integer>
M.STRING_FUNCTIONS = {
    ['Str.len'] = 1,
    ['Str.byte'] = 2,
    ['Str.sub'] = 3,
    ['Str.bytes'] = 1,
    ['Str.join'] = 2,
}

--- The prelude functions that bind their function's parameters as bound variables, so each call has a
--- trigger.
--- @type table<string, boolean>
M.BINDING = { forall = true, exists = true, choose = true, generalize = true }

--- Directive kinds that marked code may use above a function.
--- @type table<string, boolean>
M.FUNCTION_DIRECTIVES = {
    ClvMarker = true,
    ClvUnsafe = true,
    ClvPre = true,
    ClvPost = true,
    ClvParam = true,
    ClvReturn = true,
    ClvDecrease = true,
    ClvRevealWithFuel = true,
    ClvProofBy = true,
    ClvMut = true,
    ClvMove = true,
    ClvFrozen = true,
}

--- Directive kinds that a spec function may have.
--- @type table<string, boolean>
M.SPEC_DIRECTIVES = { ClvParam = true, ClvReturn = true, ClvDecrease = true }

--- Directive kinds that a lemma may have.
--- @type table<string, boolean>
M.LEMMA_DIRECTIVES = {
    ClvParam = true,
    ClvReturn = true,
    ClvPre = true,
    ClvPost = true,
    ClvDecrease = true,
    ClvRevealWithFuel = true,
    ClvProofBy = true,
}

--- Directive kinds that only trusted functions may have: `---@extern` and `---@unsafe` ones.
--- @type table<string, boolean>
M.TRUST_FLAGS = { ClvNoCallback = true, ClvMayRaise = true }

--- Directive kinds that marked code may use above a loop.
--- @type table<string, boolean>
M.LOOP_DIRECTIVES = { ClvInvariant = true, ClvDecrease = true }

--- The tag after `---@` of each directive kind.
--- @type table<string, string>
M.DIRECTIVE_TAGS = {
    ClvMarker = 'clavius',
    ClvUnsafe = 'unsafe',
    ClvPre = 'pre',
    ClvPost = 'post',
    ClvParam = 'param',
    ClvReturn = 'return',
    ClvDecrease = 'decrease',
    ClvInvariant = 'invariant',
    ClvMut = 'mut',
    ClvMove = 'move',
    ClvFrozen = 'frozen',
    ClvLen = 'len',
    ClvDisjoint = 'disjoint',
    ClvEntry = 'entry',
    ClvExtern = 'extern',
    ClvNoCallback = 'no_callback',
    ClvMayRaise = 'may_raise',
    ClvRlimit = 'rlimit',
    ClvProofBy = 'proof_by',
    ClvRevealWithFuel = 'reveal_with_fuel',
    ClvModuleInvariant = 'module_invariant',
    ClvClosureInvariant = 'closure_invariant',
    ClvType = 'type',
    ClvClass = 'class',
    ClvField = 'field',
    ClvAlias = 'alias',
    ClvEnum = 'enum',
    ClvGeneric = 'generic',
    ClvCast = 'cast',
    ClvAs = 'as',
    ClvVararg = 'vararg',
    ClvOverload = 'overload',
    ClvOperator = 'operator',
    ClvMeta = 'meta',
    ClvModule = 'module',
}

--- Globals and library functions that marked code must never use.
--- @type table<string, boolean>
M.BANNED = {
    pcall = true,
    xpcall = true,
    load = true,
    loadstring = true,
    loadfile = true,
    dofile = true,
    getfenv = true,
    setfenv = true,
    rawget = true,
    rawset = true,
    rawequal = true,
    getmetatable = true,
    collectgarbage = true,
    gcinfo = true,
    module = true,
    newproxy = true,
    debug = true,
    coroutine = true,
    _G = true,
    ['table.getn'] = true,
    ['table.foreach'] = true,
    ['table.foreachi'] = true,
    ['table.move'] = true,
}

--- Every global that LuaJIT 2.1 defines.
--- @type table<string, boolean>
M.GLOBALS = {
    _G = true,
    _VERSION = true,
    assert = true,
    bit = true,
    collectgarbage = true,
    coroutine = true,
    debug = true,
    dofile = true,
    error = true,
    gcinfo = true,
    getfenv = true,
    getmetatable = true,
    io = true,
    ipairs = true,
    jit = true,
    load = true,
    loadfile = true,
    loadstring = true,
    math = true,
    module = true,
    newproxy = true,
    next = true,
    os = true,
    package = true,
    pairs = true,
    pcall = true,
    print = true,
    rawequal = true,
    rawget = true,
    rawset = true,
    require = true,
    select = true,
    setfenv = true,
    setmetatable = true,
    string = true,
    table = true,
    tonumber = true,
    tostring = true,
    type = true,
    unpack = true,
    xpcall = true,
}

--- What a global name is to marked code:
--- - `supported`: a function in `CALLS`;
--- - `banned`: a feature that verified code must never use, such as `pcall` or `debug.traceback`;
--- - `library`: a part of the library that Clavius has no rule for, such as `print` or `math.floor`;
--- - `global`: a global outside the library. Verified code must never use one.
--- @alias GlobalUse 'supported' | 'banned' | 'library' | 'global'

--- Returns the name that `id` would give a global, as its base and its path: `print` and `print` for an
--- Id, or `math` and `math.floor` for a field of one. Returns nil for any other expression. Whether the
--- base is a local instead is for `resolve` to decide.
--- @param src SrcArena
--- @param id NodeId
--- @return string|nil base
--- @return string|nil path
function M.global_path(src, id)
    local n = src.nodes[id]
    if n.tag == 'Id' then
        return n.name, n.name
    elseif n.tag == 'Index' then
        local obj = src.nodes[n.obj]
        local key = src.nodes[n.key]
        if obj.tag == 'Id' and key.tag == 'Literal' and key.kind == 'string' then
            return obj.name, ('%s.%s'):format(obj.name, key.text)
        end
    end
    return nil, nil
end

--- Returns the arguments of a call in the order its callee's parameters take them: a method call
--- `s:f(a)` passes its receiver `s` first.
--- @param call SrcCall
--- @return NodeId[]
function M.call_args(call)
    if call.method == nil then
        return call.args
    end
    local out = { call.func }
    for i, a in ipairs(call.args) do
        out[i + 1] = a
    end
    return out
end

--- Returns the declaration among `declared` that a call with `count` arguments calls: the one with as
--- many parameters, or nil when none has.
--- @param src SrcArena
--- @param declared NodeId[] the Function nodes of a name in the `---@meta` files
--- @param count integer
--- @return NodeId|nil
function M.declaration(src, declared, count)
    for _, d in ipairs(declared) do
        local fn = src.nodes[d] --[[@as SrcFunction]]
        if not fn.vararg and #fn.params == count then
            return d
        end
    end
    return nil
end

--- What the argument of a directive of `string.format` must be:
--- - `int53`: `%d %i %u %c %o %x %X`, and `%a %A %e %E %f %F %g %G`, which print an integer as a float;
--- - `printable`: `%s %q`, a string, `int53` or boolean.
--- @alias FormatArg 'int53' | 'printable'

-- the argument of each conversion character
--- @type table<string, FormatArg>
local FORMAT_ARGS = {
    d = 'int53',
    i = 'int53',
    u = 'int53',
    c = 'int53',
    o = 'int53',
    x = 'int53',
    X = 'int53',
    a = 'int53',
    A = 'int53',
    e = 'int53',
    E = 'int53',
    f = 'int53',
    F = 'int53',
    g = 'int53',
    G = 'int53',
    s = 'printable',
    q = 'printable',
}

--- Returns the argument that each directive of the format string `text` takes, in order, or nil when a
--- directive is invalid. A directive is `%`, any flags of `-+ #0`, a width and a precision of at most
--- two digits each, and a conversion character. `%%` takes none.
--- @param text string
--- @return FormatArg[]|nil
function M.format_args(text)
    local out = {}
    local p = 1
    while p <= #text do
        if text:sub(p, p) ~= '%' then
            p = p + 1
        elseif text:sub(p + 1, p + 1) == '%' then
            p = p + 2
        else
            -- the conversion follows the flags, the width and the precision
            local conv = assert(text:match('^%%[-+ #0]*%d?%d?()', p))
            if text:sub(conv, conv) == '.' then
                conv = assert(text:match('^%.%d?%d?()', conv))
            end
            local arg = FORMAT_ARGS[text:sub(conv, conv)]
            if arg == nil then
                return nil
            end
            out[#out + 1] = arg
            p = conv + 1
        end
    end
    return out
end

--- If `call` has the form `f(a / b)`, returns the `/` node, looking through parentheses. Whether `f` is
--- `math.floor` is for `resolve` to decide.
--- @param src SrcArena
--- @param call SrcCall
--- @return NodeId|nil
function M.floordiv_arg(src, call)
    if call.method ~= nil or #call.args ~= 1 then
        return nil
    end
    local id = call.args[1]
    local n = src.nodes[id]
    while n.tag == 'Paren' do
        id = n.expr
        n = src.nodes[id]
    end
    if n.tag == 'BinOp' and n.op == 'div' then
        return id
    end
    return nil
end

--- Returns whether two expressions name the same place by the same spelling: a name, or the same field
--- or index of the same place, with literal or named keys.
--- @param src SrcArena
--- @param a NodeId
--- @param b NodeId
--- @decrease a
--- @return boolean
local function same_spelling(src, a, b)
    local x = src.nodes[a]
    local y = src.nodes[b]
    if x.tag ~= y.tag then
        return false
    elseif x.tag == 'Id' then
        return x.name == y.name
    elseif x.tag == 'Literal' then
        return x.kind == y.kind and x.text == y.text
    elseif x.tag == 'Index' then
        local index = y --[[@as SrcIndex]]
        return same_spelling(src, x.obj, index.obj) and same_spelling(src, x.key, index.key)
    end
    return false
end

--- Says which Seq idiom an assignment of `value` to the target `target` is: `t[#t + 1] = v` is a push, and
--- `t[#t] = nil` a pop. Returns nil for any other assignment.
--- @param src SrcArena
--- @param target NodeId
--- @param value NodeId
--- @return 'push'|'pop'|nil
function M.seq_idiom(src, target, value)
    local t = src.nodes[target]
    if t.tag ~= 'Index' then
        return nil
    end
    local key = src.nodes[t.key]
    local len = key
    if key.tag == 'BinOp' and key.op == 'add' then
        local one = src.nodes[key.rhs]
        len = (one.tag == 'Literal' and one.kind == 'number' and one.text == '1') and src.nodes[key.lhs] or key
    end
    if len.tag ~= 'UnOp' or len.op ~= 'len' or not same_spelling(src, len.arg, t.obj) then
        return nil
    elseif len ~= key then
        return 'push'
    end
    local v = src.nodes[value]
    return (v.tag == 'Literal' and v.kind == 'nil') and 'pop' or nil
end

--- Says what a global, or a field of one, is to marked code.
--- @param base string the global's name
--- @param path string `base`, or `base.field` for a field such as `math.floor`
--- @return GlobalUse
function M.global_use(base, path)
    if M.CALLS[path] then
        return 'supported'
    elseif M.BANNED[base] or M.BANNED[path] then
        return 'banned'
    elseif M.GLOBALS[base] then
        return 'library'
    end
    return 'global'
end

return M
