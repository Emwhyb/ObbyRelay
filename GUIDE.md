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

## Course Studio

1. Open CourseStudio.html from the downloaded repository. All work stays in the current tab until you save or export. The editor makes no network requests.
2. Pick a preset. Use the numbered buttons or click a pad. Left and right arrow keys work when a numbered button has focus. On narrow screens, scroll the map to reach the far end.
3. Change side offset or height and leave the field to apply. **Insert after** duplicates that gate's offsets one stride farther along the course. The first pad always stays at the origin. Use **Undo** or **Redo** for up to 100 edits.
4. Fix any route warnings. The diagram is a schematic with minimum pad sizes for readability. Use the numbers for exact dimensions. Choose an unused record ID before publishing a changed route.
5. Save a JSON draft for later editing. Use **Open draft** to restore it. The editor accepts whole-stud values, short names made of basic Latin letters, digits, spaces, underscores or dashes, and RGB accents.
6. Use **Preview and copy Luau** or **Export Courses.luau**. This produces a complete one-course module. Back up your existing Courses module, stop Play, then replace the text in ServerScriptService / Courses. To keep multiple routes, copy only the new entry into your existing courses array. The demo supports up to three entries.
7. Press Play in Studio. Check every jump and make a second run to compare times.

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

The menu switches between server and global results when a global store is available. The global top five refreshes every 90 seconds. **Board delayed** means the time saved but the ranking update failed. Reloading the saved record or setting another personal best retries the ranking. **Save failed** means the run may be session-only. If your test reports **Offline** or **Load failed**, check publishing and permissions in the isolated experience. Revert saveRecords to false for offline play.

The server chooses timestamps and checks touch order and proximity. Roblox character physics are still involved. Treat times as casual results. Avoid attaching prizes or valuable rewards to rankings.

## Playtest checklist

| Test | Expected result |
| --- | --- |
| Run each route from START to FINISH | All jumps are reachable and each pad advances once. |
| Deliberately miss a pad | Return to the previous pad. The timer keeps running and falls increase. |
| Restart or switch courses during the finish screen | The old countdown does not move the player later. |
| Play a slower lap after a fast one | The faster reference remains and the HUD shows the difference. |
| Start a local server with two players | Players can race on separate courses without sharing progress. |
| Try a narrow phone and landscape view | Open the menu, scroll to the leaderboard, close it, then jump and restart. |
| Rejoin an isolated test experience with saving enabled | The best time and splits return. Check the board after a refresh. |

## How testing works

Tests.luau covers the reusable race timer. Suite.luau checks layout rules, race transitions, rankings and mocked stores. Smoke.luau supplies a miniature event model to test.mjs, which runs the server and client code against it. It does not reproduce Roblox physics, replication timing, actual data stores or screen rendering. A passing run is a starting point for the manual checks above.
