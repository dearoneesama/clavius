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
end)
