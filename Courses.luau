-- Rebuild Skyline.rbxlx after changing this module outside Studio.
-- Each point is {sideways offset, height offset} in studs from START.
-- Keep the first point at {0,0}. Change id when a layout changes.
return {
    saveRecords = false,
    racersPassThrough = true,
    finishSeconds = 5,
    courses = {
        {
            id = "skyline_1", title = "Skyline", accent = {58, 235, 201},
            stride = 12, width = 9, depth = 8,
            route = {{0,0}, {4,0}, {0,0}, {-5,0}, {-2,0}, {4,0}, {6,0}, {1,0}, {-4,0}, {0,0}},
        },
        {
            id = "drift_1", title = "Drift", accent = {255, 194, 101},
            stride = 11, width = 11, depth = 9,
            route = {{0,0}, {-2,0}, {-4,1}, {-2,1}, {2,0}, {4,0}, {2,0}, {0,0}},
        },
        {
            id = "summit_1", title = "Summit", accent = {196, 166, 255},
            stride = 12, width = 8, depth = 8,
            route = {{0,0}, {3,1}, {6,2}, {2,3}, {-3,4}, {-6,5}, {-2,6}, {3,7},
                {6,8}, {2,9}, {-3,10}, {-5,11}, {0,12}, {3,13}},
        },
    },
}
