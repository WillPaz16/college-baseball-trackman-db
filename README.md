# College Baseball Trackman DB

National college baseball Trackman data is delivered as one wide CSV per game — pitch-level rows with ~90 flat columns mixing pitcher, batter, catcher, game, and pitch-physics attributes together, repeated on every row. This project takes that raw per-game CSV format and decomposes it into a proper **Third Normal Form (3NF)** MySQL schema: player and game identity pulled out into their own entity tables, pitch/batted-ball/trajectory data split into event tables, with every non-key attribute depending only on its table's key — no repeated or transitively-dependent data. Several seasons' worth of pitch-level data across multiple programs is stored this way instead of being re-queried from flat CSVs every time.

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

## Design: flat CSV → 3NF

`CollegeBaseballTable` is what the raw import actually looks like — one row per pitch, ~90 columns, every pitcher/batter/catcher/game attribute repeated on every single row that player or game appears in. That repetition is the textbook 3NF violation: a pitcher's name and throwing hand don't depend on the pitch being thrown, they depend only on the pitcher, so storing them on every pitch row means every attribute update requires touching millions of rows and leaves the door open for the same player having inconsistent data across rows.

The normalized schema decomposes that flat structure into:

- **Entity tables** (`PitcherInfo`, `BatterInfo`, `CatcherInfo`, `GameInfo`) — player/game identity, one row per real person or game, keyed by natural IDs (`pitcherid`, `batterid`, `catcherid`, `gameuid`). A pitcher's bio attributes now live in exactly one place.
- **Event tables** (`BallFlightData`, `BattedBallData`, trajectory tables, `PlayInfo`, etc.) — one row per pitch/play, holding only the attributes that actually depend on that specific pitch (release physics, contact quality, count/outs), linked back to entities via `playid`/`gameuid` and player-ID references instead of duplicating their attributes inline.
- **`MainTable`** — the central fact table, one row per pitch, holding only foreign keys into every entity and event table. It doesn't store any descriptive attribute itself; it's purely the join point that reassembles the full record for a given pitch on demand.

`CollegeBaseballTable` is kept as the original flat import, not queried directly — it's the raw source the normalized tables were built from, useful if the decomposition ever needs to be rebuilt or re-verified against the source CSVs.

## Hardening the normalized schema

Splitting the data into 3NF tables is only half the job — the schema also needed integrity constraints and indexes to actually be reliable and fast to query. It originally had no primary keys on 8 of its 17 tables, zero foreign key constraints, and no indexes on any join column, so every cross-table query was a full unindexed scan across multi-million-row tables. A full audit and fix pass added:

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
