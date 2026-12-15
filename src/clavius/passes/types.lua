-- The types pass: the type of every expression and local in marked code and in contracts. A number
-- literal's type comes from its spelling, a local's from its `---@type` or its initializer, and a
-- parameter's and a function's value from its `---@param` and `---@return`. A table constructor's
-- type, a class or a Seq, comes from where its value goes: a `---@type`, a parameter, a field, a
-- return, the other side of `==` or a `Seq` function's argument. `T[]` and `Seq<T>` are one type,
-- which messages write `T[]`. A string is a value whose bytes are `uint8`s, and spec code reads it
-- through the `Str` functions. Arithmetic in spec and proof code, which never runs, is exact and
-- gives an `Int`. A ghost local with an integer initializer is an `Int` too. Integer types convert
-- into each other, and `elaborate` checks where a value narrows. A type that Clavius can't
-- verify is opaque, such as `thread`: code may hold and pass its values, but not read what they hold.

local arena = require 'clavius.ir.arena'
local diag = require 'clavius.ir.diag'
local source_nodes = require 'clavius.ir.source_nodes'
local support = require 'clavius.ir.support'
local typetab = require 'clavius.ir.typetab'

--- What a node does, when its kind doesn't say. `types` records it, and later passes read it.
--- - `call`: a call of a local, library or host function;
--- - `int.floordiv`: `math.floor(a / b)` on `int53` operands;
--- - `int.mod`: `a % b` on `int53` operands, with Lua's floored semantics;
--- - `seq.len`: `#t` on a Seq, or `#s` on a string;
--- - `seq.at`: `t[i]`, an element of a Seq;
--- - `str.concat`: `a .. b` on strings;
--- - `str.fresh`: `a .. b` with an integer operand, which gives a string with no content spec;
--- - `string.char`, `string.format`, `tostring` and `print`: those functions, built in;
--- - `table.insert`, `table.remove`, `table.maxn` and `table.concat`: those functions on a Seq.
--- @class ResolvedOp
--- @field op 'call' | 'int.floordiv' | 'int.mod' | 'seq.len' | 'seq.at' | 'str.concat' | 'str.fresh' | 'string.char' | 'string.format' | 'tostring' | 'print' | 'table.insert' | 'table.remove' | 'table.maxn' | 'table.concat'
--- @field callee NodeId|nil for a call, the Function node it calls
--- @field trusted boolean for a call, whether the callee is `---@unsafe` or in a `---@meta` file

--- @class TypeInfo
--- @field types table<NodeId, TypeId> the type of each expression and Binder in marked code and contracts, of each function's ClvReturn, and of the value of each quantifier's Function
--- @field ops table<NodeId, ResolvedOp> the operation of each call, `%` and integer division
--- @field methods table<NodeId, boolean> the method calls `x:f(...)`

--- @class TypesState
--- @field src SrcArena
--- @field res Resolution
--- @field tt TypeTab
--- @field out TypeInfo
--- @field diags Diag[]
--- @field result NodeId|nil the ClvReturn of the function whose body is being typed
--- @field consts Constexprs|nil the constants' values, which a `---@meta` file has none of
--- @field iface Interface|nil the `---@meta` files' declarations
--- @field ghost boolean whether spec or proof code is being typed
--- @field classes table<string, NodeId[]> the ClvClass nodes of each class name
--- @field class_types table<NodeId, TypeId|false> the type of each class resolved so far, or false for one reported
--- @field resolving NodeId[] the classes whose fields are being resolved, outermost first
--- @field recursive table<NodeId, NodeId> each class in a field cycle, and the type node that closes the cycle

local M = {}

local ORDER = { lt = true, le = true, gt = true, ge = true }

--- Returns the type that a number literal's spelling gives it: `int53` for a decimal or hexadecimal
--- integer within ±2^53 with no suffix, `int64` for `LL`, `uint64` for `ULL`, `complex` for `i`, and
--- `float64` for everything else. That includes integers beyond ±2^53, since LuaJIT rounds them.
--- @param text string
--- @return string
function M.number_type(text)
    local t = text:lower()
    if t:sub(-1) == 'i' then
        return 'complex'
    elseif t:sub(-3) == 'ull' or t:sub(-3) == 'llu' then
        return 'uint64'
    elseif t:sub(-2) == 'll' then
        return 'int64'
    end
    local digits = t:match '^0x(%x+)$'
    local limit = typetab.INT53_MAX_HEX
    if digits == nil then
        digits = t:match '^(%d+)$'
        limit = typetab.INT53_MAX
    end
    if digits == nil then
        return 'float64'
    end
    digits = digits:gsub('^0+', '')
    -- digit strings of the same length compare like their values
    if #digits < #limit or (#digits == #limit and digits <= limit) then
        return 'int53'
    end
    return 'float64'
end

