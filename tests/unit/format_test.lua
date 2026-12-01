local format = require 'clavius.syntax.format'

--- Writes each directive as `conv:arg`, with its flags, width and precision when present.
--- @param text string
--- @return string[]|string the directives, or the option LuaJIT would echo
local function directives(text)
    local ds, err = format.parse(text)
    if ds == nil then
        return assert(err).option
    end
    local out = {}
    for i, d in ipairs(ds) do
        local s = d.conv .. ':' .. d.arg
        if d.flags ~= '' then
            s = s .. ' flags=' .. d.flags
        end
        if d.width then
            s = s .. ' width=' .. d.width
        end
        if d.precision then
            s = s .. ' prec=' .. d.precision
        end
        out[i] = s
    end
    return out
end

describe('format.parse', function()
    it('gives each conversion its argument type', function()
        assert.same({ 'd:int53', 'i:int53', 'u:int53', 'c:int53', 'o:int53', 'x:int53', 'X:int53' }, directives '%d%i%u%c%o%x%X')
        assert.same({ 's:scalar', 'q:string' }, directives '%s %q')
        assert.same(
            { 'a:float64', 'A:float64', 'e:float64', 'E:float64', 'f:float64', 'F:float64', 'g:float64', 'G:float64' },
            directives '%a%A%e%E%f%F%g%G'
        )
    end)

    it('reads flags, width and precision', function()
        assert.same({ 'd:int53 flags=-+ #0 width=12 prec=5' }, directives '%-+ #012.5d')
        assert.same({ 'd:int53 flags=----------' }, directives '%----------d')
        assert.same({ 's:scalar width=5 prec=0' }, directives '%5.s')
        assert.same({ 'q:string flags=- width=5 prec=2' }, directives '%-5.2q')
    end)

    it('skips literal text and %%', function()
        assert.same({}, directives '')
        assert.same({}, directives '100%% sure')
        assert.same({ 'd:int53' }, directives 'hp: %d%%')
    end)

    it('records offsets', function()
        local ds = assert(format.parse 'a %-3d b')
        assert.same({ 3, 6 }, { ds[1].start, ds[1].finish })
    end)

    it('echoes the option LuaJIT names in its error', function()
        assert.equal('%', directives '%')
        assert.equal('%', directives 'x %')
        assert.equal('%b', directives '%d %b')
        assert.equal('%100', directives '%100d')
        assert.equal('%.100', directives '%.100d')
        assert.equal('%l', directives '%ld')
        assert.equal('%5.', directives '%5.')
    end)

    -- format strings that format.parse must agree with LuaJIT on, checked by calling string.format
    local AGREE = {
        '%d',
        '%5d',
        '%99d',
        '%100d',
        '%.99d',
        '%.100d',
        '%.d',
        '%-+ #0x',
        '%#o',
        '%c',
        '%%',
        '%',
        '%5',
        '%5.',
        '%b',
        '%ld',
        '%hd',
        '%z',
        '%5.3s',
        '%q',
        '%10q',
        '%g',
        'a%db%sc',
    }

    it('accepts exactly what LuaJIT accepts', function()
        for _, f in ipairs(AGREE) do
            local ds = format.parse(f)
            local args = {}
            for i, d in ipairs(ds or {}) do
                args[i] = (d.arg == 'string' or d.arg == 'scalar') and 'x' or 65
            end
            local ok, msg = pcall(string.format, f, unpack(args))
            assert.equal(ok, ds ~= nil, f)
            if not ok then
                local _, err = format.parse(f)
                assert.equal("invalid option '" .. assert(err).option .. "' to 'format'", msg, f)
            end
        end
    end)
end)
