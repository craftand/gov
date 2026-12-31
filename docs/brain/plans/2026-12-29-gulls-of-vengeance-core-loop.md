# Gulls of Vengeance Core Loop Implementation Plan

## Standing authorizations
Granted 2026-12-29 at GATE 2. Covers this plan's run only.
- unattended: no — every slice runs attended in the main session; the user play-tests S3, S4, S5, S7 and S9
- push: yes — `git push origin integration/gulls-of-vengeance` after each reviewed slice; never force, never another branch
- pr: draft — phase 6 opens a draft PR against main without asking
- notify: PushNotification
- allowed tools: n/a (attended)
- tiers: none
- budget: none


> **For agentic workers:** REQUIRED SUB-SKILL: use `subagent-driven-development` to implement this plan task by task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A playable, timed Run on the Saint John uptown Map: fly the Gull, aim, drop Poop on Humans, score Combos, dodge water squirters.

**Architecture:** An offline Bake turns a committed Overpass response into a committed MapData file. `MapBuilder` turns MapData into meshes at load. A `Run` scene owns Wind, Gull, Aim, Humans and score; `Main` owns the menu, pause and results. Scoring and Ballistics are pure static functions; Poop and Reticle share Ballistics.

**Tech Stack:** Godot 4.8-stable, GDScript, `gl_compatibility`, Jolt physics, mise. No addons, no Python.

**Spec:** docs/brain/specs/2026-12-29-gulls-of-vengeance-core-loop.md

## Acceptance Criteria
1. Running the project on desktop opens a menu and starts a Run on the Saint John uptown Map.
2. The Map shows buildings with generated heights, roads, parks and water (harbour) from OpenStreetMap data, with the OSM credit visible in the menu or credits screen.
3. The player steers the Gull left/right/up/down with WASD or arrows and aims with the mouse in a third-person chase view.
4. Holding right-click locks onto the Human nearest the reticle; the Reticle shows a predicted landing point that accounts for Wind.
5. Left-click drops a Poop with unlimited ammo; Poop falls faster than real gravity.
6. A Poop that lands on a Human scores by Hit Zone: head > torso > legs, with a visible Splat and a score popup.
7. Humans wearing a hat or coat score less (or nothing) on the protected Hit Zone.
8. Consecutive Hits build a Combo multiplier that resets on a miss streak.
9. Some Humans with water squirters fire at the Gull; a hit wobbles the Gull and reduces HP; zero HP ends the Run.
10. Wind direction and strength change randomly during a Run, visibly pushing the Gull and bending Poop.
11. A Run lasts a fixed time (default 2 minutes) and ends on the time limit or zero HP with a results screen showing score and best Combo, and a restart option.
12. Difficulty (Easy/Normal/Hard) changes Reticle precision and Human counter-measure accuracy.
13. Humans walk along sidewalks and footways derived from OSM data.
14. Headless tests for scoring, hit zones, Wind/Poop trajectory and the OSM-to-MapData Bake pass with one command, and the Bake reproduces MapData from a saved Overpass response.

## Global Constraints
- Slice check and full check are the same command: `mise run test`. One suite: `mise run test bake` (the word filters test file names).
- Play by hand: `mise run play`. Open the editor: `mise run edit`. Re-bake the Map: `mise run bake`.
- Godot is pinned to `4.8-stable` in `mise.toml`. GDScript only, `gl_compatibility` only, no addons, no GDExtensions, no threads (ADR-0001).
- MapData v1 is JSON in local metres: origin King Square (45.2737, -66.0582), x east, z south (ADR-0002). The game never calls Overpass.
- Third-party assets must be CC0 (ADR-0003). This plan adds none: everything is primitives.
- Credit text, exact: `Map data © OpenStreetMap contributors, available under the ODbL — openstreetmap.org/copyright`
- Tests cross only the spec's seams: Scoring, Ballistics, Bake, Map builder (fixture MapData), headless Run smoke.
- Names use `GLOSSARY.md` terms: Gull, Poop, Splat, Human, Protection, Hit Zone, Lock-on, Reticle, Counter-measure, Wind, Run, Combo, Map, MapData, Bake.
- Every shell command is one plain call from the worktree root: no `cd`, `&&`, pipes or variables.
- No autoloads: `--script` runs, which the tests use, do not have them as globals. Use `class_name` and static functions.
- Commit the `.uid` and `.import` files Godot writes next to scripts and images; never commit `.godot/`.
- Slice budget: 440 lines / 11 files, excluding KB docs, `.uid`, `.import`, map data files, and the four files copied unchanged in Task 1.
- Physics layers: 1 `world`, 2 `gull`, 3 `hit_zones` (masks 1, 2, 4). A Gull's forward is `-basis.z`.

## Review Focus
1. **Mouse stuck in the game** (Esc or alt-tab while captured): the game pauses and frees the mouse. Task 8 pins the pause; the mouse is a manual check, because headless Godot cannot capture it.
2. **Flying at the edge, into a building or over open harbour:** the Gull stays in bounds, slides along walls, and nothing breaks with no Humans nearby. Pinned in Tasks 7 and 11.
3. **Right-click with no Human near:** free aim continues with no Lock-on. Pinned in Task 12.
4. **The locked Human moves out of reach or is relocated:** Lock-on drops cleanly. Pinned in Task 12.
5. **Restart after a knocked-out Run:** score, Combo, HP and time all start fresh. Pinned in Task 17.

## File Structure
Under `my-game/`:

| Path | Responsibility |
|---|---|
| `main/main.gd`, `main.tscn` | Screen flow, pause, mouse capture |
| `main/menu.*`, `main/results.*` | Menu with difficulty and credit; results with restart |
| `map/map_data.gd` | MapData type, validation, loading |
| `map/osm_bake.gd`, `map/osm_water.gd` | Bake: Overpass → MapData dictionary; harbour and river polygons |
| `map/map_builder.gd` | MapData → meshes and collision |
| `maps/` | Baked MapData, its ODbL notice, `source/` Overpass response and query |
| `run/run.*`, `run/hud.*`, `run/wind.gd`, `run/difficulty.gd`, `run/controls.gd` | One Run and its parts |
| `run/scoring.gd`, `run/scorekeeper.gd`, `run/score_popup.gd` | Points, Combo state, popup |
| `gull/gull.*`, `gull/chase_camera.gd`, `gull/aim.gd` | Flight, camera, Reticle and Lock-on |
| `poop/ballistics.gd`, `poop/poop.gd`, `poop/splat.gd` | Trajectory, projectile, mark |
| `humans/human.gd`, `human_spawner.gd`, `squirter.gd`, `water_shot.gd` | Humans and Counter-measure |
| `tools/bake.gd` | Bake command line |
| `tests/` | Runner, `TestCase`, fixtures, `test_*.gd` |

## Review Slices

| Slice | Tasks | Blocked by | Estimate (lines / files) | What you can see |
|---|---|---|---|---|
| S0 Scaffold | 1 | none | 200 / 9 | Project opens; `mise run test` is green |
| S1 Bake | 2, 3 | S0 | 430 / 8 | `mise run bake` writes the Map |
| S2 Harbour | 4 | S1 | 230 / 4 | Harbour in MapData |
| S3 City | 5, 6 | S2 | 420 / 9 | Saint John on screen |
| S4 Flight | 7, 8 | S3 | 390 / 10 | Fly the Gull in Wind |
| S5 Poop | 9, 10 | S4 | 430 / 11 | Aim and drop Poop |
| S6 Humans | 11, 12 | S5 | 400 / 7 | Humans walk; Lock-on works |
| S7 Scoring | 13, 14 | S6 | 335 / 10 | Score, Combo, popups |
| S8 Squirters | 15 | S7 | 315 / 9 | Humans fire back |
| S9 Run loop | 16, 17 | S8 | 410 / 11 | Menu → Run → results → restart |