--- @param st TypesState
--- @param code DiagCode
--- @param id NodeId
--- @param args string[]
--- @param related NodeId[]|nil the other nodes it points at
--- @mut st
local function report(st, code, id, args, related)
    st.diags[#st.diags + 1] = diag.at_node(code, id, args, related)
end

--- Requires `id`, whose type is `ty`, to be an integer.
--- @param st TypesState
--- @param id NodeId
--- @param ty TypeId|nil
--- @mut st
--- @return boolean
local function want_int(st, id, ty)
    if ty ~= nil and not typetab.INTEGERS[ty] then
        report(st, 'E-type-mismatch', id, { 'int53', typetab.text(st.tt, ty) })
    end
    return ty ~= nil and typetab.INTEGERS[ty] == true
end

--- Reports that `id` has type `found` where one of type `want` is expected.
--- @param st TypesState
--- @param id NodeId
--- @param want TypeId
--- @param found TypeId
--- @mut st
local function mismatch(st, id, want, found)
    report(st, 'E-type-mismatch', id, { typetab.text(st.tt, want), typetab.text(st.tt, found) })
end

--- Returns whether a value of type `value` may go where one of type `want` is expected: one of the same
--- type, or any integer where an integer is expected.
--- @param want TypeId
--- @param value TypeId
--- @return boolean
local function fits(want, value)
    return want == value or (typetab.INTEGERS[want] == true and typetab.INTEGERS[value] == true)
end

--- Requires `id`, whose type is `ty`, to be a `boolean`. Conditions and the operands of `and`, `or` and
--- `not` must be booleans.
--- @param st TypesState
--- @param id NodeId
--- @param ty TypeId|nil
--- @mut st
--- @return boolean
local function want_bool(st, id, ty)
    if ty ~= nil and ty ~= typetab.BOOLEAN then
        report(st, 'E-unsupported-feature', id, { 'truthiness' })
    end
    return ty == typetab.BOOLEAN
end

--- Returns a type expression as it would be written: for messages, and as the name of an opaque type,
--- which tells it apart from the others.
--- @param st TypesState
--- @param id NodeId
--- @decrease id
--- @return string
local function type_text(st, id)
    --- @param ids NodeId[]
    --- @param sep string
    --- @return string
    local function join(ids, sep)
        local parts = {}
        for i, kid in ipairs(ids) do
            parts[i] = type_text(st, kid)
        end
        return table.concat(parts, sep)
    end

    local n = st.src.nodes[id]
    if n.tag == 'ClvTypeName' or n.tag == 'ClvTypeGeneric' then
        return n.name
    elseif n.tag == 'ClvTypeLiteral' then
        return n.kind == 'string' and ('%q'):format(n.text) or n.text
    elseif n.tag == 'ClvTypeCode' then
        return (n.pattern or '%s'):format(('`%s`'):format(n.text))
    elseif n.tag == 'ClvTypeApply' then
        return ('%s<%s>'):format(type_text(st, n.base), join(n.args, ', '))
    elseif n.tag == 'ClvTypeArray' then
        return type_text(st, n.elem) .. '[]'
    elseif n.tag == 'ClvTypeUnion' then
        return join(n.members, ' | ')
    elseif n.tag == 'ClvTypeOptional' then
        return type_text(st, n.inner) .. '?'
    elseif n.tag == 'ClvTypeFun' then
        local generics = #n.generics > 0 and ('<%s>'):format(join(n.generics, ', ')) or ''
        local returns = #n.returns > 0 and (': ' .. join(n.returns, ', ')) or ''
        return ('%sfun%s(%s)%s'):format(n.async and 'async ' or '', generics, join(n.params, ', '), returns)
    elseif n.tag == 'ClvTypeParam' then
        local name = n.name .. (n.optional and '?' or '')
        return n.type and ('%s: %s'):format(name, type_text(st, n.type)) or name
    elseif n.tag == 'ClvTypeReturn' then
        return n.name and ('%s: %s'):format(n.name, type_text(st, n.type)) or type_text(st, n.type)
    elseif n.tag == 'ClvTypeTable' then
        return ('{ %s }'):format(join(n.fields, ', '))
    elseif n.tag == 'ClvTypeField' then
        local key = n.key and ('[%s]'):format(type_text(st, n.key)) or assert(n.name)
        return ('%s%s: %s'):format(key, n.optional and '?' or '', type_text(st, n.type))
    end
    local tuple = n --[[@as SrcClvTypeTuple]]
    return ('[%s]'):format(join(tuple.items, ', '))
end

--- Reports that `id` uses a value of the opaque type `ty` in a way that needs to know what the value is:
--- an opaque class's value by the feature that makes the class opaque.
--- @param st TypesState
--- @param id NodeId
--- @param ty TypeId
--- @mut st
local function opaque_use(st, id, ty)
    local desc = st.tt.types[ty] --[[@as TypeOpaque]]
    if desc.feature ~= nil then
        report(st, 'E-unsupported-feature', id, { desc.feature }, { assert(desc.at) })
    else
        report(st, 'E-unsupported-type', id, { desc.name })
    end
end

--- Returns whether a class block has a `---@frozen` with no name, which freezes the whole class.
--- @param st TypesState
--- @param n SrcClvClass
--- @return boolean
local function freezes_class(st, n)
    for _, d in ipairs(n.frozen) do
        local dn = st.src.nodes[d] --[[@as SrcClvFrozen]]
        if #dn.names == 0 then
            return true
        end
    end
    return false
end

--- Checks the `---@frozen` lines of a class block, and marks the fields they name in `fields`: each
--- names a field of the class once, and one with no name is for the class, which `freezes_class`
--- reads. A field that the class's type has must hold a table. Returns whether they are fine.
--- @param st TypesState
--- @param n SrcClvClass
--- @param fields TypeField[]
--- @mut st, fields
--- @return boolean
local function frozen_fields(st, n, fields)
    --- @type table<string, boolean>
    local named = {}
    for _, f in ipairs(n.fields) do
        local fn = st.src.nodes[f] --[[@as SrcClvField]]
        if fn.name ~= nil then
            named[fn.name] = true
        end
    end
    local ok = true
    --- @type table<string, NodeId>
    local first = {} -- the name, or '' for none, of each `---@frozen` so far
    for _, d in ipairs(n.frozen) do
        local names = (st.src.nodes[d] --[[@as SrcClvFrozen]]).names
        -- '' stands for the class
        local keys = #names > 0 and names or { '' }
        for _, name in ipairs(keys) do
            if first[name] ~= nil then
                report(st, 'E-misplaced-directive', d, { 'repeated-frozen' }, { first[name] })
                ok = false
            elseif name ~= '' and not named[name] then
                report(st, 'E-misplaced-directive', d, { 'no-such-field' })
                ok = false
            end
            first[name] = first[name] or d
            for _, f in ipairs(fields) do
                if f.name == name and not typetab.is_table(st.tt, f.type) then
                    report(st, 'E-misplaced-directive', d, { 'frozen-value' })
                    ok = false
                elseif f.name == name then
                    f.frozen = true
                end
            end
        end
    end
    return ok
end

--- Forward declaration.
local declared

--- Returns the type of the class `name`, which the type node `at` names, and resolves its fields the
--- first time. A class whose name another class has, or with a field that is repeated or of a type that
--- can't be used, is reported and gives nil. A class that can't be a Struct is opaque. Class names may
--- hold dots, and field names are Lua names.
--- @param st TypesState
--- @param name string
--- @param at NodeId
--- @mut st
--- @return TypeId|nil
local function class_type(st, name, at)
    local decls = st.classes[name]
    local id = decls[1]
    for i, r in ipairs(st.resolving) do
        if r == id then
            -- every class from here up leads back to itself
            for k = i, #st.resolving do
                st.recursive[st.resolving[k]] = st.recursive[st.resolving[k]] or at
            end
            local frozen = freezes_class(st, st.src.nodes[id] --[[@as SrcClvClass]])
            return typetab.opaque_class(st.tt, id, name, 'recursive-class', at, frozen)
        end
    end
    if st.class_types[id] ~= nil then
        return st.class_types[id] or nil
    end
    st.resolving[#st.resolving + 1] = id

    local n = st.src.nodes[id] --[[@as SrcClvClass]]
    local ok = true
    for i = 2, #decls do
        report(st, 'E-misplaced-directive', decls[i], { 'repeated-class' }, { id })
        ok = false
    end
    -- the first feature that makes it opaque, and the node that has it
    --- @type string|nil
    local feature = nil
    local feature_at = id
    if #n.generics > 0 then
        feature = 'generic-class'
    elseif #n.parents > 0 then
        feature = 'class-parent'
    elseif not name:match '^[%a_][%w_.]*$' then
        feature = 'class-name-chars'
    end
    --- @type TypeField[]
    local fields = {}
    --- @type table<string, NodeId>
    local seen = {} -- field name -> its first ClvField
    for _, f in ipairs(n.fields) do
        local fn = st.src.nodes[f] --[[@as SrcClvField]]
        --- @type string|nil
        local unsupported = nil
        if fn.key ~= nil then
            unsupported = 'key-field'
        elseif fn.optional then
            unsupported = 'optional-field'
        elseif not assert(fn.name):match '^[%a_][%w_]*$' then
            unsupported = 'field-name-chars'
        elseif seen[fn.name] then
            report(st, 'E-misplaced-directive', f, { 'repeated-field' }, { seen[fn.name] })
            ok = false
        else
            seen[fn.name] = f
            local ty = declared(st, fn.type, 'exec')
            if ty == nil then
                ok = false
            else
                fields[#fields + 1] = { name = assert(fn.name), type = ty, frozen = false }
            end
        end
        if unsupported ~= nil and feature == nil then
            feature, feature_at = unsupported, f
        end
    end
    st.resolving[#st.resolving] = nil
    ok = frozen_fields(st, n, fields) and ok
    local frozen = freezes_class(st, n)
    --- @type TypeId|nil
    local ty = nil
    if ok and feature ~= nil then
        ty = typetab.opaque_class(st.tt, id, name, feature, feature_at, frozen)
    elseif ok and st.recursive[id] ~= nil then
        ty = typetab.opaque_class(st.tt, id, name, 'recursive-class', st.recursive[id], frozen)
    elseif ok then
        ty = typetab.intern(st.tt, { tag = 'struct', name = name, class = id, fields = fields, frozen = frozen })
    end
    st.class_types[id] = ty or false
    return ty
end

--- Returns the type that a type expression stands for. One that Clavius can't verify is opaque, and
--- `Int` and `Nat` in an exec function's signature and a class's fields are reported and give nil.
--- `number` is a `float64`, and `C<…>` is the class `C`'s type.
--- @param st TypesState
--- @param id NodeId
--- @param kind FunctionKind the kind of the function whose signature it is in
--- @mut st
--- @return TypeId|nil
function declared(st, id, kind)
    local n = st.src.nodes[id]
    local scalar = n.tag == 'ClvTypeName' and typetab.scalar(st.tt, n.name) or nil
    local base = n.tag == 'ClvTypeApply' and st.src.nodes[n.base] or nil
    -- `integer` and `number` are LuaLS's spellings of `int53` and `float64`
    if n.tag == 'ClvTypeName' and n.name == 'integer' then
        return typetab.INT53
    elseif n.tag == 'ClvTypeName' and n.name == 'number' then
        return typetab.opaque(st.tt, 'float64', id)
    elseif base ~= nil and base.tag == 'ClvTypeName' and st.classes[base.name] ~= nil then
        -- the arguments are dropped: a class that takes them is opaque, so they would tell nothing
        return class_type(st, base.name, id)
    elseif scalar ~= nil and typetab.GHOST[scalar] and kind == 'exec' then
        report(st, 'E-type-mismatch', id, { 'int53', n.name })
        return nil
    elseif scalar ~= nil then
        return scalar
    elseif n.tag == 'ClvTypeName' and st.classes[n.name] ~= nil then
        return class_type(st, n.name, id)
    end
    local elem_node = nil
    if n.tag == 'ClvTypeArray' then
        elem_node = n.elem
    elseif base ~= nil and #n.args == 1 and base.tag == 'ClvTypeName' then
        elem_node = base.name == 'Seq' and n.args[1] or nil
    end
    if elem_node == nil then
        return typetab.opaque(st.tt, type_text(st, id), id)
    end
    local elem = declared(st, elem_node, kind)
    return elem and typetab.seq(st.tt, elem, id)
end

--- Gives a function's parameters and value their declared types. A parameter with no `---@param` has
--- LuaLS's type `any`, which isn't supported.
--- @param st TypesState
--- @param fn SrcFunction
--- @param kind FunctionKind
--- @mut st
local function signature(st, fn, kind)
    --- @type table<string, NodeId>
    local params = {}
    for _, d in ipairs(fn.directives) do
        local dn = st.src.nodes[d]
        if dn.tag == 'ClvParam' then
            params[dn.name] = dn.type
        end
    end
    for _, p in ipairs(fn.params) do
        local ty_node = params[
            (st.src.nodes[p] --[[@as SrcBinder]]).name
        ]
        if ty_node == nil then
            report(st, 'E-unsupported-type', p, { 'any' })
        else
            st.out.types[p] = declared(st, ty_node, kind)
        end
    end
    local r = arena.directives(st.src, fn, 'ClvReturn')[1]
    if r ~= nil then
        st.out.types[r] = declared(st, (st.src.nodes[r] --[[@as SrcClvReturn]]).type, kind)
    end
    -- a function writes a table it is passed, but an integer or boolean is copied
    for _, d in ipairs(arena.directives(st.src, fn, 'ClvMut')) do
        local mut = st.src.nodes[d] --[[@as SrcClvMut]]
        for _, name in ipairs(mut.names) do
            for _, p in ipairs(fn.params) do
                local ty = st.out.types[p]
                if
                    (st.src.nodes[p] --[[@as SrcBinder]]).name == name
                    and ty ~= nil
                    and not typetab.is_table(st.tt, ty)
                then
                    report(st, 'E-misplaced-directive', d, { 'mut-value' })
                end
            end
        end
    end
    -- only a table is shared, so only one is frozen
    local places = { unpack(fn.params) }
    places[#places + 1] = r
    for _, d in ipairs(arena.directives(st.src, fn, 'ClvFrozen')) do
        local frozen = st.src.nodes[d] --[[@as SrcClvFrozen]]
        for _, name in ipairs(frozen.names) do
            for _, p in ipairs(places) do
                local pn = st.src.nodes[p] --[[@as SrcBinder|SrcClvReturn]]
                local ty = st.out.types[p]
                if st.res.frozen[p] and (pn.name or 'result') == name and ty ~= nil and not typetab.is_table(st.tt, ty) then
                    report(st, 'E-misplaced-directive', d, { 'frozen-value' })
                end
            end
        end
    end
end

--- Forward declarations.
local expression, string_call

--- Returns what the method call `id`, `x:f(...)`, calls: the `---@meta` Function of the `string` function
--- of its name that takes the receiver and as many arguments, or the name of a built-in one. Returns
--- neither after reporting why there is none. `x`, of type `receiver`, should be a string. Its method
--- is exec code.
--- @param st TypesState
--- @param id NodeId
--- @param receiver TypeId|nil
--- @mut st
--- @return NodeId|nil fn_id
--- @return string|nil builtin
local function method_callee(st, id, receiver)
    local n = st.src.nodes[id] --[[@as SrcCall]]
    if receiver == nil then
        return nil
    elseif typetab.is_opaque(st.tt, receiver) then
        opaque_use(st, n.func, receiver)
        return nil
    elseif receiver ~= typetab.STRING then
        report(st, 'E-unsupported-feature', id, { 'method-call' })
        return nil
    end
    local name = ('%s.%s'):format(support.STRING_METHODS, n.method)
    local declarations = st.iface and st.iface.functions[name]
    local fn_id = declarations and support.declaration(st.src, declarations, #n.args + 1)
    -- `string.char` takes no string, so it has no method form
    local builtin = st.iface ~= nil and st.iface.builtins[name] and support.STRING_BUILTINS[name] and name ~= 'string.char'
    if not declarations and not builtin then
        report(st, 'E-unsupported-feature', id, { 'call' })
    elseif st.ghost then
        report(st, 'E-mode', id, { 'ghost-exec-call' })
    elseif builtin then
        st.out.methods[id] = true
        return nil, name
    elseif fn_id == nil then
        report(st, 'E-unsupported-feature', id, { 'call-args' })
    else
        st.out.methods[id] = true
        return fn_id
    end
    return nil
end

--- Types a call of a local, library or host function, or a method call, against the callee's
--- parameters, records the callee, and returns the type of its value: nil when the callee has no
--- `---@return` or there is none. A method call passes its receiver first. A built-in function on
--- strings, which a method call may call, should give a value that is used.
--- @param st TypesState
--- @param id NodeId
--- @param value boolean whether the call's value is used
--- @mut st
--- @decrease id
--- @return TypeId|nil
local function call(st, id, value)
    local n = st.src.nodes[id] --[[@as SrcCall]]
    local args = support.call_args(n)
    --- @type NodeId|nil
    local library = st.res.library[id]
    --- @type NodeId|nil
    local fn_id = library or st.res.functions[st.res.decl[n.func]]
    --- @type TypeId|nil
    local receiver = nil
    if n.method ~= nil then
        receiver = expression(st, n.func)
        local builtin
        library, builtin = method_callee(st, id, receiver)
        if builtin ~= nil and value then
            return string_call(st, id, builtin, true)
        elseif builtin ~= nil then
            report(st, 'E-unsupported-call', id, { builtin })
        end
        fn_id = library
    end
    if fn_id == nil then
        -- a method call with no callee, whose other arguments are typed alone
        for i = 2, #args do
            expression(st, args[i])
        end
        return nil
    end
    local fn = st.src.nodes[fn_id] --[[@as SrcFunction]]
    local trusted = library ~= nil or arena.has_directive(st.src, fn, 'ClvUnsafe')
    st.out.ops[id] = { op = 'call', callee = fn_id, trusted = trusted }
    for i, a in ipairs(args) do
        local want = st.out.types[fn.params[i]]
        local ty = receiver
        if i > 1 or n.method == nil then
            ty = expression(st, a, want)
        end
        if ty ~= nil and want ~= nil and not fits(want, ty) then
            mismatch(st, a, want, ty)
        end
    end
    local r = arena.directives(st.src, fn, 'ClvReturn')[1]
    return r and st.out.types[r]
end

--- The type that a use of a bound variable shows.
--- @alias BinderTypeHint 'int' | 'boolean'

--- The unknown type of a bound variable.
--- @alias BinderTypeUnknown integer

--- What an expression in a quantifier's body is known to be: a type, the unknown type of a bound
--- variable, or nothing.
--- @alias BinderInferredType BinderTypeHint | BinderTypeUnknown | nil

--- The unknown types of a quantifier's bound variables, while its body is read. Unknowns that must be
--- equal are merged, and each merged set has the type of its root. A root is the largest unknown of its
--- set, so following `parent` only ever goes up.
--- @class BinderInference
--- @field unknown table<NodeId, BinderTypeUnknown> the unknown of each bound variable
--- @field parent BinderTypeUnknown[] the unknown each one is merged into, itself at a root
--- @field hint table<BinderTypeUnknown, BinderTypeHint> the type of each root that has one
--- @field locals table<NodeId, BinderInferredType> what each `local` of the body is

--- Returns the root of the unknown `k`, and points every unknown on the way straight at it.
--- @param inf BinderInference
--- @param k BinderTypeUnknown
--- @mut inf
--- @decrease #inf.parent - k
--- @return BinderTypeUnknown
local function find(inf, k)
    if inf.parent[k] ~= k then
        inf.parent[k] = find(inf, inf.parent[k])
    end
    return inf.parent[k]
end

--- Records that `t` must be a `want`. A boolean wins over an integer, so that the use as an integer is
--- the one reported when the body is typed.
--- @param inf BinderInference
--- @param t BinderInferredType
--- @param want BinderTypeHint
--- @mut inf
local function need(inf, t, want)
    if type(t) == 'number' then
        local r = find(inf, t)
        if inf.hint[r] == nil or want == 'boolean' then
            inf.hint[r] = want
        end
    end
end

--- Records that `a` and `b` must have one type.
--- @param inf BinderInference
--- @param a BinderInferredType
--- @param b BinderInferredType
--- @mut inf
local function same(inf, a, b)
    if type(a) == 'number' and type(b) == 'number' then
        local ra = find(inf, a)
        local rb = find(inf, b)
        -- the smaller root goes under the larger
        local lo = math.min(ra, rb)
        local hi = math.max(ra, rb)
        if lo ~= hi then
            local merged = inf.hint[hi] or inf.hint[lo]
            if inf.hint[lo] == 'boolean' then
                merged = 'boolean'
            end
            inf.parent[lo] = hi
            inf.hint[hi] = merged
        end
    elseif type(a) == 'number' and b ~= nil then
        need(inf, a, b --[[@as BinderTypeHint]])
    elseif type(b) == 'number' and a ~= nil then
        need(inf, b, a --[[@as BinderTypeHint]])
    end
end

--- Returns what a value of type `ty` is to the inference: an integer, a boolean or nothing.
--- @param ty TypeId|nil
--- @return BinderTypeHint|nil
local function hint_of(ty)
    if ty == typetab.BOOLEAN then
        return 'boolean'
    elseif ty ~= nil and typetab.INTEGERS[ty] then
        return 'int'
    end
    return nil
end

--- Returns the name of the field that the key `id` of an Index or TableField gives, or nil when it is not
--- a string literal.
--- @param st TypesState
--- @param id NodeId
--- @return string|nil
local function field_name(st, id)
    local key = st.src.nodes[id]
    return (key.tag == 'Literal' and key.kind == 'string') and key.text or nil
end

--- Returns the type that a local, its value on entry `old(p)`, or a field or element below one, was
--- declared with, or nil for any other expression. A quantifier's body is read before it is typed, so
--- this reads only declarations.
--- @param st TypesState
--- @param id NodeId
--- @decrease id
--- @return TypeId|nil
local function declared_type(st, id)
    local n = st.src.nodes[id]
    if n.tag == 'Paren' then
        return declared_type(st, n.expr)
    elseif n.tag == 'Call' and st.res.prelude[id] == 'old' then
        return declared_type(st, n.args[1])
    elseif n.tag == 'Id' then
        local decl = st.res.decl[id]
        return decl and st.out.types[decl]
    elseif n.tag ~= 'Index' then
        return nil
    end
    local obj = declared_type(st, n.obj)
    local name = field_name(st, n.key)
    if obj == nil then
        return nil
    elseif name ~= nil then
        local field = typetab.field(st.tt, obj, name)
        return field and field.type
    end
    return typetab.is_seq(st.tt, obj) and typetab.elem(st.tt, obj) or nil
end

--- Reads the code under `id` in a quantifier's body, records what it needs of the bound variables'
--- types, and returns what it is.
--- @param st TypesState
--- @param id NodeId
--- @param inf BinderInference
--- @mut inf
--- @decrease id
--- @return BinderInferredType
local function infer(st, id, inf)
    local n = st.src.nodes[id]
    if n.tag == 'Paren' then
        return infer(st, n.expr, inf)
    elseif n.tag == 'Literal' and n.kind == 'number' then
        return 'int'
    elseif n.tag == 'Literal' then
        return (n.kind == 'true' or n.kind == 'false') and 'boolean' or nil
    elseif n.tag == 'Id' then
        local decl = st.res.decl[id]
        if decl == nil then
            return nil
        elseif inf.unknown[decl] ~= nil then
            return inf.unknown[decl]
        elseif inf.locals[decl] ~= nil then
            return inf.locals[decl]
        end
        return hint_of(st.out.types[decl])
    elseif n.tag == 'BinOp' and (n.op == 'eq' or n.op == 'ne') then
        same(inf, infer(st, n.lhs, inf), infer(st, n.rhs, inf))
        return 'boolean'
    elseif n.tag == 'BinOp' and n.op == 'concat' then
        -- a string, which is neither an integer nor a boolean
        infer(st, n.lhs, inf)
        infer(st, n.rhs, inf)
        return nil
    elseif n.tag == 'BinOp' then
        local want = (support.ARITH[n.op] or ORDER[n.op]) and 'int' or 'boolean'
        need(inf, infer(st, n.lhs, inf), want)
        need(inf, infer(st, n.rhs, inf), want)
        return support.ARITH[n.op] and 'int' or 'boolean'
    elseif n.tag == 'UnOp' then
        local want = n.op == 'not' and 'boolean' or 'int'
        need(inf, infer(st, n.arg, inf), want)
        return want
    elseif n.tag == 'Index' then
        -- a field or a Seq's element, whose type the declarations give
        infer(st, n.obj, inf)
        if field_name(st, n.key) == nil then
            need(inf, infer(st, n.key, inf), 'int')
        end
        return hint_of(declared_type(st, id))
    elseif n.tag == 'Call' and st.res.prelude[id] == 'trigger' then
        return infer(st, n.args[1], inf)
    elseif n.tag == 'Call' and st.res.prelude[id] == 'implies' then
        for _, a in ipairs(n.args) do
            need(inf, infer(st, a, inf), 'boolean')
        end
        return 'boolean'
    elseif n.tag == 'Call' and st.res.prelude[id] == 'old' then
        -- a table, which is neither an integer nor a boolean
        return nil
    elseif n.tag == 'Call' and support.SEQ_FUNCTIONS[st.res.prelude[id]] then
        -- an index, a bound or an element after the Seq
        local name = st.res.prelude[id]
        local s = declared_type(st, n.args[1])
        local elem = s and typetab.is_seq(st.tt, s) and hint_of(typetab.elem(st.tt, s)) or nil
        for i, a in ipairs(n.args) do
            local t = infer(st, a, inf)
            local index = (name == 'Seq.update' and i == 2) or (name == 'Seq.sub' and i > 1)
            local value = i == #n.args and (name == 'Seq.push' or name == 'Seq.update' or name == 'Seq.count')
            if index then
                need(inf, t, 'int')
            elseif value and elem ~= nil then
                need(inf, t, elem)
            end
        end
        if name == 'Seq.last' then
            return elem
        end
        return (name == 'Seq.count' and 'int') or (name == 'Seq.perm' and 'boolean') or nil
    elseif n.tag == 'Call' and support.STRING_FUNCTIONS[st.res.prelude[id]] then
        -- every argument after the string is an index, but `Str.join`'s separator
        local name = st.res.prelude[id]
        infer(st, n.args[1], inf)
        for i = 2, #n.args do
            local t = infer(st, n.args[i], inf)
            if name ~= 'Str.join' then
                need(inf, t, 'int')
            end
        end
        return (name == 'Str.len' or name == 'Str.byte') and 'int' or nil
    elseif n.tag == 'Call' and st.res.prelude[id] ~= nil then
        -- an inner quantifier, whose own bound variables are typed when it is
        for _, a in ipairs(n.args) do
            infer(st, a, inf)
        end
        return 'boolean'
    elseif n.tag == 'Call' and st.res.decl[n.func] == nil then
        -- a global callee: `assert(c)` or `assume(c)` in a `generalize` body, or an `error`, whose
        -- arguments are literals
        local callee = st.src.nodes[n.func] --[[@as SrcId]]
        if callee.name == 'assert' or callee.name == 'assume' then
            need(inf, infer(st, n.args[1], inf), 'boolean')
        end
        return nil
    elseif n.tag == 'Call' and st.res.functions[st.res.decl[n.func] or 0] ~= nil then
        local fn = st.src.nodes[st.res.functions[st.res.decl[n.func]]] --[[@as SrcFunction]]
        for i, a in ipairs(n.args) do
            local p = fn.params[i]
            local want = p and hint_of(st.out.types[p])
            local t = infer(st, a, inf)
            if want ~= nil then
                need(inf, t, want)
            end
        end
        local r = arena.directives(st.src, fn, 'ClvReturn')[1]
        return r and hint_of(st.out.types[r])
    elseif n.tag == 'Local' then
        for i, name in ipairs(n.names) do
            inf.locals[name] = n.values[i] and infer(st, n.values[i], inf)
        end
        return nil
    elseif n.tag == 'Return' then
        for _, v in ipairs(n.values) do
            need(inf, infer(st, v, inf), 'boolean')
        end
        return nil
    elseif n.tag == 'IfArm' then
        need(inf, infer(st, n.cond, inf), 'boolean')
        infer(st, n.body, inf)
        return nil
    end
    for _, kid in ipairs(source_nodes.children(n)) do
        infer(st, kid, inf)
    end
    return nil
end

--- Forward declaration.
local statement

--- Infers the types of the parameters of a quantifier's or `generalize`'s function literal: a bound
--- variable is a `boolean` when its uses show one and an `Int` otherwise, and one with no such use is
--- reported.
--- @param st TypesState
--- @param fn SrcFunction
--- @mut st
local function infer_binders(st, fn)
    --- @type BinderInference
    local inf = { unknown = {}, parent = {}, hint = {}, locals = {} }
    for k, p in ipairs(fn.params) do
        inf.unknown[p] = k
        inf.parent[k] = k
    end
    infer(st, fn.body, inf)
    for k, p in ipairs(fn.params) do
        local hint = inf.hint[find(inf, k)]
        if hint == nil then
            report(st, 'E-unsupported-type', p, { 'any' })
        else
            st.out.types[p] = hint == 'boolean' and typetab.BOOLEAN or typetab.INT
        end
    end
end

--- Types a call of `forall`, `exists` or `choose`, typing its parameters as `infer_binders` does. The
--- body is spec code whose value is a `boolean`. A spec function passed by name must return a
--- `boolean`, and its parameters' types are the bound variables'. A `choose` has the type of its bound
--- variable, and a quantifier is a `boolean`.
--- @param st TypesState
--- @param id NodeId
--- @mut st
--- @return TypeId|nil
local function quantifier(st, id)
    local n = st.src.nodes[id] --[[@as SrcCall]]
    local fn_id = n.args[1]
    if st.src.nodes[fn_id].tag == 'Id' then
        local spec = st.src.nodes[st.res.functions[st.res.decl[fn_id]]] --[[@as SrcFunction]]
        local r = arena.directives(st.src, spec, 'ClvReturn')[1]
        local ty = r and st.out.types[r]
        if r == nil or (ty ~= nil and ty ~= typetab.BOOLEAN) then
            report(st, 'E-type-mismatch', fn_id, { 'boolean', ty and typetab.text(st.tt, ty) or 'no value' })
            return nil
        elseif st.res.prelude[id] == 'choose' then
            return st.out.types[spec.params[1]]
        end
        return ty
    end

    local fn = st.src.nodes[fn_id] --[[@as SrcFunction]]
    infer_binders(st, fn)
    local result, ghost = st.result, st.ghost
    st.out.types[fn_id] = typetab.BOOLEAN
    st.result, st.ghost = fn_id, true
    statement(st, fn.body)
    st.result, st.ghost = result, ghost
    if st.res.prelude[id] == 'choose' then
        return st.out.types[fn.params[1]]
    end
    return typetab.BOOLEAN
end

--- Types a table constructor whose value goes where one of the class type `want` is expected. Each field
--- of the class needs a value of its type, given once by its name.
--- @param st TypesState
--- @param id NodeId
--- @param want TypeId
--- @mut st
--- @decrease id
--- @return TypeId|nil
local function constructor(st, id, want)
    local n = st.src.nodes[id] --[[@as SrcTable]]
    local class = typetab.text(st.tt, want)
    local ok = true
    --- @type table<string, NodeId>
    local given = {} -- field name -> the TableField that gives it
    for _, f in ipairs(n.fields) do
        local tf = st.src.nodes[f] --[[@as SrcTableField]]
        local name = tf.key and field_name(st, tf.key)
        local field = name and typetab.field(st.tt, want, name)
        if tf.key == nil then
            report(st, 'E-type-mismatch', f, { ('a field of %s'):format(class), 'a value with no key' })
        elseif name == nil then
            report(st, 'E-unsupported-feature', tf.key, { 'computed-key' })
        elseif field == nil then
            report(st, 'E-type-mismatch', tf.key, { ('a field of %s'):format(class), ('`%s`'):format(name) })
        elseif given[name] then
            report(st, 'E-unsupported-feature', f, { 'repeated-key' }, { given[name] })
        else
            given[name] = f
            local ty = expression(st, tf.value, field.type)
            if ty ~= nil and not fits(field.type, ty) then
                mismatch(st, tf.value, field.type, ty)
            end
            ok = ok and ty ~= nil and fits(field.type, ty)
        end
        ok = ok and field ~= nil
    end
    -- after a wrong item, a missing field may only be misspelled there
    local complete = ok
    for _, field in ipairs(st.tt.types[want].fields) do
        if complete and not given[field.name] then
            report(st, 'E-type-mismatch', id, { ('`%s` of %s'):format(field.name, class), 'no value' })
            ok = false
        end
    end
    return ok and want or nil
end

--- Types a table constructor whose value goes where one of the Seq type `want` is expected: its items
--- are the elements in order, each a value of the element type with no key.
--- @param st TypesState
--- @param id NodeId
--- @param want TypeId
--- @mut st
--- @decrease id
--- @return TypeId|nil
local function list(st, id, want)
    local n = st.src.nodes[id] --[[@as SrcTable]]
    local elem = typetab.elem(st.tt, want)
    local ok = true
    for _, f in ipairs(n.fields) do
        local tf = st.src.nodes[f] --[[@as SrcTableField]]
        if tf.key ~= nil then
            report(st, 'E-type-mismatch', tf.key, { ('an item of %s'):format(typetab.text(st.tt, want)), 'a key' })
            ok = false
        else
            local ty = expression(st, tf.value, elem)
            if ty ~= nil and not fits(elem, ty) then
                mismatch(st, tf.value, elem, ty)
            end
            ok = ok and ty ~= nil and fits(elem, ty)
        end
    end
    return ok and want or nil
end

--- Types a call of a `Seq` function of the prelude, and returns its type:
--- - `Seq.count` -> `Int`
--- - `Seq.perm` -> `boolean`
--- - `Seq.last` -> the element type
--- - others -> the type of the first argument
---
--- The first argument is a Seq, an index or a bound is an integer, an element is a value of the element
--- type, and `Seq.concat` and `Seq.perm` take two Seqs of one type.
--- @param st TypesState
--- @param id NodeId
--- @mut st
--- @decrease id
--- @return TypeId|nil
local function seq_function(st, id)
    local n = st.src.nodes[id] --[[@as SrcCall]]
    local name = st.res.prelude[id]
    local s = expression(st, n.args[1])
    if s ~= nil and typetab.is_opaque(st.tt, s) then
        opaque_use(st, n.args[1], s)
        s = nil
    elseif s ~= nil and not typetab.is_seq(st.tt, s) then
        report(st, 'E-type-mismatch', n.args[1], { 'an array', typetab.text(st.tt, s) })
        s = nil
    end
    local ok = s ~= nil
    local two_seqs = name == 'Seq.concat' or name == 'Seq.perm'
    for i = 2, #n.args do
        local a = n.args[i]
        local index = (name == 'Seq.update' and i == 2) or name == 'Seq.sub'
        --- @type TypeId|nil
        local want = nil
        if two_seqs then
            want = s
        elseif s ~= nil and not index then
            want = typetab.elem(st.tt, s)
        end
        local ty = expression(st, a, want)
        if index then
            ok = want_int(st, a, ty) and ok
        elseif ty ~= nil and want ~= nil and not fits(want, ty) then
            mismatch(st, a, want, ty)
            ok = false
        else
            ok = ok and ty ~= nil
        end
    end
    if not ok then
        return nil
    elseif name == 'Seq.count' then
        return typetab.INT
    elseif name == 'Seq.perm' then
        return typetab.BOOLEAN
    elseif name == 'Seq.last' then
        return typetab.elem(st.tt, assert(s))
    end
    return s
end

--- Types a call of a `Str` function of the prelude, and returns its type:
--- - `Str.len(s)` -> `Int`
--- - `Str.byte(s, i)` -> `uint8`
--- - `Str.sub(s, i, j)` -> `string`
--- - `Str.bytes(s)` -> `uint8[]`
--- - `Str.join(t, sep)` -> `string`
---
--- The first argument is a string, and the others are integers, but `Str.join` takes an array of
--- strings and a string.
--- @param st TypesState
--- @param id NodeId
--- @mut st
--- @decrease id
--- @return TypeId|nil
local function string_function(st, id)
    local n = st.src.nodes[id] --[[@as SrcCall]]
    local name = st.res.prelude[id]
    local join = name == 'Str.join'
    local want = join and typetab.seq(st.tt, typetab.STRING, id) or typetab.STRING
    local s = expression(st, n.args[1], want)
    local ok = s == want
    if s ~= nil and typetab.is_opaque(st.tt, s) then
        opaque_use(st, n.args[1], s)
    elseif s ~= nil and not ok then
        mismatch(st, n.args[1], want, s)
    end
    for i = 2, #n.args do
        local ty = expression(st, n.args[i])
        if not join then
            ok = want_int(st, n.args[i], ty) and ok
        elseif ty ~= nil and ty ~= typetab.STRING then
            mismatch(st, n.args[i], typetab.STRING, ty)
            ok = false
        else
            ok = ok and ty ~= nil
        end
    end
    if not ok then
        return nil
    elseif name == 'Str.len' then
        return typetab.INT
    elseif name == 'Str.byte' then
        return typetab.UINT8
    elseif name == 'Str.bytes' then
        return typetab.seq(st.tt, typetab.UINT8, id)
    end
    -- `Str.sub` and `Str.join`
    return typetab.STRING
end

--- Returns whether a value of type `ty` prints as a string with `tostring` and `%s`: an integer, a
--- boolean or a string.
--- @param ty TypeId
--- @return boolean
local function printable(ty)
    return typetab.INTEGERS[ty] == true or ty == typetab.BOOLEAN or ty == typetab.STRING
end

--- Types the arguments of `string.format(f, ...)`, as call_args gives them, against the directives of its
--- format `f`, a string literal. Its directives should be valid, with an argument after it for each. The
--- arguments past the last directive are ignored. Returns whether they fit.
--- @param st TypesState
--- @param id NodeId the call
--- @param args NodeId[]
--- @param method boolean whether the call is `f:format(...)`, whose receiver is typed
--- @mut st
--- @return boolean
local function format_args(st, id, args, method)
    local f = st.src.nodes[args[1]]
    while f.tag == 'Paren' do
        f = st.src.nodes[f.expr]
    end
    if not method then
        expression(st, args[1])
    end
    local literal = f.tag == 'Literal' and f.kind == 'string'
    local directives = literal and support.format_args(f.text) or nil
    local ok = directives ~= nil and #directives <= #args - 1
    if not literal then
        report(st, 'E-unsupported-feature', id, { 'format' })
    elseif not ok then
        report(st, 'E-format', id, {})
    end
    for i = 2, #args do
        local a = args[i]
        local want = directives and directives[i - 1]
        local ty = expression(st, a)
        if want == 'int53' then
            ok = want_int(st, a, ty) and ok
        elseif want == 'printable' and ty ~= nil and not printable(ty) then
            report(st, 'E-type-mismatch', a, { 'an integer, boolean or string', typetab.text(st.tt, ty) })
            ok = false
        else
            ok = ok and ty ~= nil
        end
    end
    return ok
end

--- Types a call of a built-in function on strings, records its operation, and returns `string`:
--- - `string.char(…)` takes integers, the bytes;
--- - `string.format(f, …)` takes a literal format and an argument for each of its directives;
--- - `tostring(x)` takes an integer, a boolean or a string.
--- @param st TypesState
--- @param id NodeId
--- @param name string the function
--- @param method boolean whether the call is a method call, whose receiver is typed
--- @mut st
--- @decrease id
--- @return TypeId|nil
function string_call(st, id, name, method)
    local n = st.src.nodes[id] --[[@as SrcCall]]
    local args = support.call_args(n)
    local ok = true
    if name == 'string.char' then
        for _, a in ipairs(args) do
            ok = want_int(st, a, expression(st, a)) and ok
        end
    elseif name == 'tostring' then
        local ty = expression(st, args[1])
        if ty ~= nil and not printable(ty) then
            report(st, 'E-type-mismatch', args[1], { 'an integer, boolean or string', typetab.text(st.tt, ty) })
        end
        ok = ty ~= nil and printable(ty)
    else
        ok = format_args(st, id, args, method)
    end
    if not ok then
        return nil
    end
    st.out.ops[id] = {
        op = name --[[@as 'string.char'|'string.format'|'tostring']],
        callee = nil,
        trusted = false,
    }
    return typetab.STRING
end

--- Types a call of the built-in `print`, whose arguments should be integers, booleans or strings, and
--- records its operation.
--- @param st TypesState
--- @param id NodeId
--- @mut st
--- @decrease id
local function print_call(st, id)
    local n = st.src.nodes[id] --[[@as SrcCall]]
    for _, a in ipairs(n.args) do
        local ty = expression(st, a)
        if ty ~= nil and not printable(ty) then
            report(st, 'E-type-mismatch', a, { 'an integer, boolean or string', typetab.text(st.tt, ty) })
        end
    end
    st.out.ops[id] = { op = 'print', callee = nil, trusted = false }
end

--- Types a call of a built-in `table` function, records its operation, and returns its type:
---
--- - `table.insert(t[, pos], v)` -> nil, as it gives no value
--- - `table.remove(t[, pos])` -> the element type
--- - `table.maxn(t)` -> `int53`
--- - `table.concat(t[, sep[, i[, j]]])` -> `string`
---
--- `t` should be a Seq, `pos` an integer, and `v` of the element type. `table.concat` takes an array of
--- strings or integers, a string `sep`, and integers `i` and `j`.
--- @param st TypesState
--- @param id NodeId
--- @mut st
--- @decrease id
--- @return TypeId|nil
local function table_call(st, id)
    local n = st.src.nodes[id] --[[@as SrcCall]]
    local name = st.res.table_calls[id]
    local s = expression(st, n.args[1])
    if s ~= nil and typetab.is_opaque(st.tt, s) then
        opaque_use(st, n.args[1], s)
        s = nil
    elseif s ~= nil and not typetab.is_seq(st.tt, s) then
        report(st, 'E-type-mismatch', n.args[1], { 'an array', typetab.text(st.tt, s) })
        s = nil
    end
    local ok = s ~= nil
    -- `table.insert(t, pos, v)` and `table.remove(t, pos)` take a position second
    local positioned = (name == 'table.insert' and #n.args == 3) or (name == 'table.remove' and #n.args == 2)
    if positioned then
        ok = want_int(st, n.args[2], expression(st, n.args[2])) and ok
    end
    local elem = s and typetab.elem(st.tt, s)
    if name == 'table.concat' and elem ~= nil and elem ~= typetab.STRING and elem ~= typetab.INT53 then
        report(st, 'E-type-mismatch', n.args[1], { 'an array of strings or integers', typetab.text(st.tt, assert(s)) })
        ok = false
    end
    if name == 'table.concat' then
        -- the separator, then the range
        for i = 2, #n.args do
            local ty = expression(st, n.args[i])
            if i > 2 then
                ok = want_int(st, n.args[i], ty) and ok
            elseif ty ~= nil and ty ~= typetab.STRING then
                mismatch(st, n.args[i], typetab.STRING, ty)
                ok = false
            else
                ok = ok and ty ~= nil
            end
        end
    end
    if name == 'table.insert' then
        local v = n.args[#n.args]
        local ty = expression(st, v, elem)
        if ty ~= nil and elem ~= nil and not fits(elem, ty) then
            mismatch(st, v, elem, ty)
        end
        ok = ok and ty ~= nil and elem ~= nil and fits(elem, ty)
    end
    if not ok then
        return nil
    end
    st.out.ops[id] = {
        op = name --[[@as 'table.insert'|'table.remove'|'table.maxn'|'table.concat']],
        callee = nil,
        trusted = false,
    }
    if name == 'table.remove' then
        return typetab.elem(st.tt, assert(s))
    elseif name == 'table.maxn' then
        return typetab.INT53
    elseif name == 'table.concat' then
        return typetab.STRING
    end
    return nil
end

--- Returns the type of an expression. A type error is reported and gives nil. `want` is the type that
--- the place its value goes to expects, which a table constructor takes as its class.
--- @param st TypesState
--- @param id NodeId
--- @param want TypeId|nil
--- @mut st
--- @decrease id
--- @return TypeId|nil
function expression(st, id, want)
    local n = st.src.nodes[id]
    --- @type TypeId|nil
    local ty = nil
    if n.tag == 'Literal' then
        local lit = n.kind --- @type string
        if n.kind == 'number' then
            lit = M.number_type(n.text)
        elseif n.kind == 'true' or n.kind == 'false' then
            lit = 'boolean'
        end
        if n.kind == 'nil' then
            report(st, 'E-unsupported-feature', id, { 'nil' })
        elseif support.TYPES[lit] then
            ty = typetab.scalar(st.tt, lit)
        else
            -- any other literal, such as a number that isn't an `int53`
            ty = typetab.opaque(st.tt, lit, id)
        end
    elseif n.tag == 'Id' then
        local decl = st.res.decl[id]
        local value = st.consts and st.consts.values[decl]
        if type(value) == 'boolean' then
            ty = typetab.BOOLEAN
        elseif value ~= nil then
            -- typed as its literal would be here
            ty = st.ghost and typetab.INT or typetab.INT53
        else
            ty = st.out.types[decl]
        end
    elseif n.tag == 'Call' and st.res.floordiv[id] then
        -- math.floor(a / b)
        local q = st.src.nodes[assert(support.floordiv_arg(st.src, n))] --[[@as SrcBinOp]]
        local ok_l = want_int(st, q.lhs, expression(st, q.lhs))
        local ok_r = want_int(st, q.rhs, expression(st, q.rhs))
        if ok_l and ok_r then
            ty = st.ghost and typetab.INT or typetab.INT53
            st.out.ops[id] = { op = 'int.floordiv', callee = nil, trusted = false }
        end
    elseif n.tag == 'Call' and st.res.prelude[id] == 'implies' then
        local ok_p = want_bool(st, n.args[1], expression(st, n.args[1]))
        local ok_q = want_bool(st, n.args[2], expression(st, n.args[2]))
        if ok_p and ok_q then
            ty = typetab.BOOLEAN
        end
    elseif n.tag == 'Call' and st.res.prelude[id] == 'trigger' then
        ty = expression(st, n.args[1])
    elseif n.tag == 'Call' and st.res.prelude[id] == 'old' then
        ty = expression(st, n.args[1])
    elseif n.tag == 'Call' and support.SEQ_FUNCTIONS[st.res.prelude[id]] then
        ty = seq_function(st, id)
    elseif n.tag == 'Call' and support.STRING_FUNCTIONS[st.res.prelude[id]] then
        ty = string_function(st, id)
    elseif n.tag == 'Call' and st.res.string_calls[id] ~= nil then
        ty = string_call(st, id, st.res.string_calls[id], false)
    elseif n.tag == 'Call' and st.res.prints[id] then
        print_call(st, id)
        report(st, 'E-type-mismatch', id, { 'a value', 'no value' })
    elseif n.tag == 'Call' and st.res.table_calls[id] ~= nil then
        ty = table_call(st, id)
        if st.res.table_calls[id] == 'table.insert' then
            report(st, 'E-type-mismatch', id, { 'a value', 'no value' })
        end
    elseif n.tag == 'Call' and st.res.prelude[id] ~= nil then
        ty = quantifier(st, id)
    elseif n.tag == 'Call' then
        ty = call(st, id, true)
        local op = st.out.ops[id]
        local fn = op and st.src.nodes[op.callee] --[[@as SrcFunction]]
        if fn and not arena.has_directive(st.src, fn, 'ClvReturn') then
            report(st, 'E-type-mismatch', id, { 'a value', 'no value' })
        end
    elseif n.tag == 'Paren' then
        ty = expression(st, n.expr, want)
    elseif n.tag == 'Index' then
        local obj = expression(st, n.obj)
        local name = field_name(st, n.key)
        if obj ~= nil and typetab.is_opaque(st.tt, obj) then
            opaque_use(st, id, obj)
        elseif obj ~= nil and typetab.is_seq(st.tt, obj) and name ~= nil then
            report(st, 'E-type-mismatch', n.key, { 'an index', ('`%s`'):format(name) })
        elseif obj ~= nil and typetab.is_seq(st.tt, obj) then
            if want_int(st, n.key, expression(st, n.key)) then
                ty = typetab.elem(st.tt, obj)
                st.out.ops[id] = { op = 'seq.at', callee = nil, trusted = false }
            end
        elseif obj ~= nil and name == nil then
            report(st, 'E-unsupported-feature', n.key, { 'computed-key' })
        elseif obj ~= nil then
            local field = typetab.field(st.tt, obj, assert(name))
            local class = typetab.text(st.tt, obj)
            if field == nil and typetab.is_struct(st.tt, obj) then
                report(st, 'E-type-mismatch', n.key, { ('a field of %s'):format(class), ('`%s`'):format(name) })
            elseif field == nil then
                -- an integer or boolean has no fields at all
                report(st, 'E-type-mismatch', n.obj, { 'a table', class })
            end
            ty = field and field.type
        end
    elseif n.tag == 'Table' and want ~= nil and typetab.is_opaque(st.tt, want) then
        opaque_use(st, id, want)
    elseif n.tag == 'Table' and want ~= nil and typetab.is_struct(st.tt, want) then
        ty = constructor(st, id, want)
    elseif n.tag == 'Table' and want ~= nil and typetab.is_seq(st.tt, want) then
        ty = list(st, id, want)
    elseif n.tag == 'Table' and want ~= nil then
        report(st, 'E-type-mismatch', id, { typetab.text(st.tt, want), 'a table' })
    elseif n.tag == 'Table' then
        report(st, 'E-unsupported-feature', id, { 'untyped-table' })
    elseif n.tag == 'UnOp' and n.op == 'len' then
        local a = expression(st, n.arg)
        if a ~= nil and typetab.is_opaque(st.tt, a) then
            opaque_use(st, id, a)
        elseif a ~= nil and typetab.has_elems(st.tt, a) then
            ty = st.ghost and typetab.INT or typetab.INT53
            st.out.ops[id] = { op = 'seq.len', callee = nil, trusted = false }
        elseif a ~= nil then
            report(st, 'E-type-mismatch', n.arg, { 'an array or a string', typetab.text(st.tt, a) })
        end
    elseif n.tag == 'UnOp' then
        local a = expression(st, n.arg)
        if n.op == 'unm' and want_int(st, n.arg, a) then
            ty = st.ghost and typetab.INT or typetab.INT53
        elseif n.op == 'not' and want_bool(st, n.arg, a) then
            ty = typetab.BOOLEAN
        end
    elseif n.tag == 'BinOp' then
        -- a side of `==` or `~=` may be `{}`, which takes its type from the other
        local compare = n.op == 'eq' or n.op == 'ne'
        --- @type TypeId|nil, TypeId|nil
        local l, r
        if compare and st.src.nodes[n.lhs].tag == 'Table' then
            r = expression(st, n.rhs)
            l = expression(st, n.lhs, r)
        else
            l = expression(st, n.lhs)
            r = expression(st, n.rhs, compare and l or nil)
        end
        if n.op == 'concat' then
            -- an integer prints as Lua writes it, which no spec gives, so only exec code joins one
            local ok_l = l == nil or l == typetab.STRING or (not st.ghost and typetab.INTEGERS[l] == true)
            local ok_r = r == nil or r == typetab.STRING or (not st.ghost and typetab.INTEGERS[r] == true)
            if l ~= nil and not ok_l and typetab.INTEGERS[l] then
                report(st, 'E-mode', n.lhs, { 'fresh-string' })
            elseif l ~= nil and not ok_l then
                mismatch(st, n.lhs, typetab.STRING, l)
            end
            if r ~= nil and not ok_r and typetab.INTEGERS[r] then
                report(st, 'E-mode', n.rhs, { 'fresh-string' })
            elseif r ~= nil and not ok_r then
                mismatch(st, n.rhs, typetab.STRING, r)
            end
            if l ~= nil and r ~= nil and ok_l and ok_r then
                ty = typetab.STRING
                local strings = l == typetab.STRING and r == typetab.STRING
                st.out.ops[id] = { op = strings and 'str.concat' or 'str.fresh', callee = nil, trusted = false }
            end
        elseif support.ARITH[n.op] or ORDER[n.op] then
            local ok_l = want_int(st, n.lhs, l)
            local ok_r = want_int(st, n.rhs, r)
            if ok_l and ok_r and ORDER[n.op] then
                ty = typetab.BOOLEAN
            elseif ok_l and ok_r then
                ty = st.ghost and typetab.INT or typetab.INT53
            end
            if ok_l and ok_r and n.op == 'mod' then
                st.out.ops[id] = { op = 'int.mod', callee = nil, trusted = false }
            end
        elseif n.op == 'eq' or n.op == 'ne' then
            if l ~= nil and typetab.is_opaque(st.tt, l) then
                opaque_use(st, id, l)
            elseif l ~= nil and r ~= nil and typetab.is_opaque(st.tt, r) then
                opaque_use(st, id, r)
            elseif l ~= nil and r ~= nil and not fits(l, r) then
                mismatch(st, n.rhs, l, r)
            elseif l ~= nil and r ~= nil then
                ty = typetab.BOOLEAN
            end
        else
            local ok_l = want_bool(st, n.lhs, l)
            local ok_r = want_bool(st, n.rhs, r)
            if ok_l and ok_r then
                ty = typetab.BOOLEAN
            end
        end
    else
        error(('types: unhandled expression %s'):format(n.tag))
    end
    if ty ~= nil then
        st.out.types[id] = ty
    end
    return ty
end

--- Types a contract clause, an invariant or a measure. It is spec code, so its arithmetic is exact.
--- @param st TypesState
--- @param id NodeId
--- @mut st
--- @return TypeId|nil
local function clause(st, id)
    local ghost = st.ghost
    st.ghost = true
    local ty = expression(st, id)
    st.ghost = ghost
    return ty
end

--- Types a loop's directives: an invariant is a boolean and each expression of a measure an integer.
--- @param st TypesState
--- @param loop SrcWhile|SrcRepeat|SrcFornum|SrcForin
--- @mut st
local function loop_directives(st, loop)
    for _, d in ipairs(loop.directives) do
        local dn = st.src.nodes[d]
        if dn.tag == 'ClvInvariant' then
            want_bool(st, dn.cond, clause(st, dn.cond))
        elseif dn.tag == 'ClvDecrease' then
            for _, m in ipairs(dn.measures) do
                want_int(st, m, clause(st, m))
            end
        end
    end
end

--- Gives the names of a `local` the types of its `---@type`, one per name in order, and returns them.
--- Returns nil when it has no `---@type`, and reports one that names another number of types. The
--- types of spec and proof code may be `Int` and `Nat`.
--- @param st TypesState
--- @param n SrcLocal
--- @mut st
--- @return table<integer, TypeId>|nil
local function local_types(st, n)
    local d = arena.directives(st.src, n, 'ClvType')[1]
    if d == nil then
        return nil
    end
    local types = (st.src.nodes[d] --[[@as SrcClvType]]).types
    if #types ~= #n.names then
        report(st, 'E-misplaced-directive', d, { 'type-count' })
    end
    local out = {}
    for i, b in ipairs(n.names) do
        if types[i] ~= nil then
            out[i] = declared(st, types[i], st.ghost and 'lemma' or 'exec')
            st.out.types[b] = out[i]
        end
    end
    return out
end

--- Returns the type that a local takes from a value of type `ty`.
--- @param st TypesState
--- @param ty TypeId
--- @return TypeId
local function local_type(st, ty)
    -- a ghost local never exists at runtime, so a range would buy nothing
    return (st.ghost and typetab.INTEGERS[ty]) and typetab.INT or ty
end

--- Types a statement of ghost code.
--- @param st TypesState
--- @param id NodeId
--- @mut st
--- @decrease id
local function ghost_statement(st, id)
    local ghost = st.ghost
    st.ghost = true
    statement(st, id)
    st.ghost = ghost
end

--- @param st TypesState
--- @param id NodeId
--- @mut st
--- @decrease id
function statement(st, id)
    local n = st.src.nodes[id]
    if st.res.defined[id] ~= nil or n.tag == 'ClvSpec' or n.tag == 'ClvLemma' or n.tag == 'ClvClass' then -- luacheck: ignore 542
        -- a function definition, typed as a unit of its own, or a class, typed where a type names it
    elseif n.tag == 'Local' then
        local declared_types = local_types(st, n)
        for i, v in ipairs(n.values) do
            local want = declared_types and declared_types[i]
            local ty = expression(st, v, want)
            if ty ~= nil and want ~= nil and not fits(want, ty) then
                mismatch(st, v, want, ty)
            elseif ty ~= nil and declared_types == nil then
                st.out.types[n.names[i]] = local_type(st, ty)
            end
        end
        local frozen = arena.directives(st.src, n, 'ClvFrozen')[1]
        for _, b in ipairs(n.names) do
            local ty = st.out.types[b]
            if frozen ~= nil and st.res.frozen[b] and ty ~= nil and not typetab.is_table(st.tt, ty) then
                report(st, 'E-misplaced-directive', frozen, { 'frozen-value' })
                break
            end
        end
    elseif n.tag == 'Set' then
        for i, v in ipairs(n.values) do
            local t = n.targets[i]
            local decl = nil
            --- @type TypeId|nil
            local target
            if st.src.nodes[t].tag == 'Index' then
                -- the field or element that the value goes into
                target = expression(st, t)
            else
                decl = st.res.decl[t]
                target = decl and st.out.types[decl]
            end
            local vn = st.src.nodes[v]
            local nil_value = vn.tag == 'Literal' and vn.kind == 'nil'
            local value = nil
            if nil_value and #n.targets == 1 and support.seq_idiom(st.src, t, v) == 'pop' then
                -- a pop stores no value
                target = nil
            elseif nil_value and target ~= nil and st.src.nodes[t].tag == 'Index' then
                local index = st.src.nodes[t] --[[@as SrcIndex]]
                local obj = st.out.types[index.obj]
                if obj ~= nil and typetab.is_seq(st.tt, obj) then
                    -- a hole would break the Seq
                    report(st, 'E-type-mismatch', v, { typetab.text(st.tt, target), '`nil`, which only a pop `t[#t] = nil` stores' })
                    target = nil
                end
            end
            if target ~= nil or not nil_value then
                value = expression(st, v, target)
            end
            if decl ~= nil and target == nil and value ~= nil then
                -- a local without a value or a `---@type` takes the type of its first assignment
                target = local_type(st, value)
                st.out.types[decl] = target
            end
            if decl ~= nil and target ~= nil then
                st.out.types[t] = target
            end
            if value ~= nil and target ~= nil and not fits(target, value) then
                mismatch(st, v, target, value)
            end
        end
    elseif n.tag == 'Block' then
        for _, s in ipairs(n.statements) do
            statement(st, s)
        end
    elseif n.tag == 'If' then
        for _, arm_id in ipairs(n.arms) do
            local arm = st.src.nodes[arm_id] --[[@as SrcIfArm]]
            want_bool(st, arm.cond, expression(st, arm.cond))
            statement(st, arm.body)
        end
        if n.else_block ~= nil then
            statement(st, n.else_block)
        end
    elseif n.tag == 'While' then
        loop_directives(st, n)
        want_bool(st, n.cond, expression(st, n.cond))
        statement(st, n.body)
    elseif n.tag == 'Repeat' then
        loop_directives(st, n)
        statement(st, n.body)
        want_bool(st, n.cond, expression(st, n.cond))
    elseif n.tag == 'Fornum' then
        want_int(st, n.start, expression(st, n.start))
        want_int(st, n.limit, expression(st, n.limit))
        if n.step ~= nil then
            want_int(st, n.step, expression(st, n.step))
        end
        st.out.types[n.var] = st.ghost and typetab.INT or typetab.INT53
        loop_directives(st, n)
        statement(st, n.body)
    elseif n.tag == 'Forin' then
        -- `for i, v in ipairs(t)`: an index of `t`, and its element
        local source = st.res.ipairs[id]
        local s = expression(st, source)
        if s ~= nil and typetab.is_opaque(st.tt, s) then
            opaque_use(st, source, s)
        elseif s ~= nil and not typetab.is_seq(st.tt, s) then
            report(st, 'E-type-mismatch', source, { 'an array', typetab.text(st.tt, s) })
        end
        st.out.types[n.names[1]] = st.ghost and typetab.INT or typetab.INT53
        if n.names[2] ~= nil and s ~= nil and typetab.is_seq(st.tt, s) then
            st.out.types[n.names[2]] = local_type(st, typetab.elem(st.tt, s))
        end
        loop_directives(st, n)
        statement(st, n.body)
    elseif n.tag == 'Break' then -- luacheck: ignore 542
        -- nothing to type
    elseif n.tag == 'Call' and st.res.generalize_claims[id] ~= nil then
        -- a `generalize` body: proof code, for arbitrary values of the parameters
        local callee = st.src.nodes[id] --[[@as SrcCall]]
        local fn = st.src.nodes[callee.args[1]] --[[@as SrcFunction]]
        infer_binders(st, fn)
        statement(st, fn.body)
    elseif n.tag == 'Call' and st.res.table_calls[id] ~= nil then
        table_call(st, id)
    elseif n.tag == 'Call' and st.res.prints[id] then
        print_call(st, id)
    elseif n.tag == 'Call' and (n.method ~= nil or st.res.decl[n.func] ~= nil or st.res.library[id] ~= nil) then
        call(st, id, false)
    elseif n.tag == 'Call' then
        -- `assert`, `assume` or `error`, whose message may be any value
        local callee = st.src.nodes[n.func] --[[@as SrcId]]
        if callee.name == 'assert' and #n.args == 0 then
            report(st, 'E-type-mismatch', id, { 'a boolean', 'no value' })
        end
        for i, a in ipairs(n.args) do
            if i == 1 and (callee.name == 'assert' or callee.name == 'assume') then
                want_bool(st, a, expression(st, a))
            elseif st.src.nodes[a].tag ~= 'Literal' then
                -- a literal has nothing to check, and the value is never used
                expression(st, a)
            end
        end
    elseif n.tag == 'Return' then
        local want = st.result and st.out.types[st.result]
        local value = n.values[1]
        if value == nil and st.result ~= nil then
            report(st, 'E-type-mismatch', id, { want and typetab.text(st.tt, want) or 'a value', 'no value' })
        elseif value ~= nil then
            local ty = expression(st, value, want)
            if st.result == nil and ty ~= nil then
                report(st, 'E-type-mismatch', value, { 'no value', typetab.text(st.tt, ty) })
            elseif ty ~= nil and want ~= nil and not fits(want, ty) then
                mismatch(st, value, want, ty)
            end
        end
    elseif n.tag == 'ClvProof' or n.tag == 'ClvGhost' then
        for _, s in ipairs(n.statements) do
            ghost_statement(st, s)
        end
    elseif n.tag == 'ClvAssert' or n.tag == 'ClvAssume' then
        want_bool(st, n.cond, clause(st, n.cond))
    else
        error(('types: unhandled statement %s'):format(n.tag))
    end
end

--- A function to type, and how.
--- @class TypesFunction
--- @field fn SrcFunction
--- @field verified boolean whether its body is typed: it isn't `---@unsafe`
--- @field kind FunctionKind

--- Types a function's contract and measure, and its body unless it is `---@unsafe`. Its signature is
--- already typed.
--- @param st TypesState
--- @param f TypesFunction
--- @mut st
local function func(st, f)
    for _, d in ipairs(f.fn.directives) do
        local dn = st.src.nodes[d]
        if dn.tag == 'ClvPre' or dn.tag == 'ClvPost' then
            want_bool(st, dn.cond, clause(st, dn.cond))
        elseif dn.tag == 'ClvDecrease' then
            for _, m in ipairs(dn.measures) do
                want_int(st, m, clause(st, m))
            end
        end
    end
    if f.verified then
        st.result = arena.directives(st.src, f.fn, 'ClvReturn')[1]
        st.ghost = f.kind ~= 'exec'
        statement(st, f.fn.body)
        st.result, st.ghost = nil, false
    end
end

--- Adds the functions that the statements of a list define to `out`: in a region, marked `---@clavius`
--- or `---@unsafe`, or in a spec or lemma block.
--- @param st TypesState
--- @param statements NodeId[]
--- @param in_region boolean
--- @param out TypesFunction[]
--- @mut out
local function defined(st, statements, in_region, out)
    for _, id in ipairs(statements) do
        local binder = st.res.defined[id]
        local n = st.src.nodes[id]
        if binder ~= nil then
            local fn_id = st.res.functions[binder]
            local fn = st.src.nodes[fn_id] --[[@as SrcFunction]]
            local kind = st.res.kinds[fn_id]
            local unsafe = arena.has_directive(st.src, fn, 'ClvUnsafe')
            if kind ~= 'exec' or unsafe or in_region or arena.has_directive(st.src, fn, 'ClvMarker') then
                out[#out + 1] = { fn = fn, verified = not unsafe, kind = kind }
            end
        elseif n.tag == 'ClvSpec' or n.tag == 'ClvLemma' then
            defined(st, n.statements, in_region, out)
        end
    end
end

--- @param src SrcArena
--- @param res Resolution
--- @param tt TypeTab
--- @return TypesState
local function new_state(src, res, tt)
    return {
        src = src,
        res = res,
        tt = tt,
        out = { types = {}, ops = {}, methods = {} },
        diags = {},
        result = nil,
        consts = nil,
        iface = nil,
        ghost = false,
        classes = {},
        class_types = {},
        resolving = {},
        recursive = {},
    }
end

--- Adds the ClvClass nodes of a file, at its top level and in its regions, to `classes` in order.
--- @param src SrcArena
--- @param root NodeId the file's root Block
--- @param classes NodeId[]
--- @mut classes
function M.add_classes(src, root, classes)
    local top = src.nodes[root] --[[@as SrcBlock]]
    for _, id in ipairs(top.statements) do
        local n = src.nodes[id]
        for _, s in ipairs(n.tag == 'ClvRegion' and n.statements or { id }) do
            if src.nodes[s].tag == 'ClvClass' then
                classes[#classes + 1] = s
            end
        end
    end
end

--- Groups the ClvClass nodes by class name, in order, so that the first of each group is the declaration
--- and the others repeat it.
--- @param src SrcArena
--- @param classes NodeId[]
--- @return table<string, NodeId[]>
local function group_classes(src, classes)
    local out = {}
    for _, id in ipairs(classes) do
        local name = (src.nodes[id] --[[@as SrcClvClass]]).name
        out[name] = out[name] or {}
        table.insert(out[name], id)
    end
    return out
end

--- Types the functions that the resolved `---@meta` files of a run declare: their signatures and
--- contracts. Their types go into the run's type table.
--- @param src SrcArena
--- @param res Resolution
--- @param fns NodeId[] the Function nodes
--- @param classes NodeId[] the ClvClass nodes that the files declare
--- @param tt TypeTab
--- @mut tt
--- @return TypeInfo typeinfo
--- @return Diag[] diags
function M.meta(src, res, fns, classes, tt)
    local st = new_state(src, res, tt)
    st.classes = group_classes(src, classes)
    -- a library or host function is an exec function with no body to type
    for _, id in ipairs(fns) do
        signature(st, src.nodes[id] --[[@as SrcFunction]], 'exec')
    end
    for _, id in ipairs(fns) do
        func(st, {
            fn = src.nodes[id] --[[@as SrcFunction]],
            verified = false,
            kind = 'exec',
        })
    end
    return st.out, st.diags
end

--- Types the marked code of a resolved file: its regions, the functions in them and those marked
--- `---@clavius`, spec functions and lemmas, and the contracts of `---@unsafe` functions. The result
--- includes the types of the run's `---@meta` files, whose contracts calls lower. Its types go into
--- the run's type table.
--- @param src SrcArena
--- @param root NodeId
--- @param res Resolution
--- @param consts Constexprs
--- @param iface Interface|nil
--- @param tt TypeTab
--- @mut tt
--- @return TypeInfo typeinfo
--- @return Diag[] diags
function M.run(src, root, res, consts, iface, tt)
    local st = new_state(src, res, tt)
    st.consts = consts
    st.iface = iface
    if iface ~= nil then
        for id = 1, #src.nodes do
            st.out.types[id] = iface.typeinfo.types[id]
            st.out.ops[id] = iface.typeinfo.ops[id]
        end
    end
    -- the `---@meta` files' classes come first, so the file's own one of the same name is the repeat
    local classes = {}
    for i, id in ipairs(iface and iface.classes or {}) do
        classes[i] = id
    end
    M.add_classes(src, root, classes)
    st.classes = group_classes(src, classes)

    local top = src.nodes[root] --[[@as SrcBlock]]
    --- @type TypesFunction[]
    local fns = {}
    defined(st, top.statements, false, fns)
    for _, id in ipairs(top.statements) do
        local n = src.nodes[id]
        if n.tag == 'ClvRegion' then
            defined(st, n.statements, true, fns)
        end
    end
    -- every signature first, since a function may call one defined below it
    for _, f in ipairs(fns) do
        signature(st, f.fn, f.kind)
    end
    for _, f in ipairs(fns) do
        func(st, f)
    end
    for _, id in ipairs(top.statements) do
        local n = src.nodes[id]
        if n.tag == 'ClvRegion' then
            for _, s in ipairs(n.statements) do
                statement(st, s)
            end
        end
    end
    return st.out, st.diags
end

return M
