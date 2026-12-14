local driver = require 'clavius.driver'
local support = require 'clavius.ir.support'

--- Returns which Seq idiom each assignment of one target in `text` is, by the source text of its target,
--- or `none`.
--- @param text string
--- @return string[]
local function idioms(text)
    local c = driver.run_until('parse', text, 1)
    assert.are.same({}, c.diags)
    local out = {}
    for _, n in ipairs(c.src.nodes) do
        if n.tag == 'Set' then
            local span = c.src.spans[n.targets[1]]
            local idiom = support.seq_idiom(c.src, n.targets[1], n.values[1]) or 'none'
            out[#out + 1] = ('%s %s'):format(text:sub(span.start, span.finish), idiom)
        end
    end
    return out
end

describe('support', function()
    it('tells a push and a pop from other assignments by their spelling', function()
        local found = idioms [[
            ---@clavius begin
            t[#t + 1] = v
            s.q[#s.q + 1] = v
            t[#t] = nil
            t[#t] = v
            t[#u + 1] = v
            t[1 + #t] = v
            t[#t + 2] = v
            t[#t - 1] = nil
            t.x = nil
            ---@clavius end
        ]]
        assert.are.same({
            't[#t + 1] push',
            's.q[#s.q + 1] push',
            't[#t] pop',
            't[#t] none',
            't[#u + 1] none',
            't[1 + #t] none',
            't[#t + 2] none',
            't[#t - 1] none',
            't.x none',
        }, found)
    end)

    it('gives each conversion of a format string the argument it takes', function()
        local int = { 'int53', 'int53', 'int53', 'int53', 'int53', 'int53', 'int53' }
        assert.are.same(int, support.format_args '%d%i%u%c%o%x%X')
        assert.are.same({ 'printable', 'printable' }, support.format_args '%s %q')
        local float = { 'int53', 'int53', 'int53', 'int53', 'int53', 'int53', 'int53', 'int53' }
        assert.are.same(float, support.format_args '%a%A%e%E%f%F%g%G')
    end)

    it('reads flags, a width and a precision of up to two digits each, and skips other text and `%%`', function()
        assert.are.same({ 'int53' }, support.format_args '%-+ #012.5d')
        assert.are.same({ 'int53' }, support.format_args '%----------d')
        assert.are.same({ 'printable' }, support.format_args '%5.s')
        assert.are.same({ 'printable' }, support.format_args '%-5.2q')
        assert.are.same({}, support.format_args '')
        assert.are.same({}, support.format_args '100%% sure')
        assert.are.same({ 'int53', 'printable' }, support.format_args 'hp: %d%%, %s')
    end)

    it('rejects a directive that is invalid', function()
        for _, text in ipairs { '%', 'x %', '%d %b', '%100d', '%.100d', '%ld', '%5.', '%5' } do
            assert.is_nil(support.format_args(text), text)
        end
    end)
end)