**S0 Reviewed:** CHANGES_REQUIRED fixed; re-review 0 critical, 2 deferred to S1 (8f49554 fix 7ae6272) (9237c39..7ae6272) check: green @7ae6272
**S1 Reviewed:** AUDIT_PASSED after 1 fix wave (8a235bc..08cc418) check: green @08cc418
**S2 Reviewed:** CHANGES_REQUIRED fixed; re-review 0 critical, 1 other ruled (94047d2..f897261) check: green @f897261
**S3 Reviewed:** CHANGES_REQUIRED fixed; re-review 0 critical, 1 other ruled (b7b7e92..bc7ab80) check: green @bc7ab80
Live: look and load OK (user screenshot, colours darkened 10% on request); shimmer unconfirmed, carried to S4 play-test
**S4 Reviewed:** CHANGES_REQUIRED fixed; re-review 0 critical, 1 important (vacuous test) fixed; camera collision deferred (0c894c7..383d217) check: green @383d217
Live: OK (user play-test: flight, camera, pause, no shimmer; Wind made stronger 0.4 to 0.8 and a dark-panel Wind readout added on request)
**S5 Reviewed:** CHANGES_REQUIRED fixed; re-review 0 critical, 0 important, minor notes ruled (surviving mutations: cooldown floor, ring tilt on roofs, scan cap; aim offset shrinks permanently on descent, accepted) (d05f4f6..f7b5c28) check: green @f7b5c28
Live: OK (user play-test: looks and feels good; better Splats wanted later)
**S6 Reviewed:** CHANGES_REQUIRED fixed; re-review 0 critical, 0 important; minor ruled (Humans bunch at cut ends in sparse areas; begin worst frame ~38 ms behind Loading; old relocated connection not dropped on spawner swap) (f965324..4c65821) check: green @4c65821
Live: n/a (no play-test planned; bake reclassified living_street/traffic_island, sidewalks 1048 to 1023)
**S7 Reviewed:** APPROVED; follow-ups 65629f7 and ec70a0e re-reviewed, 0 critical; minor ruled (SpeechBubble follows a relocated Human for up to 1.6 s; second react() mid-hop snaps to rest; surviving mutations: react() tween kill, CORE_RAISE) (e0a37d2..ec70a0e) check: green @ec70a0e
Live: OK (user play-test: hits look like poop, reactions visible, HUD readable; Lock-on is hard to use and has little visual cue, left as is and may be removed later)
**S8 Reviewed:** CHANGES_REQUIRED fixed (standards; spec and red team approved); re-review APPROVED, 0 critical, 8 of 8 mutations caught; minor ruled (knocked_out has no listener until Task 16; cooldown counts down out of range; 3D range makes y 45 reachable only within about 12 m horizontally) (b0df028..49a54fc) check: green @49a54fc
Live: PENDING (user play-test of blasters, shots, soak shake and hearts)
**S9 Reviewed:** AUDIT_PASSED after 1 fix wave (standards, spec and red team approved; Results input guard added; 4 of 4 new mutations caught; fix diff checked by the coordinator) (c8c6860..9a5c7e9) check: green @9a5c7e9
Live: PENDING (user plays a whole Run: menu, timer, knock-out and time-up results, restart, back to menu, quit)

---

### Task 1: Project scaffold and test runner

**Files:**
- Create: `.gitignore`, `mise.toml`, `README.md`, `my-game/project.godot`, `my-game/main/main.tscn`
- Create: `my-game/tests/error_catcher.gd`, `my-game/tests/test_case.gd`, `my-game/tests/run_tests.gd`, `my-game/tests/test_main.gd`
- Copy unchanged from the main checkout: `my-game/.editorconfig`, `.gitattributes`, `.gitignore`, `icon.svg`

**Interfaces — Produces:**
- `class_name ErrorCatcher extends Logger`: `var errors: PackedStringArray`; `_log_error` appends every non-warning error.
- `class_name TestCase extends RefCounted`:
  - `var tree: SceneTree`, `var failures: PackedStringArray`
  - `func ok(condition: bool, label: String) -> void`
  - `func eq(actual: Variant, expected: Variant, label: String) -> void`
  - `func near(actual: Variant, expected: Variant, tolerance: float, label: String) -> void` (float, Vector2 or Vector3; vectors compare by distance)
  - `func add(node: Node) -> Node` (adds to the root; the runner frees it after the test)
  - `func step(frames: int) -> void` (awaits that many physics frames)

- [ ] **Step 1: Write `my-game/project.godot`.** Copy the content of `/home/me/git/craftand/game/my-game/project.godot`, then set `config/name="Gulls of Vengeance"`, add `run/main_scene="res://main/main.tscn"` under `[application]`, and add:

```ini
[layer_names]

3d_physics/layer_1="world"
3d_physics/layer_2="gull"
3d_physics/layer_3="hit_zones"
```

- [ ] **Step 2: Copy the four untouched files**

```bash
cp /home/me/git/craftand/game/my-game/icon.svg my-game/icon.svg
cp /home/me/git/craftand/game/my-game/.editorconfig my-game/.editorconfig
cp /home/me/git/craftand/game/my-game/.gitattributes my-game/.gitattributes
cp /home/me/git/craftand/game/my-game/.gitignore my-game/.gitignore
```

- [ ] **Step 3: Write `mise.toml` and the root `.gitignore`** (`.superpowers/`, `.worktrees/`, `.venv/`)

```toml
[tools]
godot = "4.8-stable"

[tasks.test]
description = "Run all headless tests; add a word to filter by file name"
run = [
  "godot --headless --path my-game --import",
  "godot --headless --fixed-fps 60 --path my-game --script res://tests/run_tests.gd --",
]

[tasks.play]
description = "Play the game"
run = ["godot --headless --path my-game --import", "godot --path my-game"]

[tasks.edit]
description = "Open the project in the Godot editor"
run = "godot --editor --path my-game"
```

`--import` registers `class_name` scripts in a fresh checkout. `--fixed-fps 60` turns off real-time sync, so a simulated minute takes milliseconds.

- [ ] **Step 4: Write the failing test** `tests/test_main.gd` (`extends TestCase`)

```gdscript
func test_main_scene_boots() -> void:
	var path: String = ProjectSettings.get_setting("application/run/main_scene")
	eq(path, "res://main/main.tscn", "main scene")
	add(load(path).instantiate())
	await step(5)
```

- [ ] **Step 5: Write the runner.** `run_tests.gd` (`extends SceneTree`):
  - Load each `res://tests/test_*.gd` (skip `test_case.gd`) whose name contains the optional user argument.
  - For each method starting with `test_`, make a new instance, set `tree`, `await` it, then free its added nodes and wait one frame.
  - A test fails if `failures` is non-empty **or** the `ErrorCatcher` saw an error. A script that fails to load is a failure. Zero tests run is a failure.
  - Print one line per test and a summary `N passed, M failed`; quit with 1 on any failure, else 0.

  Register the catcher with `OS.add_logger(catcher)`. GDScript runtime errors do not stop the process, so without the catcher a crashed test would pass.

- [ ] **Step 6: Run it and see it fail.** Run: `mise run test`. Expected: exit 1, `test_main_scene_boots` fails because `main.tscn` is missing.
- [ ] **Step 7: Create `main/main.tscn`:** root `Node` named `Main` with a child `Label` reading `Gulls of Vengeance`.
- [ ] **Step 8: Run it and see it pass.** Run: `mise run test`. Expected: `1 passed, 0 failed`.
- [ ] **Step 9: Prove the runner can fail.** Temporarily add `test_canary` with the body `var x = null` and `x.boom()`. Run `mise run test`; expected exit 1 naming `test_canary`. Remove it.
- [ ] **Step 10: Write `README.md`:** what the game is, install mise, then `mise install`, `mise run play`, `mise run edit`, `mise run test`, and a line saying scenes are the `.tscn` files and F5 in the editor plays the game.
- [ ] **AC Check:** AC14: `mise run test` is the single command, and Step 9 shows it reports failures.
- [ ] **Step 11: Commit**

```bash
git add .gitignore mise.toml README.md my-game
git commit -m "chore: add Godot project and headless test runner"
```

### Task 2: MapData and Bake for buildings

**TDD: yes — follow the `tdd` skill at the Bake seam.**

**Files:**
- Create: `my-game/map/map_data.gd`, `my-game/map/osm_bake.gd`
- Test: `my-game/tests/test_bake.gd`

**Interfaces — Produces:**
- MapData v1 JSON keys: `version` (1), `name`, `attribution` (the exact credit text), `origin` `{lat, lon}`, `bounds` `[x, z, width, depth]`, `terrain` (null, reserved for a height field), `buildings` `[{id, height, footprint}]`, `roads` `[{kind, width, points}]`, `water`, `parks`, `sidewalks` (lists of point lists), `crossings` (point list). A point is `[x, z]` rounded to 0.01. Rings are not closed (the last point differs from the first).
- `class_name MapData extends RefCounted`:
  - `const VERSION := 1`
  - `static func problems(data: Dictionary) -> PackedStringArray` (empty when valid; one line per wrong version, missing key, ring under 3 points, or height ≤ 0)
  - `static func from_dict(data: Dictionary) -> MapData`, `static func load_file(path: String) -> MapData` (on problems: `push_error` and return null)
  - Fields: `name: String`, `attribution: String`, `bounds: Rect2`, `buildings: Array[Dictionary]` (`id: int`, `height: float`, `footprint: PackedVector2Array`), `roads: Array[Dictionary]` (`kind: String`, `width: float`, `points: PackedVector2Array`), `water`, `parks`, `sidewalks: Array[PackedVector2Array]`, `crossings: PackedVector2Array`. `Vector2.y` holds z.
- `class_name OsmBake extends RefCounted`:
  - `static func bake(overpass: Dictionary, area: Dictionary) -> Dictionary`, with `area = {name, origin = {lat, lon}, south, west, north, east}`
  - `static func project(lat: float, lon: float, origin: Dictionary) -> Vector2`
  - `static func stitch(lines: Array[PackedVector2Array], may_reverse: bool) -> Array[PackedVector2Array]` (joins lines sharing end points into chains or closed rings)

