-- Reads Boogie's output: the labels of the asserts that fail, the procedures that run out of
-- resources or time, and Z3's count of each quantifier's instances when it profiles them. For example:
--
--   O2
--   Execution trace:
--       f.bpl(11,3): anon0
--   f.bpl(14,30): Verification out of resource (loop)
--
--   Boogie program verifier finished with 1 verified, 1 error, 1 out of resource
--   Prover error: [quantifier_instances]         q7 :     23 :   0 :   0 :  20 : 21

--- How often Z3 instantiated one quantifier in one query. Its columns are the quantifier's name, the
--- instances, two counts of instances it dropped, the longest chain of instances that each match a
--- term the one before made, and that chain's cost.
--- @class BoogieProfile
--- @field node NodeId the quantifier, from its name `q<id>`
--- @field instances integer
--- @field depth integer the longest chain

--- @class BoogieOutput
--- @field failed integer[] obligation ids of the failing asserts in output order
--- @field out_of_resource string[] procedures whose resource or time limit ran out
--- @field inconclusive string[] procedures that Boogie gave up on, which only a profiled run accepts
--- @field profile BoogieProfile[] in output order, which needn't follow the procedures'

local M = {}

-- outcomes in the summary line that still give every failing assert or name the procedure
local KNOWN_OUTCOMES = {
    verified = true,
    error = true,
    errors = true,
    ['out of resource'] = true,
    ['time out'] = true,
    ['time outs'] = true,
}

--- Parses Boogie's output. Returns nil and a reason when the output has no verdict: Boogie didn't
--- run, rejected the program, or reported an outcome such as running out of memory. In a run that
--- `profiled`, Z3's profile on stderr can make Boogie give up on a procedure, so there an
--- inconclusive one is named rather than an error.
--- @param text string
--- @param profiled boolean|nil
--- @return BoogieOutput|nil result
--- @return string|nil err
function M.parse(text, profiled)
    --- @type BoogieOutput
    local result = { failed = {}, out_of_resource = {}, inconclusive = {}, profile = {} }
    local finished = false
    for raw in text:gmatch '[^\n]+' do
        local line = (raw:gsub('%s+$', ''))
        local node, instances, depth = line:match '%[quantifier_instances%]%s+q(%d+)%s+:%s+(%d+)%s+:%s+%d+%s+:%s+%d+%s+:%s+(%d+)'
        if node then
            local p = { node = assert(tonumber(node)), instances = assert(tonumber(instances)), depth = assert(tonumber(depth)) }
            result.profile[#result.profile + 1] = p
        end
        -- a label is printed bare or after a position such as `f.bpl(9,3): Error: `
        local before, label = line:match '^(.-)O(%d+)$'
        if label and before ~= '' and not before:match ':%s$' then
            label = nil
        end
        local proc = line:match 'out of resource %((.-)%)' or line:match "Verification of '(.-)' timed out"
        local undecided = line:match 'Verification inconclusive %((.-)%)'
        local summary = line:match 'verifier finished with (.*)$'
        if label then
            result.failed[#result.failed + 1] = assert(tonumber(label))
        elseif proc then
            result.out_of_resource[#result.out_of_resource + 1] = proc
        elseif undecided then
            result.inconclusive[#result.inconclusive + 1] = undecided
        elseif summary then
            -- inconclusives will show up in summary, so if profiled, they are not reported but returned.
            -- otherwise inconclusives are treated as errors
            for count, what in summary:gmatch '(%d+) ([^,]+)' do
                if count ~= '0' and not KNOWN_OUTCOMES[what] and not (profiled and what == 'inconclusive') then
                    return nil, ('Boogie reported %s %s'):format(count, what)
                end
            end
            finished = true
        elseif line:match 'errors? detected in' or line:match 'Fatal Error' then
            return nil, 'Boogie could not check the program'
        end
    end
    if not finished then
        return nil, 'Boogie gave no verdict'
    end
    return result, nil
end

return M
