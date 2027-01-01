-- Pure helpers shared by storage and the race controller. Times are in seconds.
local Records = {}

function Records.valid(record, count)
    if type(record) ~= "table" or record.version ~= 1 or type(record.splits) ~= "table" then
        return false
    end
    local splits = record.splits
    if #splits ~= count or splits[1] ~= 0 then return false end
    for i = 2, count do
        local n = splits[i]
        if type(n) ~= "number" or not (n >= splits[i - 1] and n < math.huge) then return false end
    end
    return record.time == splits[count] and record.time > 0
end

function Records.snapshot(run)
    return {version = 1, time = run.best, splits = table.clone(run.bestSplits)}
end

-- Never overwrite an unrecognized record, including data from a newer schema.
function Records.merge(old, candidate, count)
    assert(Records.valid(candidate, count), "Invalid new race record")
    if old == nil then return candidate end
    assert(Records.valid(old, count), "Incompatible existing race record")
    if candidate.time < old.time then return candidate end
    return old
end

function Records.apply(run, record)
    if not Records.valid(record, run.count) then return false end
    if run.best and run.best <= record.time then return false end
    run.best = record.time
    run.bestSplits = table.clone(record.splits)
    if run.gate > 1 then run.delta = run.splits[run.gate] - run.bestSplits[run.gate] end
    return true
end

function Records.milliseconds(seconds)
    return math.max(1, math.floor(seconds * 1000 + 0.5))
end

function Records.rank(rows, limit)
    local result = table.clone(rows)
    table.sort(result, function(a, b)
        if a.time == b.time then return a.id < b.id end
        return a.time < b.time
    end)
    while #result > limit do table.remove(result) end
    return result
end

return Records
