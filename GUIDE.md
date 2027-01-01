# ObbyRelay setup and field guide

## Install

The simplest option is the [complete Studio place](Skyline.rbxlx). Save a local copy before changing it. It generates the world on Play so you can change the course data and immediately run another test.

To install the full demo manually in an empty test place, create the following objects. Paste each file into the corresponding object. Omit the filename extensions in Studio.

| Location | Class | Names |
| --- | --- | --- |
| ServerScriptService | ModuleScript | Relay, Courses, Layout, Records, Session, Storage, World |
| ServerScriptService | Script | Skyline from Skyline.server.luau |
| StarterPlayer / StarterPlayerScripts | LocalScript | Timer from Timer.client.luau |

The demo sets respawn locations and moves racers below Y = 38 back to their checkpoints. For an existing game that controls spawning, start with Relay alone and connect your own server touch handlers. The demo reserves the ObbyRelay name in Workspace and ReplicatedStorage. It also uses player attributes including Gate, Started, Best and Message.

## Racing together

The demo sets `racersPassThrough = true` so racers can share narrow pads. On spawn and respawn the server assigns direct character body parts in the Default group to ObbyRelayRacers. Parts added later follow the same rule. Custom collision groups, nested accessories and course geometry are left alone. If the group name is already registered or setup fails, the server warns and keeps normal collisions. Set the option to false or omit it for the original behavior.

## Course Studio

1. Open CourseStudio.html from the downloaded repository. All work stays in the current tab until you save or export. The editor makes no network requests.
2. Pick a preset. Use the numbered buttons or click a pad. Tab enters the gate selector once. Left and Right select adjacent gates. Home and End select START and FINISH. Tab again to move on to the editable fields. On narrow screens, scroll the map to reach the far end.
3. Change side offset or height and leave the field to apply. **Insert after** duplicates that gate's offsets one stride farther along the course. The first pad always stays at the origin. The displayed ranges account for the jumps before and after the selected gate. If a gate is outside them, **Fit gate** shows the nearest valid side and height. Select it to move only this gate. If no position fits, check platform width or adjust the neighbors first. Bounds alone cannot guarantee playability. Use **Undo** or **Redo** for up to 100 edits.
4. Use **Add course** to start another route. **Edit course** switches the active route without discarding edits. Choosing a preset replaces only the active route. **Make first** moves that route to the starting position. **Remove course** and reordering both support Undo.
5. Select a route warning to focus the affected field. Course IDs must be unique across the entire list. Export stays disabled until all routes pass. The diagram is a schematic with minimum pad sizes for readability. Use the numbers for exact dimensions. Choose an unused record ID before publishing a changed route.
6. Save a JSON draft for later editing. Single routes retain the original format. Multi-course files store a version number and an ordered courses array. Opening a draft replaces the list and can be undone. Use **Open draft** to restore it. Choose **Append draft** to add a saved route or project after the current routes. The combined limit is three. An invalid file or an oversized list leaves the project unchanged. Duplicate record IDs block export until you rename one. Undo removes the entire import. A new edit or file selection cancels a pending import. The editor accepts whole-stud values, short names made of basic Latin letters, digits, spaces, underscores or dashes, and RGB accents.
7. Choose **Download Studio place** and open ObbyRelay.rbxlx locally. This creates a new place with the listed courses, racer pass-through enabled and record saving off. Keep the JSON draft to edit the layout later. The editor cannot reopen a place file.
8. For an existing installation, use **Preview and copy Luau** or **Export Courses.luau**. This produces a complete module with all one to three routes in order and cloud saving disabled. Back up your existing Courses module, stop Play, then replace the text in ServerScriptService / Courses.
9. Press Play in Studio. Check every jump and make a second run to compare times.

## Design a course

In Studio, stop Play and edit the Courses ModuleScript. In a checkout, edit [Courses.luau](Courses.luau) and run `npm run build`. Replace one entry in the courses list with this short training route.

```luau
{
    id = "training_1",
    title = "Training",
    accent = {90, 210, 255},
    stride = 11, width = 10, depth = 8,
    route = {{0,0}, {3,0}, {1,1}, {-2,1}, {0,0}},
},
```

Each point is an absolute pair of horizontal and vertical offsets from START, in studs. Forward distance is automatic. With stride 11 and depth 8, the gap is 3 studs. The first point is START and the last is FINISH.

- Set one to three courses and two to 80 gates per course. Use unique IDs, for example training_1. Give changed layouts a new ID so their records stay separate.
- Start at {0,0}. X ranges from -22 to 22 and Y from -8 to 50. Consecutive points can move sideways by at most the pad width and vertically by -5 to +2.
- Width ranges from 6 to 16, depth from 6 to 12 and gaps from 2 to 6. The validator checks these bounds. Avatar settings and the approach angle still affect jump difficulty.
- Set finishSeconds from 2 to 30. The menu can immediately restart a run. The previous finish callback cannot reset the new race.

## Saved times and global boards

The default is **session only**. No writes occur in this mode. A session best persists across course changes and resets, then disappears when you leave. The server board ranks connected players by course best.

