# Manual QA checklist (run on physical Android + iOS devices)

## Gameplay
- [ ] Joystick + jump + camera drag work simultaneously (3 fingers); no stuck joystick after a death.
- [ ] Coyote jump: run off a ledge and jump a moment later — it works.
- [ ] Jump buffer: press jump just before landing — the jump fires on touchdown.
- [ ] Each obstacle type behaves and resets: mover, lift, crumbling floor (returns after ~3 s and on respawn), spinner knock-back, lethal spinner, hammer, laser gate (flickers before switching on), low laser, falling block (shadow warns), lava strip, ice, bounce pad, boost pad, low-gravity zone.
- [ ] Checkpoint activates once (sound, flag turns green, toast); falling respawns there facing forward.
- [ ] 2-10: lava rises after 4 s, resets below each checkpoint on respawn; HUD shows distance.
- [ ] 3-10: final stage timer starts at the last checkpoint and restarts on respawn.
- [ ] Pause stops timer, movement and obstacles; resume continues exactly.
- [ ] Backgrounding the app pauses the level and silences audio.
- [ ] Finish triggers once; results show time, medal, rewards; NEXT keeps landscape and loads the next level.

## Progression
- [ ] Rewards match the table in README; replaying grants normal rewards; achievements only once.
- [ ] Rapid taps on claim/buy buttons never double-charge or double-pay.
- [ ] Kill the app mid-level → progress from earlier runs is intact.
- [ ] World 2 unlocks after 1-10 + 12★ in World 1; World 3 after 2-10 + 12★.
- [ ] Daily missions rotate at midnight; finished-but-unclaimed missions stay claimable.

## UI & accessibility
- [ ] All screens on a small phone (iPhone SE / 360 dp Android) and a tablet; safe areas respected.
- [ ] Left-handed layout swaps controls; control size slider resizes them.
- [ ] Hazard patterns visible with greyscale display filter on.
- [ ] Large system font: layouts still fit (text scale is clamped to 1.25).

## Performance
- [ ] 60 FPS on a mid-range device in the busiest levels (2-8, 3-7, 3-10); "Smooth 60 FPS" off gives steady 30.
- [ ] No sustained overheating after 15 minutes of play.
