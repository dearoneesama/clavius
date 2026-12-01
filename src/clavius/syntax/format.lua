-- Parses the literal format string of a `string.format` call into its directives, as LuaJIT 2.1's
-- `lj_strfmt_parse` reads it. Each directive fixes the type of one argument, so the caller
-- can check the argument count and types statically.

--- What a directive's argument must be.
--- @alias FormatArg
--- | 'int53' # `%d %i %u %c %o %x %X`
--- | 'scalar' # `%s`: a string, `int53` or boolean
--- | 'string' # `%q`
--- | 'float64' # `%a %A %e %E %f %F %g %G`

--- @class FormatDirective
--- @field start integer offset of the `%` in the format text, from 1
--- @field finish integer offset of the conversion character
--- @field conv string the conversion character, such as `d`
--- @field arg FormatArg
--- @field flags string the flag characters as written, in order, possibly empty
--- @field width integer|nil
--- @field precision integer|nil `%.d` has precision 0

--- A directive LuaJIT rejects with "invalid option '<text>' to 'format'", where the text runs from the
--- `%` to the first character it can't read, or to the end of the format.
--- @class FormatError
--- @field start integer offset of the `%`
--- @field finish integer offset of the last character LuaJIT echoes
--- @field option string the text it echoes

local M = {}

--- @type table<string, FormatArg>
local ARG_OF = {
    d = 'int53',
    i = 'int53',
    u = 'int53',
    c = 'int53',
    o = 'int53',
    x = 'int53',
    X = 'int53',
    s = 'scalar',
    q = 'string',
    a = 'float64',
    A = 'float64',
    e = 'float64',
    E = 'float64',
    f = 'float64',
    F = 'float64',
    g = 'float64',
    G = 'float64',
}

local PERCENT = 37
local DOT = 46
local ZERO = 48

--- @type table<integer, boolean>
local FLAG = { [45] = true, [43] = true, [48] = true, [32] = true, [35] = true } -- - + 0 space #

--- @param b integer|nil
--- @return boolean
local function is_digit(b)
    return b ~= nil and b >= ZERO and b <= ZERO + 9
end

--- Reads at most two digits at `p`, as LuaJIT does for a width or a precision. A third digit is left for
--- the conversion, where it is invalid.
--- @param text string
--- @param p integer
--- @return integer|nil value nil when there is no digit at `p`
--- @return integer next the offset after the digits read
local function two_digits(text, p)
    local b = text:byte(p)
    if not is_digit(b) then
        return nil, p
    end
    local value = b - ZERO
    p = p + 1
    b = text:byte(p)
    if is_digit(b) then
        value = value * 10 + b - ZERO
        p = p + 1
    end
    return value, p
end

--- Parses a format string. `%%` is a literal percent sign and takes no argument.
--- @param text string
--- @return FormatDirective[]|nil directives in order, or nil on an error
--- @return FormatError|nil err the first invalid directive
function M.parse(text)
    --- @type FormatDirective[]
    local out = {}
    local p = 1
    local n = #text
    while p <= n do
        if text:byte(p) ~= PERCENT then
            p = p + 1
        elseif text:byte(p + 1) == PERCENT then
            p = p + 2
        else
            local start = p
            p = p + 1
            while FLAG[text:byte(p)] do
                p = p + 1
            end
            local flags = text:sub(start + 1, p - 1)
            local width, precision
            width, p = two_digits(text, p)
            if text:byte(p) == DOT then
                precision, p = two_digits(text, p + 1)
                precision = precision or 0
            end
            local conv = text:sub(p, p)
            local arg = ARG_OF[conv]
            if arg == nil then
                local finish = math.min(p, n)
                return nil, { start = start, finish = finish, option = text:sub(start, finish) }
            end
            out[#out + 1] = {
                start = start,
                finish = p,
                conv = conv,
                arg = arg,
                flags = flags,
                width = width,
                precision = precision,
            }
            p = p + 1
        end
    end
    return out, nil
end

return M