- [ ] **Step 1: Write failing tests.** Build a tiny Overpass dictionary in the test with a helper that turns metre offsets into lat/lon using the constants 111320·cos(45.2737°) and 110540. Use a ±500 m area.

| Test | Assertion |
|---|---|
| `test_axes` | `project(45.2747, -66.0582)` is near `(0, -110.54)`; `project(45.2737, -66.0572)` is near `(78.34, 0)`; tolerance 0.05 |
| `test_height_from_tags` | `height=50` → 50.0; `height="6 m"` → 6.0; `building:levels=4` → 12.8; `height` wins over levels |
| `test_height_from_rules` | way id 500, 10×10 m, `building=yes` → 9.0; id 500, `building=garage` → 3.0; `building=church` → 18.0 |
| `test_footprint_is_open_ring` | a closed 5-node square gives 4 points |
| `test_building_relation` | a relation with its outer ring split across two ways gives 1 building; inner rings are ignored |
| `test_building_outside_area_is_dropped` | footprint centre beyond the bounds → 0 buildings |
| `test_problems` | a baked result gives `[]`; `version=2` gives 1 problem; removing `roads` gives 1 problem |

- [ ] **Step 2: Run and see them fail.** Run: `mise run test bake`. Expected: exit 1, `OsmBake` not declared.
- [ ] **Step 3: Implement.** Height order: `height` tag, then `building:levels` × 3.2, then rules. Rules use `t = (id % 1000) / 1000.0` so every Bake is identical:

| Kind or footprint area | Height (m) |
|---|---|
| garage, shed, roof | 3 |
| church | 18 |
| under 80 m² | 4 + 2t |
| under 250 m² | 7 + 4t |
| under 800 m² | 9 + 6t |
| larger | 12 + 10t |

- [ ] **Step 4: Run and see them pass.** Run: `mise run test bake`. Expected: exit 0.
- [ ] **AC Check:** AC2: height and footprint tests prove OSM buildings get heights. AC14: the Bake is tested.
- [ ] **Step 5: Commit**

```bash
git add my-game
git commit -m "feat(map): bake OSM buildings into MapData"
```

### Task 3: Bake roads, parks and sidewalks; commit the uptown Map

**TDD: yes — follow the `tdd` skill at the Bake seam.**

**Files:**
- Modify: `my-game/map/osm_bake.gd`, `my-game/tests/test_bake.gd`, `mise.toml`
- Create: `my-game/tools/bake.gd`, `my-game/maps/LICENSE-ODbL.md`
- Create (data): `my-game/maps/saint_john_uptown.json`, `my-game/maps/source/saint_john_uptown.osm.json.gz`, `my-game/maps/source/saint_john_uptown.overpassql`

**Interfaces:**
- Consumes: `OsmBake.bake`, `MapData.load_file`.
- Produces: `OsmBake.UPTOWN` (the area: name `Saint John uptown`, King Square origin, south 45.255, west -66.085, north 45.285, east -66.035); `static func read_overpass(path: String) -> Dictionary`; `static func to_text(map: Dictionary) -> String` (compact `JSON.stringify` plus a newline).

- [ ] **Step 1: Add the source data.** Write `saint_john_uptown.overpassql` with the content of `/home/me/git/craftand/game/.superpowers/brain/seagull-godot/data/q_wide.overpassql`, then:

```bash
cp /home/me/git/craftand/game/.superpowers/brain/seagull-godot/data/overpass_uptown_wide.json.gz my-game/maps/source/saint_john_uptown.osm.json.gz
```

- [ ] **Step 2: Write failing tests**

| Test | Assertion |
|---|---|
| `test_road_kinds_and_widths` | `primary` 12, `secondary` 10, `tertiary` 9, `residential` 7, `primary_link` 6, `service` 4, `footway` 2.5; `proposed` is dropped |
| `test_road_is_clipped_to_bounds` | a road from x=0 to x=900 ends at x=500 |
| `test_sidewalks` | `footway`, `path`, `pedestrian` and `living_street` ways become sidewalks; `footway=crossing` ways, `indoor=yes` ways and `steps` do not |
| `test_crossings` | a `highway=crossing` node at x=10, z=20 gives `[10, 20]` |
| `test_parks` | `leisure=park`, `landuse=grass` and `natural=wood` closed ways become parks, clipped to bounds |
| `test_uptown_matches_committed_map` | `to_text(bake(read_overpass(source), UPTOWN))` equals the committed file text; `problems` is empty; 4630 buildings; at least 900 sidewalks; more than 200 crossings |

- [ ] **Step 3: Run and see them fail.** Run: `mise run test bake`. Expected: exit 1.
- [ ] **Step 4: Implement.**
  - Widths: motorway and trunk 12, unclassified and living_street 7, other `_link` kinds 6, track 4, cycleway, path, pedestrian and steps 2.5. Drop any kind not listed here or in the test.
  - Clip with `Geometry2D.intersect_polyline_with_polygon` and `intersect_polygons`. Keep only the outer ring of park relations.
  - `read_overpass`: `FileAccess.get_file_as_bytes(path).decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)`, then parse the JSON.
  - `tools/bake.gd` (`extends SceneTree`) bakes `UPTOWN`, prints counts, writes the file, and quits 1 without writing if `problems` is non-empty.
  - Add to `mise.toml`:

```toml
[tasks.bake]
description = "Rebuild the Saint John uptown MapData from the saved Overpass response"
run = [
  "godot --headless --path my-game --import",
  "godot --headless --path my-game --script res://tools/bake.gd",
]
```

