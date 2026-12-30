---
title: Gulls of Vengeance — core loop on Saint John uptown
status: approved
date: 2026-12-29
research: research/03-completed/2026-12-29-seagull-godot-stack.md
decisions: [ADR-0001, ADR-0002, ADR-0003]
tiers: none
pr:
---

# Gulls of Vengeance — core loop on Saint John uptown

## Problem
A silly, non-violent arcade game where the player is a seagull getting revenge on teasing humans by pooping on them. The player has never used Godot, so the first playable must prove the fun loop on a real city, not a tech demo.

## Solution
A timed **Run** on a **Map** of Saint John uptown. The **Gull** flies in third person, locks onto **Humans**, and drops **Poop** that scores by **Hit Zone** (head > torso > legs). **Protection** (hats, coats) lowers scores and makes zones harder to hit. **Humans** with water squirters fire back, which wobbles the gull and costs HP; they never kill it. **Wind** pushes the gull and bends Poop; the **Reticle** shows the predicted landing point and gets less precise on harder difficulty. Poop falls faster than real gravity, everything else is semi-realistic.

Chosen shape: core loop first, one **Gull Type** (Infantry), one **Counter-measure** (water), simple Wind. Later slices add Special Forces and a third type, the four **Power-ups**, **Weather**, air cannon and drones, touch controls, web export, and curated extra city packs. Rejected: full feature list in one slice (too large for a first Godot project), tech-demo-only (does not prove the fun).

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

## Implementation Blueprint
- **System boundaries:**
  - *MapData v1*: versioned JSON in local metres (origin King Square, x east, z south) with buildings (footprint, height or rule inputs), roads, water polygons, parks, sidewalks, crossings.
  - *Bake*: OSM Overpass JSON → MapData; includes synthesising the harbour polygon from open coastline ways.
  - *Map builder*: MapData → meshes at load, sliced across frames, no thread assumption.
  - *Scoring*: pure function from hit data (zone, protection, combo) to points.
  - *Ballistics*: pure function from Gull state and Wind to Poop trajectory and landing point, shared by Poop and Reticle.
  - *Wind/Weather*: a source of a Wind vector over time.
  - *Human*: walking along paths, Hit Zones as `Area3D`, Protection data, counter-measure behaviour.
- **Pinned dependencies:** Godot 4.8-stable via `mise.toml` (currently `latest`; pin to 4.8-stable in the plan). No addons. Kenney packs (CC0) for props, people and audio, each version recorded in a credits file.
- **Core seams:** (1) Scoring function: catches wrong zone/protection/combo maths, misses real hit detection. (2) Ballistics function: catches trajectory and Reticle disagreement, misses visuals. (3) Bake from a saved Overpass file to MapData: catches parse and schema regressions, misses mesh look. (4) Map builder from a fixture MapData: catches triangulation failures and counts, misses frame rate. (5) A headless scene smoke test that boots a Run for N frames: catches wiring errors.

## Testing Decisions
Plain headless Godot scripts run with `godot --headless`, one `mise` task for the whole suite; the build benchmark in `.superpowers/brain/seagull-godot/data/gdscript_extrude_bench.txt` is prior art. gdUnit4 or GUT may be adopted later once checked on 4.8. Visuals, feel and frame rate are checked by hand.

## Out of Scope
- Special Forces and a third Gull Type, the four Power-ups and food pickups, rain and other Weather (all later slices)
- Air cannon and seagull drones
- Touch/mobile controls and web export (later, single-threaded web, no GDExtensions)
- Runtime generation of any location, any Overpass calls from the shipped game
- Terrain relief (height field reserved in MapData)
- Commercial release, multiplayer, save/progression
