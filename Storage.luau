-- Inject stores and a sleep callback so failures are testable without Roblox.
local Storage = {}
Storage.__index = Storage

function Storage.new(records, store, ordered, sleep)
    return setmetatable({records = records, store = store, ordered = ordered, sleep = sleep}, Storage)
end

function Storage:attempt(operation)
    for attempt = 1, 3 do
        local ok, result = pcall(operation)
        if ok then return true, result end
        if attempt < 3 then self.sleep(2 ^ (attempt - 1)) end
    end
    return false, nil
end

function Storage:read(id, count)
    local ok, record = self:attempt(function() return self.store:GetAsync(tostring(id)) end)
    if not ok or (record ~= nil and not self.records.valid(record, count)) then return false, nil end
    return true, record
end

function Storage:index(id, record)
    local ms = self.records.milliseconds(record.time)
    return self:attempt(function()
        return self.ordered:UpdateAsync(tostring(id), function(old)
            if old == nil then return ms end
            return math.min(ms, old)
        end)
    end)
end

function Storage:save(id, count, candidate)
    if not self.records.valid(candidate, count) then return nil, false end
    local ok, saved = self:attempt(function()
        return self.store:UpdateAsync(tostring(id), function(old)
            return self.records.merge(old, candidate, count)
        end)
    end)
    if not ok or not self.records.valid(saved, count) then return nil, false end
    local indexed = self:index(id, saved)
    return saved, indexed
end

function Storage:top(limit)
    return self:attempt(function()
        local page = self.ordered:GetSortedAsync(true, limit):GetCurrentPage()
        local rows = {}
        for _, entry in ipairs(page) do
            local id = type(entry) == "table" and tonumber(entry.key)
            if id and id > 0 and id % 1 == 0 and type(entry.value) == "number"
                and entry.value > 0 and entry.value % 1 == 0 then
                table.insert(rows, {id = id, time = entry.value / 1000})
            end
        end
        return rows
    end)
end

return Storage
