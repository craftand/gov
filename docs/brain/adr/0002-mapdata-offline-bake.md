---
status: accepted
date: 2026-12-29
---
# ADR-0002: One versioned MapData format; maps are baked from OSM offline

**Decision.** Every Map is described by a versioned **MapData** JSON file in local metres (origin King Square, x east, z south). A GDScript **Bake** converts OSM Overpass JSON into MapData; a separate GDScript builder turns MapData into meshes at load, sliced across frames. The game never calls Overpass at runtime in the MVP.

**Why.** Runtime generation for any location is feasible but needs a caching proxy, a web benchmark and ODbL work (research q4). A shared schema means the later runtime feature reuses the normalizer and builder. A headless test on Godot 4.8 built 1,683 buildings in 29-41 ms with zero triangulation failures, so building meshes at load is affordable (`.superpowers/brain/seagull-godot/data/gdscript_extrude_bench.txt`). Bake language is GDScript, not Python, so one codebase serves both the bake and a later runtime generator.

**Trade-off.** Building heights are mostly invented (only about 5% tagged). The harbour polygon, roads and terrain are custom work. If the schema is wrong, importer and builder are both rewritten (about 1-2 weeks, assumption).
