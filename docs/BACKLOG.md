# Post-launch backlog

## Phase 3 — retention & live content
- Limited-time event worlds (data-only: add a world to `build_levels.py` + `LevelRepository.worlds`).
- Expanded cosmetic catalogue, bundles, rarity-themed collections.
- Zip lines and conveyor belts (new `Solid` behaviours + builder segments).
- Ghost replay of personal best (record player position at 20 Hz in `GameSession`).
- Analytics: retries per checkpoint, deaths per obstacle, time-to-first-cosmetic.
- Cloud backup and optional accounts (FastAPI + PostgreSQL), save conflict resolution.

## Phase 4 — online
- Global/friends leaderboards with server-validated runs (input replay verification).
- Asynchronous ghost races; real-time races only if demand justifies.
- Moderation, reporting and privacy tooling before any social feature.

## Tech improvements
- Per-face sorting for intersecting decor; GPU instancing via `drawVertices` for scenery.
- Optional Impeller-only shader effects (lava distortion, neon bloom) behind the High quality toggle.
- Audio: replace generated loops with a composed soundtrack per world.
