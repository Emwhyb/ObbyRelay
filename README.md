# ObbyRelay

A small Roblox toolkit for building timed obstacle courses. The included **Skyline** demo is a ten-gate sprint across floating platforms. Each racer has a separate checkpoint, timer and session best.

## Play Skyline

1. Download [Skyline.rbxlx](./Skyline.rbxlx) using GitHub's **Download raw file** button, or extract the repository ZIP.
2. Open the place file in Roblox Studio and press **Play**. The server builds the course when the game starts.
3. Jump to START and land on each numbered platform in order. Falling returns you to your last gate while the clock keeps running.
4. Land on FINISH to see your time. After four seconds you return to the lobby for another run.

## Race your best time

Finish once to set a reference time. On your next run, each gate shows how far ahead or behind you are compared with that gate on your fastest completed run. If you reach gate 2 in 3 seconds after reaching it in 4 seconds on your best run, the display reads **1.00s ahead**. A faster split only becomes the new reference if you beat the full course time.

- `run.splits[i]` holds elapsed seconds at gate i. Treat the table as read-only.
- `run.delta` is the difference in seconds from the previous best run at this gate. Negative means ahead. It is nil before the first finish, after reset and at START.
- `run.bestSplits` survives reset. Leaving the server clears your records.

## Playtest and report a problem

Try a slow first lap, then a faster one. Fall after a gate and check that your timer continues. Try a third lap to check the new reference. If anything looks wrong, [open a playtest report](https://github.com/Emwhyb/ObbyRelay/issues/new?title=Skyline%20playtest&body=Version%20or%20commit%3A%20%0ASolo%20or%20multiplayer%3A%20%0AGate%20and%20steps%3A%20%0AExpected%3A%20%0AActual%20times%20or%20behavior%3A%20).

## Use Relay in your own game

Copy Relay.luau into a ModuleScript named Relay in ServerScriptService. Require it from a neighboring server Script. Make one run per player and discard it when they leave.

```luau
local Relay = require(script.Parent.Relay)
local run = Relay.new(3)
print(run:touch(1, 10)) -- start
print(run:touch(3, 11)) -- false, skipped gate 2
print(run:touch(2, 12)) -- split
print(run:touch(3, 16)) -- finish
print(run.time)         -- 6 seconds
run:reset()             -- retains best and wins
```

Use a consistent clock in seconds such as workspace:GetServerTimeNow(). Gate numbers start at 1. Duplicate, out-of-order and backward-time touches return false. The module tracks order and elapsed time. It does not validate player movement or save records between sessions.

## Customize and test

- Edit the route array in Skyline.server.luau to change the horizontal offsets. Each entry adds one platform. Keep jumps within reach and playtest the course.
- Timer.client.luau runs in StarterPlayerScripts. It reads attributes from the local player. The server owns progression.
- Run `luau Tests.luau` from this folder with the Luau CLI. Run `node build.mjs` to rebuild the Studio file after editing the scripts.
- In Studio, test with two players. Verify that one player's fall leaves the other player's timer alone, repeated touches do not add gates, and a slower second run preserves the faster time.

## Contributing

Please include steps to reproduce bugs and the expected result. For changes to gate rules, add a case to Tests.luau and rebuild the place file.

MIT licensed. See [LICENSE](LICENSE).