- [ ] **Step 5: Write `maps/LICENSE-ODbL.md`:** the exact credit text; that every file in `maps/` is available under the ODbL 1.0 (https://opendatacommons.org/licenses/odbl/1-0/); the source timestamp `2026-12-30T01:12:02Z`; and that `mise run bake` rebuilds it.
- [ ] **Step 6: Bake.** Run: `mise run bake`. Expected: prints `buildings 4630` and writes `my-game/maps/saint_john_uptown.json`.
- [ ] **Step 7: Run and see them pass.** Run: `mise run test`. Expected: exit 0.
- [ ] **AC Check:** AC13: sidewalks come from OSM ways. AC14: `test_uptown_matches_committed_map` reproduces MapData from the saved response.
- [ ] **Step 8: Commit**

```bash
git add mise.toml my-game
git commit -m "feat(map): bake Saint John uptown roads, parks and sidewalks"
```

### Task 4: Harbour and river polygons

**TDD: yes — follow the `tdd` skill at the Bake seam.**

**Files:**
- Create: `my-game/map/osm_water.gd`
- Modify: `my-game/map/osm_bake.gd`, `my-game/maps/saint_john_uptown.json` (re-baked)
- Test: `my-game/tests/test_bake.gd`

**Interfaces:**
- Consumes: `OsmBake.stitch`.
- Produces: `class_name OsmWater`, `static func polygons(coast: Array[PackedVector2Array], areas: Array[PackedVector2Array], bounds: Rect2) -> Array[PackedVector2Array]`; `bake` fills `water` with it.

- [ ] **Step 1: Write failing tests** through `OsmBake.bake`, using `Geometry2D.is_point_in_polygon` on the result

| Test | Assertion |
|---|---|
| `test_coastline_makes_sea_on_its_right` | one coastline running west → east through z=0 across the bounds: (0, 200) is water, (0, -200) is not |
| `test_reversed_coastline_flips_the_sea` | the same line east → west: (0, -200) is water, (0, 200) is not |
| `test_two_coastlines_make_a_channel` | west → east at z=200 and east → west at z=-200: (0, 300) and (0, -300) are water, (0, 0) is not |
| `test_split_coastline_is_joined` | a coastline given as two ways gives 1 polygon |
| `test_water_relation` | a `natural=water` relation with its outer ring split in two gives 1 polygon |
| `test_uptown_water` | harbour (45.2690, -66.0690) and Courtenay Bay (45.2700, -66.0455) are water; King Square (45.2737, -66.0582) and Fort Howe (45.2771, -66.0718) are not; no building's average footprint point is in water; every water polygon triangulates |

- [ ] **Step 2: Run and see them fail.** Run: `mise run test bake`. Expected: exit 1.
- [ ] **Step 3: Implement.** OSM draws coastlines with land on the left and water on the right. Algorithm for the open coastline:
  1. `stitch` coastline ways with `may_reverse = false` (their direction carries meaning), then clip each chain to `bounds`. Each piece now starts and ends on the edge.
  2. Give every edge point a perimeter distance: from the top-left corner (min x, min z) along the top, down the right, back along the bottom, up the left.
  3. Take a piece as the start of a ring. From its end, move in increasing perimeter distance, wrapping, to the nearest piece start, adding each corner passed. If that start is the ring's own, close it; otherwise append that piece and repeat.
  4. Continue until every piece is used.

  Water areas (closed ways, and relation outer rings stitched with `may_reverse = true`) are clipped to `bounds` and appended. Inner rings are ignored. A working prototype of this algorithm is `/home/me/git/craftand/game/.superpowers/brain/seagull-godot/data/bake_proto.gd.txt`, and its result is `sea_proto.png` beside it.
- [ ] **Step 4: Re-bake.** Run: `mise run bake`. Expected: the printed water count is above 0.
- [ ] **Step 5: Run and see them pass.** Run: `mise run test`. Expected: exit 0.
- [ ] **AC Check:** AC2: `test_uptown_water` proves the harbour is in the Map data.
- [ ] **Step 6: Commit**

```bash
git add my-game
git commit -m "feat(map): build harbour polygons from OSM coastline"
```

### Task 5: Map builder

**TDD: yes — follow the `tdd` skill at the Map builder seam.**

**Files:**
- Create: `my-game/map/map_builder.gd`, `my-game/tests/fixtures.gd`
- Test: `my-game/tests/test_map_builder.gd`

**Interfaces:**
- Consumes: `MapData`.
- Produces:
  - `class_name MapBuilder extends Node3D`: `func build(map: MapData) -> Dictionary` (a coroutine; returns `{buildings, roads, water, parks, triangulation_failures}` as ints). Child nodes: `Ground` (StaticBody3D), `Buildings`, `Surfaces`.
  - `class_name Fixtures`: `static func small_map() -> MapData`: bounds (-100, -100, 200, 200); one 10×10 m building 12 m tall covering x 30..40, z 30..40; one 7 m residential road from (-90, -20) to (90, -20); one park x -40..-20, z 20..40; one water area x 60..90, z -90..-60; one sidewalk (-50, 0) → (50, 0); one crossing (0, -20).

- [ ] **Step 1: Write failing tests**

| Test | Assertion |
|---|---|
| `test_counts` | `small_map` gives 1 of each kind and 0 failures |
| `test_roof_height` | a physics ray down from (35, 50, 35) on mask 1 hits y near 12.0 |
| `test_ground` | a ray down from (0, 50, 0) hits y near 0.0 |
| `test_faces_point_outward` | for every triangle in the `Buildings` meshes, `(b - a).cross(c - a).dot(normal) < 0` (Godot front faces are clockwise), and each wall normal points away from (35, 35) |
| `test_reversed_footprint` | the same building with its points reversed still passes the outward check |
| `test_uptown_builds` | the committed Map gives 4630 buildings and 0 triangulation failures |

- [ ] **Step 2: Run and see them fail.** Run: `mise run test map_builder`. Expected: exit 1.
- [ ] **Step 3: Implement.**
  - Merge buildings into one mesh per 250 m square chunk, flat roofs from `Geometry2D.triangulate_polygon`, each chunk with a `ConcavePolygonShape3D` on layer 1. Normalise winding with `Geometry2D.is_polygon_clockwise`.
  - Vertex colours with one shared `StandardMaterial3D` (`vertex_color_use_as_albedo`). Pick each building's colour from a 6-colour brick, sandstone and pastel palette by `id % 6`.
  - Flat surfaces, also chunked, no collision: parks y 0.05, water y 0.10, roads y 0.15. A road is one quad per segment, lengthened by 0.3 × width at each end to hide gaps.
  - `Ground`: a box collider and plane, top at y 0, covering bounds plus 200 m.
  - `await get_tree().process_frame` whenever more than 8 ms has passed since the last yield (ADR-0002).
- [ ] **Step 4: Run and see them pass.** Run: `mise run test`. Expected: exit 0.
- [ ] **AC Check:** AC2: counts, roof height and the uptown build prove the Map becomes geometry.
- [ ] **Step 5: Commit**

```bash
git add my-game
git commit -m "feat(map): build city meshes from MapData"
```

### Task 6: Run scene showing the city

**TDD: yes — follow the `tdd` skill at the headless Run smoke seam.**

**Files:**
- Create: `my-game/run/run.gd`, `my-game/run/run.tscn`, `my-game/main/main.gd`
- Modify: `my-game/main/main.tscn`, `my-game/tests/fixtures.gd`
- Test: `my-game/tests/test_run.gd`, `my-game/tests/test_main.gd`

**Interfaces — Produces:**
- `class_name Run extends Node3D`: `signal started`; `var playing := false`; `var map: MapData`; `func begin(map_data: MapData, run_seed: int) -> void` (coroutine: builds the Map, sets `playing`, emits `started`). Scene children: `MapBuilder`, `Sun` (DirectionalLight3D with shadows), `WorldEnvironment` (procedural sky, light fog), `Camera`.
- `class_name Main extends Node`: `const MAP_PATH := "res://maps/saint_john_uptown.json"`; `var run: Run`; `func start_run() -> void`.
- `Fixtures.start_run(test: TestCase, run_seed := 1) -> Run`: adds `run.tscn`, awaits `begin(small_map(), run_seed)`, returns it.

- [ ] **Step 1: Write failing tests:** `test_run_begins` (after `Fixtures.start_run`, `playing` is true) and, in `test_main.gd`, `test_main_starts_uptown` (step up to 600 frames until `main.run.playing`; then `main.run.map.name` is `Saint John uptown`).
- [ ] **Step 2: Run and see them fail.** Run: `mise run test`. Expected: exit 1.
- [ ] **Step 3: Implement.** `Main` starts a Run in `_ready` for now and shows `Loading…` until `started`. Place the camera at (0, 350, 500) looking at the origin, near 0.5, far 3000.
- [ ] **Step 4: Run and see them pass.** Run: `mise run test`. Expected: exit 0.
- [ ] **Step 5: Look at it.** Run: `mise run play`. Expected: the peninsula with harbour on both sides, streets, green areas and varied building heights.
- [ ] **AC Check:** AC1: `test_main_starts_uptown` starts a Run on the real Map (the menu arrives in Task 17). AC2: Step 5 shows it.
- [ ] **Step 6: Commit**

```bash
git add my-game
git commit -m "feat(run): show Saint John uptown"
```

### Task 7: Gull flight and Wind

**TDD: yes — follow the `tdd` skill at the headless Run smoke seam.**

**Files:**
- Create: `my-game/gull/gull.gd`, `my-game/gull/gull.tscn`, `my-game/run/wind.gd`, `my-game/run/controls.gd`
- Modify: `my-game/run/run.gd`, `my-game/run/run.tscn`
- Test: `my-game/tests/test_run.gd`

**Interfaces — Produces:**
- `class_name Controls`: `static func register() -> void` (safe to call twice; adds missing InputMap actions): `fly_left` A/←, `fly_right` D/→, `fly_up` W/↑, `fly_down` S/↓, `drop_poop` left mouse, `lock_on` right mouse, `pause` Esc. Use physical keycodes.
- `class_name Wind extends RefCounted`: `var current: Vector3`; `func _init(wind_seed: int)`; `func advance(delta: float) -> void`; `static func steady(value: Vector3) -> Wind` (never changes).
- `class_name Gull extends CharacterBody3D`: `@export var forward_speed := 14.0`, `turn_speed_deg := 100.0`, `climb_speed := 10.0`; `var wind := Vector3.ZERO`; `var bounds: Rect2`; `velocity` holds its real velocity. Layer 2, mask 1.
- `Run`: `var gull: Gull`, `var wind: Wind`.

- [ ] **Step 1: Write failing tests.** Use `Input.action_press` and `action_release`; set `run.wind = Wind.steady(Vector3.ZERO)` unless Wind is the subject.

| Test | Assertion |
|---|---|
| `test_gull_flies_forward` | 60 frames move it 14 m toward -z (tolerance 0.5) |
| `test_gull_steers` | `fly_right` for 30 frames ends with x above the start and `fly_left` with x below; `fly_up` raises y and `fly_down` lowers it |
| `test_wind_pushes_gull` | steady (8, 0, 0) for 60 frames drifts x by 6.4 (tolerance 0.3) |
| `test_wind_changes` | over 60 simulated seconds `wind.current` always has y = 0 and length ≤ 8, and takes at least 3 directions more than 30° apart |
| `test_wind_repeats_for_a_seed` | two Runs with seed 7 have the same `wind.current` after 600 frames |
| `test_gull_stays_in_bounds` | after 60 s flying straight, its x and z are inside `map.bounds`; holding `fly_up` for 10 s ends at y 45, holding `fly_down` for 10 s ends at y 4 (tolerance 0.1) |
| `test_gull_does_not_enter_buildings` | placed at (35, 6, 60) facing -z, after 180 frames it is never inside x 30..40, z 30..40 below y 12 |

- [ ] **Step 2: Run and see them fail.** Run: `mise run test run`. Expected: exit 1.
- [ ] **Step 3: Implement.**
  - Gull: start at (0, 30, 0). `velocity` = heading × speed + climb + `wind * 0.8`, then `move_and_slide()`. Clamp y to 4..45 (`const CEILING := 45.0`) and x, z to `bounds`. Bank up to 35° when turning (visual child only).
  - Build the look from primitives in `gull.tscn`: white capsule body, sphere head, orange cone beak, two grey box wings that flap with a sine in code.
  - Wind: pick a new random direction and a strength of 0–8 m/s every 6–12 s, and move `current` toward it at 2 m/s per second. Use its own `RandomNumberGenerator`.
  - Run: create `Wind` from `run_seed` in `begin`; each physics frame while `playing`, advance it and copy `current` to `gull.wind`.
- [ ] **Step 4: Run and see them pass.** Run: `mise run test`. Expected: exit 0.
- [ ] **AC Check:** AC3: the steering test. AC10: the push and change tests.
- [ ] **Step 5: Commit**

```bash
git add my-game
git commit -m "feat(gull): fly the Gull with Wind"
```

### Task 8: Chase camera and pause

**TDD: yes — follow the `tdd` skill at the headless Run smoke seam.**

**Files:**
- Create: `my-game/gull/chase_camera.gd`
- Modify: `my-game/run/run.gd`, `my-game/run/run.tscn`, `my-game/main/main.gd`
- Test: `my-game/tests/test_run.gd`, `my-game/tests/test_main.gd`

**Interfaces — Produces:** `class_name ChaseCamera extends Camera3D`: `var target: Node3D`. `Main`: `func set_paused(value: bool) -> void`.

- [ ] **Step 1: Write failing tests**
  - `test_camera_follows_gull`: after 120 frames the camera is 6–16 m from the Gull and behind it (`(camera - gull).dot(gull forward) < 0`).
  - `test_pause_action_toggles`: during a Run, sending a pressed `InputEventAction` for `pause` with `Input.parse_input_event`, then `step(2)`, sets `tree.paused` to true; a second sets it to false.
  - `test_losing_focus_pauses`: `main.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)` pauses. End each pause test with `tree.paused = false`.
- [ ] **Step 2: Run and see them fail.** Run: `mise run test`. Expected: exit 1.
- [ ] **Step 3: Implement.** Camera: 9 m behind and 5 m above, smoothed, looking at a point 12 m ahead of and 8 m below the Gull so the street stays visible. `Main` has `process_mode = ALWAYS` and `Run` has `PAUSABLE`. Playing captures the mouse; paused shows it with a `Paused — press Esc` label.
- [ ] **Step 4: Run and see them pass.** Run: `mise run test`. Expected: exit 0.
- [ ] **Step 5: Fly it.** Run: `mise run play`. Expected: WASD and arrows steer, the camera follows, Wind drifts the Gull, Esc and alt-tab pause and free the mouse, and resuming captures it again.
- [ ] **AC Check:** AC3: third-person chase view, by test and by hand.
- [ ] **Step 6: Commit**

```bash
git add my-game
git commit -m "feat(gull): add chase camera and pause"
```

### Task 9: Ballistics

**TDD: yes — follow the `tdd` skill at the Ballistics seam.**

**Files:**
- Create: `my-game/poop/ballistics.gd`
- Test: `my-game/tests/test_ballistics.gd`

**Interfaces — Produces:** `class_name Ballistics`, all static:
- `const POOP_GRAVITY := 25.0`, `WIND_PUSH := 0.6`, `MAX_THROW := 15.0`, `MAX_FALL_TIME := 10.0`
- `func fall_time(height: float) -> float` (from rest; height is at least 0.1)
- `func position_at(start: Vector3, velocity: Vector3, wind: Vector3, time: float) -> Vector3`
- `func landing_point(start: Vector3, velocity: Vector3, wind: Vector3, ground_y := 0.0) -> Vector3`
- `func launch_velocity(start: Vector3, target: Vector3, gull_velocity: Vector3) -> Vector3` (y is 0; ignores Wind; differs from the Gull's horizontal velocity by at most `MAX_THROW`)
- `func segment_hit(space: PhysicsDirectSpaceState3D, start: Vector3, velocity: Vector3, wind: Vector3, from_time: float, to_time: float, mask: int) -> Dictionary` (the `intersect_ray` result, areas included)
- `func first_hit(space: PhysicsDirectSpaceState3D, start: Vector3, velocity: Vector3, wind: Vector3, mask: int) -> Dictionary` (steps `segment_hit` by 0.05 s; empty after `MAX_FALL_TIME`)

- [ ] **Step 1: Write failing tests** (tolerance 0.01 unless given)

| Test | Assertion |
|---|---|
| `test_falls_faster_than_real_gravity` | 50 m takes 2.0 s (real gravity takes about 3.19 s) |
| `test_landing_without_wind` | start (0, 50, 0), velocity (0, 0, -10) → (0, 0, -20) |
| `test_wind_bends_landing` | the same with Wind (5, 0, 0) → (6, 0, -20) |
| `test_landing_on_a_roof` | the same without Wind, `ground_y` 37.5 → (0, 37.5, -10) |
| `test_launch_reaches_target` | start (0, 50, 0), target (10, 0, -20), Gull velocity (0, 0, -10) → (5, 0, -10) |
| `test_launch_is_limited` | the same with target (100, 0, -20) → (15, 0, -10) |
| `test_launch_at_or_below_target_height` | start y 0, target y 2 → every component is finite |
| `test_first_hit_matches_landing` | above a ground box, `first_hit(...).position` is within 0.2 of `landing_point` with Wind (5, 0, 0) |

- [ ] **Step 2: Run and see them fail.** Run: `mise run test ballistics`. Expected: exit 1.
- [ ] **Step 3: Implement.** `start + velocity·t + ½·(wind·WIND_PUSH + down·POOP_GRAVITY)·t²`.
- [ ] **Step 4: Run and see them pass.** Run: `mise run test ballistics`. Expected: exit 0.
- [ ] **AC Check:** AC5: faster than real gravity. AC10: Wind bends the landing. AC14: trajectory tests.
- [ ] **Step 5: Commit**

```bash
git add my-game
git commit -m "feat(poop): add Poop ballistics"
```

### Task 10: Aim, Reticle, Poop and Splat

**TDD: yes — follow the `tdd` skill at the headless Run smoke seam.**

**Files:**
- Create: `my-game/gull/aim.gd`, `my-game/poop/poop.gd`, `my-game/poop/splat.gd`, `my-game/run/difficulty.gd`
- Modify: `my-game/run/run.gd`, `my-game/run/run.tscn`, `my-game/main/main.gd`, `my-game/tests/fixtures.gd`
- Test: `my-game/tests/test_run.gd`

**Interfaces:**
- Consumes: `Ballistics`, `Gull.velocity`, `Wind.current`.
- Produces:
  - `class_name Difficulty extends RefCounted`: `var label: String`, `var reticle_error: float` (metres); `static func easy()`, `normal()`, `hard()` returning `Difficulty` with errors 0.0, 0.6, 1.5.
  - `class_name Aim extends Node3D`: `var gull: Gull`, `wind: Vector3`, `difficulty: Difficulty`; `func move(mouse_pixels: Vector2) -> void`; `var launch_velocity: Vector3`; `var landing_point: Vector3` (true); `var reticle_point: Vector3` (shown, includes the difficulty error).
  - `class_name Poop extends Node3D`: `signal landed(hit: Dictionary)`; `func launch(start: Vector3, velocity: Vector3, wind: Vector3) -> void`. `hit` is the ray result, or empty if it expired.
  - `class_name Splat extends MeshInstance3D`: `static func place(parent: Node3D, point: Vector3, normal: Vector3) -> Splat`; group `splats`.
  - `Run.begin(map_data, run_seed, difficulty := Difficulty.normal())`; `Fixtures.start_run(test, run_seed := 1, difficulty := Difficulty.easy())`; `Run.spawn_poop(start: Vector3, velocity: Vector3) -> Poop`; `Run.aim: Aim`; `signal poop_landed(hit: Dictionary)`.

- [ ] **Step 1: Write failing tests**

| Test | Assertion |
|---|---|
| `test_poop_lands_on_reticle` | Easy, steady Wind (5, 0, 0): press `drop_poop` for one frame, record `aim.reticle_point`; the landed position is within 0.5 |
| `test_mouse_moves_the_reticle` | `aim.move(Vector2(200, 0))` moves the Reticle to the Gull's right by more than 3 m; `aim.move(Vector2(0, -200))` moves it forward |
| `test_wind_moves_the_reticle` | Wind (8, 0, 0) puts `landing_point.x` above its no-Wind value |
| `test_unlimited_poop` | holding `drop_poop` for 1200 frames lands at least 65 Poops, and exactly 60 nodes are in `splats` |
| `test_poop_lands_on_roof` | `spawn_poop(Vector3(35, 30, 35), Vector3.ZERO)` lands at y near 12 |
| `test_difficulty_blurs_the_reticle` | over 300 frames the largest distance from `reticle_point` to `landing_point` is 0 on Easy, and on Hard is over 0.75 and at most 1.5 |

- [ ] **Step 2: Run and see them fail.** Run: `mise run test run`. Expected: exit 1.
- [ ] **Step 3: Implement.**
  - Aim point: where a Poop would land with no throw, plus a mouse offset in the Gull's right and forward directions. 0.05 m per pixel, at most 25 m long.
  - `launch_velocity` comes from `Ballistics.launch_velocity`, which ignores Wind, so Wind visibly shifts the Reticle and the player corrects for it. `landing_point` comes from `first_hit` on mask 1 | 4, or `landing_point` if nothing is hit.
  - Reticle error: a slow drifting offset from two sines, never longer than `reticle_error`. Show the Reticle as a bright flat ring, unshaded, drawn over the ground, scaled up by the error.
  - Poop keeps the Wind from the moment of the drop. It moves by `position_at` and checks `segment_hit` each physics frame, mask 1 | 4. After `MAX_FALL_TIME` it emits an empty hit. Then it frees itself.
  - One Poop at most every 0.25 s while `drop_poop` is held.
  - Splat: a flattened white disc on the surface; the oldest goes when there are more than 60.
  - `Main` passes mouse motion to `run.aim.move` only while a Run is playing and not paused.
- [ ] **Step 4: Run and see them pass.** Run: `mise run test`. Expected: exit 0.
- [ ] **Step 5: Try it.** Run: `mise run play`. Expected: the ring follows the mouse, slides with Wind, and Splats land on it.
- [ ] **AC Check:** AC3: mouse aim. AC4: the Reticle accounts for Wind. AC5: unlimited Poop. AC6: visible Splat. AC12: Reticle precision.
- [ ] **Step 6: Commit**

```bash
git add my-game
git commit -m "feat(poop): aim with the Reticle and drop Poop"
```

### Task 11: Humans on sidewalks

**TDD: yes — follow the `tdd` skill at the headless Run smoke seam.**

**Files:**
- Create: `my-game/humans/human.gd`, `my-game/humans/human_spawner.gd`
- Modify: `my-game/run/run.gd`, `my-game/run/run.tscn`, `my-game/tests/fixtures.gd`
- Test: `my-game/tests/test_humans.gd`

**Interfaces — Produces:**
- `class_name Human extends Node3D`:
  - `enum Zone { HEAD, TORSO, LEGS }`; `enum Protection { NONE = 0, HAT = 1, COAT = 2 }` (flags)
  - `var protection: int`, `var speed := 1.4`, `var velocity: Vector3`
  - `func walk(path: PackedVector2Array, distance: float) -> void` (start that far along the path; turn back at each end)
  - `func dress(value: int) -> void` (sets Protection, look and zone sizes)
  - `static func from_hit(hit: Dictionary) -> Human` (null if not a Human); `static func zone_of(hit: Dictionary) -> int`
- `class_name HumanSpawner extends Node3D`: `var humans: Array[Human]`; `func begin(map: MapData, spawn_seed: int, gull: Gull, count := 60) -> void`; `func nearest(point: Vector3, max_distance: float) -> Human`; `signal relocated(human: Human)`.
- `Run`: `var humans: HumanSpawner`.
- `Fixtures.start_run(test, run_seed := 1, difficulty := Difficulty.easy(), map: MapData = null)`: null means `small_map()`.

Hit Zone shapes, in metres above the ground. Seen from above they form a bullseye:

| Zone | Shape | Centre y | Protected size |
|---|---|---|---|
| Head | sphere, radius 0.4 | 2.2 | hat: radius 0.28 |
| Torso | box 1.2 × 1.0 × 1.2 | 1.4 | coat: 0.9 × 1.0 × 0.9 |
| Legs | box 1.8 × 0.9 × 1.8 | 0.45 | none |

- [ ] **Step 1: Write failing tests.** For zone tests, take `run.humans.humans[0]`, set `speed = 0`, place it at (0, 0, 60), use no Wind, and drop with `run.spawn_poop(Vector3(dx, 10, 60), Vector3.ZERO)`. Move the other Humans away first.

| Test | Assertion |
|---|---|
| `test_zones_from_above` | dx 0 → HEAD, 0.5 → TORSO, 0.8 → LEGS, 1.2 → no Human |
| `test_hat_shrinks_head` | with HAT, dx 0 → HEAD and dx 0.33 → TORSO |
| `test_coat_shrinks_torso` | with COAT, dx 0.5 → LEGS |
| `test_humans_walk_the_sidewalk` | over 60 s on `small_map` every Human stays within 0.1 of z=0 and x -50..50, and each has moved |
| `test_some_humans_are_protected` | 60 Humans include some with HAT, some with COAT and some with NONE |
| `test_humans_stay_near_the_gull` | on the uptown Map, after moving the Gull to (-800, 30, 0) and 60 frames, at least 30 Humans are within 220 m of it |
| `test_no_sidewalk_in_reach` | with `sidewalks` empty the Run plays 60 frames with 0 Humans |

- [ ] **Step 2: Run and see them fail.** Run: `mise run test humans`. Expected: exit 1.
- [ ] **Step 3: Implement.**
  - Zones are `Area3D` on layer 3 with the zone in metadata. The look is primitives with random clothing colours, a wide-brim hat or a long coat.
  - The spawner lists points every 10 m along all sidewalks once. A Human over 220 m from the Gull moves to a random point 60–180 m away; if 20 tries find none, it stays where it is. Protection chance: hat 25%, coat 25%, independent. Use its own seeded generator.
- [ ] **Step 4: Run and see them pass.** Run: `mise run test`. Expected: exit 0.
- [ ] **AC Check:** AC13: the sidewalk test. AC14: Hit Zone tests. AC7: Protection makes zones smaller (points come in Task 13).
- [ ] **Step 5: Commit**

```bash
git add my-game
git commit -m "feat(humans): walk Humans along OSM sidewalks"
```

### Task 12: Lock-on

**TDD: yes — follow the `tdd` skill at the headless Run smoke seam.**

**Files:**
- Modify: `my-game/gull/aim.gd`, `my-game/run/run.gd`
- Test: `my-game/tests/test_humans.gd`

**Interfaces:**
- Consumes: `HumanSpawner.nearest`, `relocated`, `Human.velocity`.
- Produces: `Aim.humans: HumanSpawner`; `Aim.locked: Human` (null when free).

- [ ] **Step 1: Write failing tests**

| Test | Assertion |
|---|---|
| `test_lock_picks_nearest_human` | two Humans 3 m and 10 m from the Reticle: holding `lock_on` locks the 3 m one; releasing clears `locked` |
| `test_locked_poop_hits_a_walking_human` | no Wind, Easy, a Human walking at 1.4 m/s below the Gull's path: with Lock-on held, the dropped Poop hits that Human |
| `test_locked_human_can_be_hit_in_wind` | Gull at (0, 45, 0) facing -z, steady Wind (8, 0, 0), Easy, one Human standing at (0, 0, -20), `lock_on` held: after `aim.move(Vector2(-164, 0))` the dropped Poop hits that Human; without the move it does not |
| `test_wind_shifts_a_locked_reticle` | Wind (8, 0, 0) moves the locked `landing_point.x` by more than 1 m |
| `test_lock_with_nobody_near` | no Human within 25 m of the Reticle: `locked` stays null and the Reticle still follows the mouse |
| `test_lock_drops_when_target_leaves` | `locked` becomes null when the Human is moved 100 m away, and when `relocated` fires for it |

- [ ] **Step 2: Run and see them fail.** Run: `mise run test humans`. Expected: exit 1.
- [ ] **Step 3: Implement.** On press, lock `nearest(reticle_point, 25.0)`. While locked, the aim point is the Human's head plus its velocity × fall time, plus a mouse nudge of at most 20 m that starts at zero. Wind is still not corrected; the largest shift is 8.2 m (Wind 8, from the 45 m ceiling), so the player can always correct it. Drop the lock beyond 60 m horizontally. Turn the Reticle from white to red while locked. Restore the free-aim offset on release.
- [ ] **Step 4: Run and see them pass.** Run: `mise run test`. Expected: exit 0.
- [ ] **AC Check:** AC4: nearest Human, tracking, and Wind in the prediction.
- [ ] **Step 5: Commit**

```bash
git add my-game
git commit -m "feat(gull): add Lock-on"
```

### Task 13: Scoring and Combo

**TDD: yes — follow the `tdd` skill at the Scoring seam.**

**Files:**
- Create: `my-game/run/scoring.gd`, `my-game/run/scorekeeper.gd`
- Test: `my-game/tests/test_scoring.gd`

**Interfaces — Produces:**
- `class_name Scoring`: `static func multiplier(combo: int) -> int`; `static func points(zone: Human.Zone, protection: int, combo: int) -> int`, where `combo` counts this Hit.
- `class_name Scorekeeper extends RefCounted`: `var score: int`, `combo: int`, `best_combo: int`; `func hit(zone: Human.Zone, protection: int) -> int` (points earned); `func miss() -> void`.

- [ ] **Step 1: Write failing tests**

| Test | Assertion |
|---|---|
| `test_zone_points` | combo 1, no Protection: head 100, torso 50, legs 25 |
| `test_protection_points` | hat: head 20, torso 50; coat: torso 10, head 100, legs 25; both: head 20, torso 10 |
| `test_multiplier` | combo 1 and 3 → 1; 4 → 2; 7 → 3; 13 → 5; 100 → 5 |
| `test_combo_points` | head at combo 4 → 200 |
| `test_combo_builds` | four head Hits give score 500, combo 4, best_combo 4 |
| `test_one_miss_keeps_combo` | Hit, miss, Hit → combo 2 |
| `test_two_misses_reset_combo` | three Hits, two misses → combo 0, best_combo 3, score unchanged |
| `test_hit_ends_a_miss_streak` | Hit, miss, Hit, miss → combo 2 |

- [ ] **Step 2: Run and see them fail.** Run: `mise run test scoring`. Expected: exit 1.
- [ ] **Step 3: Implement.** The multiplier rises by 1 every 3 Hits, up to 5. Two misses in a row reset the Combo.
- [ ] **Step 4: Run and see them pass.** Run: `mise run test scoring`. Expected: exit 0.
- [ ] **AC Check:** AC6, AC7, AC8: zone, Protection and Combo tests. AC14: scoring tests.
- [ ] **Step 5: Commit**

```bash
git add my-game
git commit -m "feat(scoring): score Hit Zones, Protection and Combo"
```

### Task 14: Score on screen

**TDD: yes — follow the `tdd` skill at the headless Run smoke seam.**

**Files:**
- Create: `my-game/run/score_popup.gd`, `my-game/run/hud.gd`, `my-game/run/hud.tscn`
- Modify: `my-game/run/run.gd`, `my-game/run/run.tscn`, `my-game/poop/splat.gd`
- Test: `my-game/tests/test_humans.gd`

**Interfaces — Produces:** `Run.scorekeeper: Scorekeeper`; `class_name ScorePopup extends Label3D`: `static func show_points(parent: Node3D, point: Vector3, points: int, zone: Human.Zone) -> ScorePopup` (group `popups`; text `HEAD +100`, gold for the head; the plan first had no `zone` argument); `class_name Hud extends CanvasLayer`: `func refresh(run: Run) -> void`, with labels at the unique names `%Score` and `%Combo`.

- [ ] **Step 1: Write failing tests,** with the zone-test setup from Task 11
  - `test_hit_scores_on_screen`: a head Hit gives `scorekeeper.score` 100, one node in `popups` with text `+100`, `%Score` text `100`, and a Splat that is a descendant of the Human.
  - `test_ground_poop_is_a_miss`: a Hit then two ground Poops give combo 0.
- [ ] **Step 2: Run and see them fail.** Run: `mise run test humans`. Expected: exit 1.
- [ ] **Step 3: Implement.** The popup faces the camera, rises 2 m, fades over 1 s, then frees itself; gold for head, white otherwise. `%Combo` reads `Combo 4  x2` and is hidden at 0. Splats on a Human follow the Human and clear when it is relocated.
- [ ] **Step 4: Run and see them pass.** Run: `mise run test`. Expected: exit 0.
- [ ] **Step 5: Try it.** Run: `mise run play`. Expected: Hits show a Splat, a popup and a rising score.
- [ ] **AC Check:** AC6: Splat and popup. AC8: Combo shown and reset.
- [ ] **Step 6: Commit**

```bash
git add my-game
git commit -m "feat(scoring): show score, Combo and popups"
```

### Task 15: Water squirters and HP

**TDD: yes — follow the `tdd` skill at the headless Run smoke seam.**

**Files:**
- Create: `my-game/humans/squirter.gd`, `my-game/humans/water_shot.gd`
- Modify: `my-game/gull/gull.gd`, `my-game/humans/human_spawner.gd`, `my-game/run/difficulty.gd`, `my-game/run/run.gd`, `my-game/run/hud.gd`, `my-game/run/hud.tscn`
- Test: `my-game/tests/test_squirters.gd`

**Interfaces — Produces:**
- `Gull`: `@export var max_hp := 5`; `var hp: int`; `var wobble: float` (seconds left); `func soak() -> void`; `signal hp_changed(hp: int)`; `signal knocked_out` (once, at 0).
- `Difficulty.squirter_spread_deg: float`: Easy 8, Normal 4, Hard 1.
- `class_name Squirter extends Node3D`, a child of a Human: `var gull: Gull`, `var spread_deg: float`, `var rng: RandomNumberGenerator`; `const RANGE := 45.0`, `INTERVAL := 2.5`.
- `class_name WaterShot extends Node3D`: `func fire(start: Vector3, velocity: Vector3) -> void`.
- `HumanSpawner.begin(map, spawn_seed, gull, count := 60, spread_deg := 4.0)`; `HumanSpawner.arm(human: Human) -> Squirter`.

- [ ] **Step 1: Write failing tests.** Setup: steady zero Wind, `gull.forward_speed = 0`, every Squirter removed, then one armed Human standing at (0, 0, 10). Each test then moves the Gull to (0, 25, 0) unless its row says otherwise.

| Test | Assertion |
|---|---|
| `test_squirter_soaks_the_gull` | spread 0: within 300 frames `hp` drops below 5 and `wobble` was above 0 |
| `test_no_safe_height` | spread 0, two Runs. First: do not move the Gull; `eq(gull.position.y, 30.0, "start height")`, then it is soaked within 300 frames. Second: Gull at (0, 45, 0) is soaked within 300 frames |
| `test_squirter_out_of_range` | Gull at (60, 25, 10): after 600 frames `hp` is 5 |
| `test_building_blocks_water` | Human at (45, 0, 35), Gull at (20, 6, 35), with the building between: after 600 frames `hp` is 5 |
| `test_gull_is_knocked_out_once` | 7 calls to `soak()` leave `hp` 0 and emit `knocked_out` once |
| `test_hard_squirters_hit_more` | `hp` 1000, 60 simulated seconds, same seed: Hard hits more often than Easy |
| `test_some_humans_have_squirters` | a new Run with 60 Humans has between 5 and 30 Squirters |

- [ ] **Step 2: Run and see them fail.** Run: `mise run test squirters`. Expected: exit 1.
- [ ] **Step 3: Implement.**
  - 25% of Humans get a Squirter: a bright toy blaster made of boxes. First shot after a random 0.5–2.5 s, then one per `INTERVAL` while the Gull is within `RANGE` with a clear line on mask 1. Measure both from the shot start at y 1.8, not from the Human's feet.
  - Shots start at y 1.8, go 40 m/s straight at the Gull's predicted position (`position + velocity × distance / 40`), turned by a random angle up to `spread_deg`.
  - A shot is a blue stretched sphere. It ray-checks each frame on mask 1 | 2 and expires after 2 s. Give the Gull a sphere shape of radius 0.8 so hits feel fair.
  - `soak()`: lose 1 HP, set `wobble` to 1.0 s. While wobbling, add a visible roll shake and ±3 m/s sideways sway. No damage during a wobble, so a crowd cannot empty HP at once; in `test_gull_is_knocked_out_once`, set `wobble = 0` before each call.
  - HUD: `%Hp` shows five hearts, for example `♥♥♥♡♡`.
- [ ] **Step 4: Run and see them pass.** Run: `mise run test`. Expected: exit 0.
- [ ] **AC Check:** AC9: hit, wobble and HP (the Run ends in Task 16). AC12: Hard is more accurate.
- [ ] **Step 5: Commit**

```bash
git add my-game
git commit -m "feat(humans): fire water squirters at the Gull"
```

### Task 16: Run timer, ending and results

**TDD: yes — follow the `tdd` skill at the headless Run smoke seam.**

**Files:**
- Create: `my-game/main/results.gd`, `my-game/main/results.tscn`
- Modify: `my-game/run/run.gd`, `my-game/run/hud.gd`, `my-game/run/hud.tscn`
- Test: `my-game/tests/test_run.gd`

**Interfaces — Produces:** `Run`: `var duration := 120.0`, `var time_left: float`, `signal finished(result: Dictionary)` with `{score: int, best_combo: int, knocked_out: bool}`. `class_name Results extends Control`: `signal restart`, `signal menu`, `func show_result(result: Dictionary) -> void`; labels `%Title`, `%Score`, `%BestCombo`; buttons `%Restart`, `%Menu`.

- [ ] **Step 1: Write failing tests**

| Test | Assertion |
|---|---|
| `test_run_lasts_two_minutes` | Squirters removed: `finished` has not fired after 7100 frames and has after 7300, with `knocked_out` false |
| `test_knock_out_ends_run` | `gull.hp = 1`, `gull.soak()`: `finished` fires once with `knocked_out` true, and `playing` is false |
| `test_no_scoring_after_the_end` | a Poop in the air when the Run ends does not change the score |
| `test_results_show_score` | `show_result({score = 1250, best_combo = 7, knocked_out = false})` puts `1250` in `%Score` and `7` in `%BestCombo` |

- [ ] **Step 2: Run and see them fail.** Run: `mise run test run`. Expected: exit 1.
- [ ] **Step 3: Implement.** The Run stops the Gull, Humans and input when it ends. HUD: `%Time` as `1:59`, red under 10 s; `%Wind` as an arrow turned relative to the Gull's heading, with the strength in m/s. Titles: `Time's up!` and `Too soggy to fly!` (the Gull is never killed).
- [ ] **Step 4: Run and see them pass.** Run: `mise run test`. Expected: exit 0.
- [ ] **AC Check:** AC11: time limit, HP ending and results content. AC9: zero HP ends the Run. AC10: Wind is visible in the HUD.
- [ ] **Step 5: Commit**

```bash
git add my-game
git commit -m "feat(run): end the Run on time or zero HP"
```

### Task 17: Menu, difficulty, credits and restart

**TDD: yes — follow the `tdd` skill at the headless Run smoke seam.**

**Files:**
- Create: `my-game/main/menu.gd`, `my-game/main/menu.tscn`
- Modify: `my-game/main/main.gd`, `README.md`
- Test: `my-game/tests/test_main.gd`

**Interfaces:**
- Consumes: `Results`, `Run.finished`, `Difficulty`.
- Produces: `class_name Menu extends Control`: `signal start(difficulty: Difficulty)`; buttons `%Easy`, `%Normal`, `%Hard`, `%Quit`; label `%Credit`. `Main`: `var menu: Menu`, `var results: Results`, `func start_run(difficulty: Difficulty) -> void`, `func show_menu() -> void`.

- [ ] **Step 1: Write failing tests.** Change `test_main_starts_uptown` and the two pause tests to press `%Normal` first (`button.pressed.emit()`).

| Test | Assertion |
|---|---|
| `test_opens_on_menu` | on boot the menu is visible, `run` is null, and `%Credit` contains the exact credit text |
| `test_difficulty_buttons` | `%Hard` starts a Run whose `aim.difficulty.label` is `Hard` |
| `test_results_and_restart` | knock the Gull out: results are visible. Press `%Restart`: a new Run plays with score 0, combo 0, `hp` 5, `time_left` above 119 and the same difficulty |
| `test_back_to_menu` | `%Menu` on the results shows the menu, and the old Run is freed |
| `test_no_pause_on_menu` | losing focus on the menu does not pause the tree |

- [ ] **Step 2: Run and see them fail.** Run: `mise run test main`. Expected: exit 1.
- [ ] **Step 3: Implement.** Load MapData once and reuse it across Runs. Seed each Run with `randi()`. The menu shows the title, the three difficulty buttons, a one-line controls hint (`WASD fly · mouse aim · left-click poop · hold right-click lock on · Esc pause`) and the credit. `%Quit` calls `get_tree().quit()`. The mouse is captured only while a Run is playing.
- [ ] **Step 4: Update `README.md`** with the controls, and a credits section with the exact credit text and a link to `my-game/maps/LICENSE-ODbL.md`.
- [ ] **Step 5: Run and see them pass.** Run: `mise run test`. Expected: exit 0.
- [ ] **Step 6: Play a whole Run.** Run: `mise run play`. Work through the manual checks below.
- [ ] **AC Check:** AC1: menu to Run. AC2: credit on the menu. AC11: restart. AC12: difficulty choice reaches the Run.
- [ ] **Step 7: Commit**

```bash
git add README.md my-game
git commit -m "feat(main): add menu, difficulty, credits and restart"
```

## Manual Checks
The headless tests cannot judge these. A person runs `mise run play` and confirms:
- The city reads as Saint John, with no flickering between roads, water and ground (AC2).
- Esc and alt-tab free the mouse, and resuming captures it again (Review Focus 1).
- Flying, aiming and Lock-on feel good; if not, tune the exported values and constants (AC3, AC4).
- Splats, popups, wobble and the Wind arrow are easy to see (AC6, AC9, AC10).
- The game holds a steady 60 FPS over uptown (spec Testing Decisions).

## Rulings
- Ruling: do not commit `pyproject.toml`, `.python-version` or `src/`, and drop `node` and `uv` from `mise.toml` — the Bake is GDScript, so nothing uses Python or Node — evidence: ADR-0002; `src/` holds only `src/game/__init__.py` — cost if wrong: add three small files back.
- Ruling: keep the folder name `my-game/`, and set only the display name to Gulls of Vengeance — ADR-0001 cites that path — evidence: `docs/brain/adr/0001-godot-compatibility-gdscript.md` — cost if wrong: one `git mv`.
- Ruling: leave `.agents/`, `.claude/` and `skills-lock.json` uncommitted — they are tooling, not part of this feature — evidence: assumption — cost if wrong: unattended child sessions in the worktree may not find the skills, which the driver checks first.
- Ruling: use a new Overpass response for the widened area — the saved one covers only 45.26–45.28 and has no relation members — evidence: `.superpowers/brain/seagull-godot/data/overpass_uptown_wide.json.gz`, fetched 2026-12-29 with `q_wide.overpassql` — cost if wrong: re-fetch, re-bake and update the building count.
- Ruling: commit the raw response gzipped (957 KB) — AC14 needs a saved response, and a test re-bakes from it — evidence: file size above — cost if wrong: repo size.
- Ruling: ignore inner rings (courtyards and islands) — the widened area has 4 building relations and one small stream island inside it — evidence: `bake_proto.gd.txt` output — cost if wrong: filled courtyards.
- Ruling: the test runner fails on any logged script error — GDScript runtime errors do not stop the process, so tests would pass silently — evidence: checked on 4.8-stable with a `Logger` in a scratch project — cost if wrong: tests that expect errors need an opt-out.
- Ruling: register input actions in code — hand-written input events in `project.godot` are easy to get wrong, and tests need the same actions — evidence: assumption — cost if wrong: actions do not appear in the editor's Input Map.
- Ruling: aiming does not correct for Wind, and the Reticle shows the bent landing point — otherwise Wind would not matter to the player — evidence: spec Solution; assumption on feel — cost if wrong: one added term in `Aim`.
- Ruling: Poop keeps the Wind from the moment it is dropped — Poop and Reticle then agree exactly — evidence: spec Blueprint, Ballistics "shared by Poop and Reticle" — cost if wrong: step the trajectory instead.
- Ruling: Splats are flat meshes, not decals — Compatibility limits decals to 8 per surface and 64 per view — evidence: research doc, Engine and renderer — cost if wrong: Splats do not wrap around edges.
- Ruling: primitives only, with no Kenney packs or audio — no acceptance criterion needs them, though the spec's Blueprint lists Kenney for props, people and audio — evidence: spec Acceptance Criteria — cost if wrong: a later art slice.
- Ruling: the Gull keeps its numbers as exported fields, with no Gull Type class — there is only one type in this spec — evidence: spec Out of Scope — cost if wrong: extract a resource when the second type arrives.
- Ruling: score, HP, speed, range and difficulty numbers are starting values — the spec gives only their order — evidence: assumption — cost if wrong: change constants and their literal tests.
- Ruling: before merging to `main`, move the untracked `my-game/`, `mise.toml` and `README.md` out of the main checkout — git refuses to overwrite untracked files — evidence: `git status` in the main checkout, 2026-12-29 — cost if wrong: the merge stops with no data lost.
- Ruling: the Gull starts at 30 m with a 45 m ceiling — from a ceiling equal to the squirter range there is no height where the Gull is always safe — evidence: plan review 1; a Gull at y 45 is 44.3 m from a squirter 10 m away on the ground — cost if wrong: change two constants. The Gull must fly around the tallest buildings: only 5 tagged ones top 41 m (`overpass_uptown_wide.json.gz`).
- Ruling: the Lock-on nudge limit is 20 m — it exceeds the worst Wind shift of ½ × 0.6 × 8 × 3.42 s² = 8.2 m, so a locked Human can always be corrected onto — evidence: plan review 1, Task 9 formula — cost if wrong: change one constant.
- Ruling: `indoor=yes` ways are not sidewalks — Humans on them would walk unseen inside solid buildings — evidence: 6 of 1,054 qualifying ways carry the tag in `overpass_uptown_wide.json.gz` — cost if wrong: 6 fewer sidewalks. Untagged ways that cross a footprint stay, so a few Humans may still pass through buildings.
- Ruling: pause tests send events through `Input.parse_input_event`, and mouse capture is checked by hand — the event path works headless but captured mode reads back as visible — evidence: scratch run on 4.8-stable (pause toggled twice); plan review 1 — cost if wrong: a capture bug shows only by hand.
