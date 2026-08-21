# College Baseball Trackman DB

A normalized MySQL schema for storing several seasons of national college baseball Trackman data — pitch-level ball flight, batted-ball outcomes, pitch/hit/throw trajectories, and play-by-play context — replacing ad-hoc per-game CSV queries against a shared Trackman access server with a proper relational store.

## Scale

17 tables, most in the 3.5M-row range (pitch-level granularity across multiple seasons and programs):

| Table | Purpose | Rows |
|---|---|---|
| `MainTable` | Central fact table bridging every entity/event per pitch | 3,537,454 |
| `BallFlightData` | Release/movement physics per pitch (velocity, spin, break, location) | 3,604,936 |
| `BattedBallData` / `BattedBallDataExtra` | Contact quality (exit velo, angle, direction, landing) | ~3.55M each |
| `PitchTrajectory` / `HitTrajectory` / `ThrowTrajectory` | Polynomial trajectory coefficients per pitch/hit/throw | ~3.5M each |
| `PlayInfo` | Count, outs, pitch call, play result per pitch | 3,537,454 |
| `CatcherData` / `PlayPosition` | Catcher pop time, exchange, throw/catch positioning | ~3.5M each |
| `GameInfo` | One row per game (teams, stadium, level, league) | 11,459 |
| `PitcherInfo` / `BatterInfo` / `CatcherInfo` | Player bio/identity tables | 12–17K |
| `CollegeBaseballTable` | Original flat ingestion table (~90 columns, one row per pitch) — kept as a raw archive, not used for active querying | 3,604,936 |
| `BallFlightPosition` | Pitch release/position vectors | 3,502,776 |
| `PlayTime` | Timestamps per play | 0 (unpopulated) |

## Design

- **Entity tables** (`PitcherInfo`, `BatterInfo`, `CatcherInfo`, `GameInfo`) hold player/game identity, keyed by natural IDs (`pitcherid`, `batterid`, `catcherid`, `gameuid`).
- **Event tables** (`BallFlightData`, `BattedBallData`, trajectory tables, etc.) hold one row per pitch/play, linked back to entities via `playid`/`gameuid` and to players via a `unique_pitcher_id`/`unique_batter_id`/`unique_catcher_id` hash.
- **`MainTable`** is the central fact table — one row per pitch, with foreign keys into every entity and event table, so a single join from `MainTable` reaches the complete record for any pitch.

## What changed in the last revamp

This schema originally had no primary keys on 8 of its 17 tables, zero foreign key constraints, and no indexes on any join column — every cross-table query was a full unindexed scan across multi-million-row tables. A full audit and fix pass added:

- Primary keys on all 17 tables (surrogate `id` where no natural key existed)
- 31 indexes across every real join/filter column (`playid`, `gameuid`, `unique_pitcher_id`, `unique_batter_id`, `unique_catcher_id`) — cut a representative 3.5M×3.5M row join from 15–40+ minutes down to **47 seconds**
- `MainTable` was found to be silently broken — its 6 bridge columns linking to every other table were 100% NULL despite the table having 3.5M rows. Backfilled and wired up with real foreign keys.
- Found and fixed a genuine data-integrity bug: `CatcherInfo`'s player-ID hash was computed with a different formula than the one used elsewhere in the pipeline, so **100% of catcher-level joins were silently returning zero rows** (pitcher/batter joins were unaffected — confirmed 100% match rate on those). Rekeyed catcher identity on the plain `catcherid` integer instead of the mismatched hash.
- Deduplicated bio tables that had multiple rows per real person (~1,264 duplicate pitchers, ~1,676 duplicate batters, ~936 duplicate catchers) before adding unique constraints.

## Structure

```
sql/schema.sql        table definitions for all 17 tables (no data)
sql/constraints.sql   foreign key constraints, applied after all tables exist
```

## Setting up

```bash
mysql -u root -p your_database < sql/schema.sql
mysql -u root -p your_database < sql/constraints.sql
```

## Notes

Schema only — no data included. The underlying pitch-level data is licensed/aggregated Trackman data pulled from a shared multi-program access server, not something that can be redistributed. This repo documents the storage design, not the dataset itself.
