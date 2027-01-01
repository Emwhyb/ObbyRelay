# ObbyRelay

Build a timed Roblox obstacle course in your browser and play it in Roblox Studio. The included Luau modules handle checkpoint order, respawns, split times and leaderboards. Start with three playable layouts or export your own. Cloud saving is off by default.

**[Open Course Studio](https://emwhyb.github.io/ObbyRelay/CourseStudio.html)** · [Watch the 22-second demo](https://emwhyb.github.io/ObbyRelay/#demo) · [Download the Studio place](https://emwhyb.github.io/ObbyRelay/Skyline.rbxlx) · [Read the guide](GUIDE.md)

![Studio playtest showing Skyline’s cyan arch, Drift’s gold platforms and Summit’s climbing route](Courses-preview.png)

**[Beta 2](https://github.com/Emwhyb/ObbyRelay/releases/tag/v0.2.0-beta.2)** · A solo Studio check confirmed spawning and course switching. Full laps, two-player physics and phone controls still need playtesting. [Report a playtest issue](https://github.com/Emwhyb/ObbyRelay/issues/new?title=Playtest&body=Course%20and%20gate%3A%20%0ADevice%3A%20%0ASteps%3A%20%0AExpected%3A%20%0AObserved%3A%20)

## Play a first race

1. Open [Skyline.rbxlx](Skyline.rbxlx) in Roblox Studio and press **Play**. The server builds the courses at runtime. An empty edit view is expected.
2. Jump from the lobby onto START. Hit each numbered gate in order. A fall returns you to your checkpoint while the clock keeps running.
3. At FINISH the clock stops for five seconds. Beat that time on your next lap. If you reach a gate in 3 seconds instead of 4, the HUD shows **1.00s ahead**.
4. Open **Menu** to restart, change courses or view the leaderboard. Changing courses abandons the current attempt and keeps each course's best time.

| Course | Gates | What to try |
| --- | ---: | --- |
| Drift | 8 | Start here for wide pads and short gaps. |
| Skyline | 10 | Follow the changing line through the city. |
| Summit | 14 | Climb one stud per jump on narrower platforms. |

## Build a custom route in your browser

[Open the online editor](https://emwhyb.github.io/ObbyRelay/CourseStudio.html) or download [CourseStudio.html](https://github.com/Emwhyb/ObbyRelay/raw/refs/heads/main/CourseStudio.html) and open it in a browser. It runs offline. Pick a preset, select a numbered pad, change its height or side offset, then switch to Elevation to check the climb. Use **Save draft** to keep an editable JSON copy.

Use **Add course** for a preset or **Append draft** to combine saved layouts, up to three routes. **Make first** picks the starting course. Select a warning to focus the field that needs fixing. **Fit gate** can move a misplaced gate to the nearest position allowed by both neighbors. Choose **Download Studio place** to open the entire layout in Studio as a new local file. **Export Courses.luau** writes the full course list in order with cloud saving off. Back up your existing Courses module before replacing it. See the [editor guide](GUIDE.md#course-studio) for a walkthrough.

## Help test a run

Try Drift first. Reach the second gate, step off the edge and check whether you return to that gate with the clock still running. [Report what happened](https://github.com/Emwhyb/ObbyRelay/issues/new?title=Playtest&body=Course%20and%20gate%3A%20%0ADevice%3A%20%0ASteps%3A%20%0AExpected%3A%20%0AObserved%3A%20) with the gate, input method and expected result. Keep personal details and private place files out of public reports.

<details><summary>Compare all three layouts from above</summary>

![Numbered gates on the three bundled courses](Courses.svg)

</details>

## Use just the checkpoint module

Copy [Relay.luau](Relay.luau) into a ModuleScript named Relay beside a server Script. Keep one instance per player per course.

```luau
local Relay = require(script.Parent.Relay)
local run = Relay.new(3)
print(run:touch(1, 10)) -- start
print(run:touch(3, 11)) -- false, skipped a gate
print(run:touch(2, 12)) -- split
print(run:touch(3, 16)) -- finish
print(run.time)         -- 6 seconds
run:reset()             -- retains best, bestSplits and wins
```

Pass server timestamps in seconds. Duplicate, out-of-order and backward-time touches return false. The delta is the elapsed time minus the same gate's time on the fastest completed run. Negative means ahead. Partial runs never replace the reference.

## Build and test

Use Node.js 22 or 24 with npm. The test runner uses a pinned Luau Web runtime. Studio players do not need Node.

```sh
npm ci --ignore-scripts
npm run build
npm test
```

The build regenerates the Studio place, the offline place template inside CourseStudio.html and the course map. Tests check that these match the source, compile the game scripts and exercise timing, course validation, simulated multiplayer events and storage failures. With the standalone Luau CLI you can also run `luau Tests.luau` and `luau Suite.luau`.

## Contributing

Please give the course, gate, expected behavior and reproduction steps. Keep personal information out of reports. For a code change, add a regression case, rebuild the generated files and include any manual playtest results. See the [test checklist](GUIDE.md#playtest-checklist) and [MIT license](LICENSE).
