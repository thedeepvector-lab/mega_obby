# Mega Obby Challenge

A colourful **3D obstacle-course platformer built 100% in Flutter/Dart**: no Unity, no native game engine. A small software 3D box engine (perspective camera, flat shading, fog, painter's-algorithm sorting, a single `drawVertices` batch per frame) renders the world. A fixed-timestep physics controller handles running, jumping, coyote time, jump buffering, double jump, moving platforms and hazards.

| | |
|---|---|
| **Worlds** | Sky Starter (1–10) · Lava Rush (11–20) · Neon Nexus (21–30); every 10th level is a boss |
| **Bosses** | Cloud Tower spiral climb · rising-lava escape · neon gauntlet with a timed final stage |
| **Obstacles** | gaps, stairs, beams, movers, lifts, crumbling floors, lava strips, spinners (knock-back and lethal), swinging hammers, laser gates, falling blocks, ice, bounce pads, speed boosts, low-gravity zones |
| **Meta** | coins, XP and player levels, medals and stars, 30 cosmetics in 5 categories, daily missions, a 7-day daily reward, 14 achievements, local leaderboard, profile and stats |
| **Platform** | Android and iOS, offline-first, no account, local saves with backup and migration |

## Quick start

```bash
./tool/setup_platforms.sh     # creates android/ + ios/, icons, splash, minSdk 23, signing hook
flutter pub get
flutter test                  # physics, all 30 levels, renderer smoke test, economy, session
flutter run                   # on a real device for the true feel
```

Requires Flutter ≥ 3.24 (CI pins 3.27.4). The menus run in portrait; gameplay switches to landscape automatically.

## Controls

- **Left thumb:** floating joystick (camera-relative).
- **Right thumb:** JUMP. Tap again in mid-air in double-jump levels.
- **Drag anywhere else:** rotate the camera. The ⊙ button recentres it.
- **Settings:** left-handed layout, control size, camera sensitivity, auto-camera, hazard patterns, reduce motion, 30/60 FPS, music/SFX volume and vibration.

## Project layout

```
lib/
  game/
    math/vec.dart                 Vec3, Mat3, Aabb
    engine/physics_config.dart    all movement tuning (mirrors tool/levels/physics.py)
    engine/level_data.dart        level JSON model
    engine/entities.dart          Solid (static/mover/crumble/pad/faller), Spinner, Pendulum, Laser, Zone, pickups, triggers
    engine/world.dart             GameWorld: deterministic 120 Hz simulation, collisions, hazards, events
    engine/avatar_model.dart      blocky avatar, skins, hats, faces, emotes and animation poses
    render/scene_renderer.dart    3D box renderer (sorting, clipping, shading, patterns, sky, floor, coins, effects)
    render/camera.dart, batch.dart, particles.dart
    session/game_session.dart     state machine: loading → ready → playing ⇄ paused, respawning, completed, error
  data/                           catalogue, economy table, missions, achievements, PlayerData (+ migration)
  state/app_state.dart            progression, rewards (exactly-once), shop, daily, settings
  services/                       level repository, audio + haptics, save store (backup slot)
  screens/                        splash, onboarding, home hub, worlds map, level details, game (HUD, controls,
                                  overlays), avatar, shop, missions, ranks, profile, settings
  widgets/                        arcade buttons, pills, panels, live 3D AvatarScene, logo
assets/
  levels/                         30 generated level JSON files + index.json (metadata + physics constants)
  audio/                          generated SFX (.wav) and music loops (.mp3)
  fonts/                          Lilita One + Fredoka (SIL OFL)
tool/
  levels/build_levels.py          level DSL → JSON, plus the reachability validator
  levels/builder.py, physics.py   course builder and the reference jump physics
  preview/preview.py              renders a level camera view to PNG (Python port of the renderer)
  make_audio.py                   synthesises every sound and music loop (original, royalty-free)
  make_branding.py                launcher icon + splash artwork
  setup_platforms.sh              host project generation and patches
```

## Level pipeline

Levels are data-driven. Each one is a short script in `tool/levels/build_levels.py` built from reusable segments such as `stones`, `stairs`, `mover`, `spinner_pad`, `lasers`, `lowg_section` and `tower`:

```bash
python3 tool/levels/build_levels.py          # regenerate assets/levels/*.json
python3 tool/levels/build_levels.py --check  # CI: validate + fail if assets are stale
python3 tool/preview/preview.py 13 --cp 1 --out /tmp/l13.png
```

The validator fails the build if any level breaks one of these rules:

- **Every jump is possible.** Each required jump must be possible under the real physics (the same 120 Hz integrator the game uses), with a per-world safety margin: 62% of the theoretical maximum in World 1, 72% in World 2 and 80% in World 3. Boost, bounce, low-gravity and double-jump jumps each use their own model.
- **Geometry is clean.** No platform may intersect another, and every surface has head room for a full jump.
- **Checkpoints are safe.** Respawn points are never next to lava, lasers, falling blocks, hammers or launch pads, or under spinners.
- **Each level is complete.** It has a spawn, a finish, a hidden gem, at least 12 coins, checkpoints, and gold < silver < par times.

A Dart test cross-checks that `PhysicsConfig` matches the constants the validator used.

## Economy (initial values, see `lib/data/economy.dart`)

| Event | Reward |
|---|---|
| Complete a beginner / intermediate / advanced level | 50 / 75 / 100 coins |
| Each coin picked up | 1 coin |
| Hidden gem | 10 coins |
| Gold medal | +25 coins |
| Daily mission | 50–150 coins |
| Daily reward (7-day cycle; missing a day never resets it) | 50 → 300 coins |
| Player level-up | 50 coins |

These rules make rewards exactly-once and keep the game fair:

- **Runs:** each run has a unique id, and `AppState.processRun` ignores a repeat. A double tap or a repeated state transition can never pay twice.
- **Purchases, missions and daily rewards:** each one is recorded under a claim id in a ledger.
- **Fairness:** cosmetics never change gameplay.

## Saves

Saves go to `shared_preferences` as versioned JSON:

- **Backup:** every write first copies the previous save to a backup slot. A corrupt main save falls back to it.
- **Migration:** `PlayerData.migrate` upgrades old formats without dropping progress.

## Releasing

- **CI:** `.github/workflows/ci.yml` validates the levels, runs analyze and the tests, builds a debug APK, and runs an iOS no-codesign build.
- **Android release:** `release-android.yml` builds a signed AAB and APK. It needs the `ANDROID_KEYSTORE_*` secrets.
- **iOS:** open `ios/Runner.xcworkspace`, set your team, and archive.

Before submitting to a store, prepare the privacy disclosure ("no data collected"), the age rating, and the screenshots.

See `docs/QA.md` for manual test cases and `docs/BACKLOG.md` for post-launch work.
# mega_obby
