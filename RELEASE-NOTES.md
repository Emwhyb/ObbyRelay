# ObbyRelay v0.2.0-beta.2

Use the local [place](Skyline.rbxlx) or open [Course Studio](CourseStudio.html) offline.

- Build a set of up to three courses, jump to invalid fields and download an editable draft, Luau module or complete Studio place.
- Append saved drafts without replacing your active project. Undo an entire import at once.
- Navigate up to 80 gates with a single Tab stop and arrow keys. Preview and apply an undoable position correction using both adjacent jumps.
- Race on shared pads with optional character pass-through. See the [configuration](GUIDE.md#racing-together) before integrating custom characters.
- Inspect geometry on Studio startup. Check lobby and pad dimensions as well as position. The HUD handles late course names, redraws leaderboard changes immediately and substitutes mint for hard-to-read accents.
- Keep the last successful global standings visible with a warning during refresh failures. An older read cannot hide a failed best-time write.
- Recover from delayed reads and failed writes. Failed ranking updates can retry separately. A confirmed best can follow a racer who reconnects to the same server during a save, even when the replacement read fails. Departure and shutdown retry previously failed bests across all courses.

Cloud saving stays off by default. Existing course modules without the new option retain normal collisions. Back up custom modules before replacing them.

## Test results and limitations

In a local solo Studio test on January 1, 2027, the avatar spawned in Skyline. The race menu switched to Drift and Summit and moved the avatar to each lobby. The HUD showed 10, 8 and 14 gates respectively and session-only records. Studio performance stats and the chat overlay can obscure part of the course title.

Automated tests cover simulated events and browser exports. Full laps, multiplayer physics, phone controls and live data stores remain unverified. A disconnect during an outage can lose an unsaved best. See the [playtest checklist](GUIDE.md#playtest-checklist).
