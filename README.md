# ObbyRelay

A small Roblox toolkit for building timed obstacle courses. The included **Skyline** demo is a ten-gate sprint across floating platforms. Each racer has a separate checkpoint, timer and session best.

## Play Skyline

1. Download [Skyline.rbxlx](./Skyline.rbxlx) using GitHub's **Download raw file** button, or extract the repository ZIP.
2. Open the place file in Roblox Studio and press **Play**. The server builds the course when the game starts.
3. Jump to START and land on each numbered platform in order. Falling returns you to your last gate while the clock keeps running.
4. Land on FINISH to see your time. After four seconds you return to the lobby for another run.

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
