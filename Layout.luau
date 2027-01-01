-- Fail at startup with a clear message instead of building a broken course.
local Layout = {}

local function within(n, low, high)
    return type(n) == "number" and n >= low and n <= high
end

function Layout.validate(config)
    assert(type(config.saveRecords) == "boolean", "saveRecords must be boolean")
    assert(config.racersPassThrough == nil or type(config.racersPassThrough) == "boolean",
        "racersPassThrough must be boolean when present")
    assert(within(config.finishSeconds, 2, 30), "finishSeconds must be 2 to 30")
    assert(#config.courses >= 1 and #config.courses <= 3, "Choose one to three courses")
    local ids = {}
    for i, course in ipairs(config.courses) do
        local id = course.id
        assert(type(id) == "string" and id:match("^[%w_]+$") and #id <= 24 and not ids[id],
            "Use unique course ids of 1 to 24 letters, digits or underscores")
        ids[id] = true
        assert(type(course.title) == "string" and #course.title > 0 and #course.title <= 12, id .. " title")
        assert(#course.accent == 3, id .. " needs RGB")
        for _, channel in ipairs(course.accent) do assert(within(channel, 0, 255), id .. " RGB") end
        assert(within(course.width, 6, 16) and within(course.depth, 6, 12), id .. " pad size")
        assert(within(course.stride, course.depth + 2, course.depth + 6), id .. " gap must be 2 to 6 studs")
        assert(#course.route >= 2 and #course.route <= 80, id .. " needs 2 to 80 gates")
        local last = {0, 0}
        for j, point in ipairs(course.route) do
            local label = id .. " gate " .. j
            assert(j > 1 or (point[1] == 0 and point[2] == 0), label .. " must be {0,0}")
            assert(within(point[1], -22, 22) and within(point[2], -8, 50), label .. " out of range")
            assert(math.abs(point[1] - last[1]) <= course.width and
                within(point[2] - last[2], -5, 2), label .. " jump too large")
            last = point
        end
    end
end

function Layout.position(course, lane, index)
    local point = course.route[index]
    return (lane - 1) * 80 + point[1], 60 + point[2], -(index - 1) * course.stride
end

return Layout
