-- Finds what a failure message can suggest beyond the failure itself.

local core_nodes = require 'clavius.ir.core_nodes'
local support = require 'clavius.ir.support'

local M = {}

--- Returns the obligations checked in the linear units that multiply two terms, neither of them a
--- constant. The solver treats such a product as an opaque term there.
--- @param core CoreArena
--- @param units NodeId[] Unit nodes
--- @return table<integer, boolean> by obligation id
function M.opaque_products(core, units)
    --- @type table<integer, boolean>
    local out = {}
    for _, u in ipairs(units) do
        local unit = core.nodes[u] --[[@as CoreUnit]]
        if unit.arith == 'linear' then
            --- @type integer[]
            local checks = {}
            local product = false
            local pending = { u }
            while #pending > 0 do
                local n = core.nodes[table.remove(pending)]
                if n.tag == 'Check' then
                    checks[#checks + 1] = (n --[[@as CoreCheck]]).obligation
                elseif n.tag == 'BinOp' and n.op == '*' then
                    local op = n --[[@as CoreBinOp]]
                    -- a constant factor keeps the product linear
                    product = product or (core.nodes[op.lhs].tag ~= 'Int' and core.nodes[op.rhs].tag ~= 'Int')
                end
                for _, kid in ipairs(core_nodes.children(n)) do
                    pending[#pending + 1] = kid
                end
            end
            for _, id in ipairs(checks) do
                out[id] = product
            end
        end
    end
    return out
end

--- Returns how each assignment target stores its value, a pop `t[#t] = nil` or a plain write, and which
--- calls insert into or remove from a Seq.
--- @param src SrcArena
--- @return table<NodeId, 'write'|'pop'|'call'>
function M.stores(src)
    --- @type table<NodeId, 'write'|'pop'|'call'>
    local out = {}
    for id, n in ipairs(src.nodes) do
        local path = n.tag == 'Call' and select(2, support.global_path(src, n.func)) or nil
        if path == 'table.insert' or path == 'table.remove' then
            out[id] = 'call'
        elseif n.tag == 'Set' then
            for i, t in ipairs(n.targets) do
                local pop = #n.targets == 1 and support.seq_idiom(src, t, n.values[i]) == 'pop'
                out[t] = pop and 'pop' or 'write'
            end
        end
    end
    return out
end

return M