For an isolated test, publish a separate private test experience under your own account. Follow [Roblox's data store guide](https://create.roblox.com/docs/cloud-services/data-stores) for Studio API access in that test experience only. Set `saveRecords = true` in Courses. Use a positive user ID to exercise persistence. Studio test players with nonpositive IDs stay session-only. Do not point Studio at production data.

| Data | Where it lives |
| --- | --- |
| Best time and corresponding splits in seconds | RelayTimes_v1, scoped by course ID, keyed by user ID |
| Global ranking in integer milliseconds | RelayBoard_v1, same scope and key |
| Current attempt, falls and finish count | Server memory only |

A new personal best triggers a save. UpdateAsync keeps the faster complete run if two servers write at once. A late read cannot replace a faster local time. Failed operations retry up to three attempts. Invalid or newer schemas are left alone. The server waits up to 20 seconds for pending race saves on shutdown. No network write is guaranteed.

If a player rejoins the same server during a save, a confirmed faster result can update the new session even when its read returns an older snapshot. The current timer, wins and gate belong to the new session. This handoff cannot reach another server.

The menu switches between server and global results when a global store is available. The server waits 90 seconds between global refreshes. **Temporarily unavailable** means no successful result is available yet. **Last known results** marks the previous standings during an outage. These can be out of date until the next successful refresh. A failed name lookup shows **Racer** for that entry.

**Board delayed** means the time saved but the ranking update failed. Finishing a slower lap retries just the ranking. Reloading the record also retries the ranking. Concurrent retries for the same record share one request.

**Save failed** keeps the best splits in memory. A read of an older result leaves this warning in place. A confirmed equal or faster result clears the need to retry. Finishing another lap on that course retries the best record even if the next lap is slower. On departure or shutdown the server starts one more save cycle for each course with a previously failed best, even if a different course is active. Pending writes continue without duplication. A write still pending when a player leaves can fail, and an outage or the shutdown deadline can still cost the player that time. After a failed read, a manual restart or returning to that course tries again. If your test reports **Offline** or **Load failed**, check publishing and permissions in the isolated experience. Revert saveRecords to false for offline play.

The server chooses timestamps and checks touch order and proximity. Roblox character physics are still involved. Treat times as casual results. Avoid attaching prizes or valuable rewards to rankings.

## Studio diagnostics

Press Play with Output visible. With the supplied layouts the server should report `[ObbyRelay] Geometry OK: 3 courses, 32 gates. Record saving: off`. The Studio-only check inspects neutral lobby spawns, course attachment to Workspace, lobby and pad dimensions, collision and touch flags, checkpoint identity and coordinates. Fix any reported course and gate before timing runs. A passing check does not establish that a jump is reachable.

If course metadata arrives late, the HUD displays **Loading courses** until it has the count, then uses numbered titles until names arrive. If this persists, look for a server startup error and check the installation table.

## Playtest checklist

| Test | Expected result |
| --- | --- |
| Run each route from START to FINISH | All jumps are reachable and each pad advances once. |
| Deliberately miss a pad | Return to the previous pad. The timer keeps running and falls increase. |
| Restart or switch courses during the finish screen | The old countdown does not move the player later. |
| Play a slower lap after a fast one | The faster reference remains and the HUD shows the difference. |
| Start a local server with two players | Players can race on separate courses without sharing progress. |
| Race through the same gate side by side, then respawn one racer | Both can occupy the pad and advance independently. Repeat with racersPassThrough disabled to compare. |
| Export two routes with the second moved first | Open the downloaded place. Verify menu order, initial spawn, gate counts and session-only records. |
| Set the course accent to black in a local copy | The HUD uses mint for a readable title and current course. The course geometry retains its selected accent. |
| Try a narrow phone and landscape view | Open the menu, scroll to the leaderboard, close it, then jump and restart. |
| Rejoin an isolated test experience with saving enabled | The best time and splits return. Check the board after a refresh. |

## How testing works

Tests.luau covers the reusable race timer. Suite.luau checks layout rules, race transitions, rankings and mocked stores. Smoke.luau supplies a miniature event model to test.mjs, which runs the server and client code against it. It does not reproduce Roblox physics, replication timing, actual data stores or screen rendering. A passing run is a starting point for the manual checks above.


Lifecycle.luau reuses the event fixture with suspended in-memory reads and writes. It exercises out-of-order saves, stale finish callbacks, rejoin after failed reads, final retries on inactive courses and overlapping departure and shutdown without contacting Roblox. Smoke.luau supplies a simulated global board to check that both board switches update immediately without new network events. The simulated output saying "Record saving: requested" refers only to fake stores.

For optional offline editor checks, run `node Editor.test.cjs` with Playwright and its Chromium browser available. Set `CHROMIUM_PATH` to use an existing executable. The test opens the local HTML file at widths of 320, 390 and 1280 pixels and checks draft downloads, legacy import, validation focus, undo, redo, export order and the contents of the downloaded place. The generated XML must match the command-line build for the exported module.
