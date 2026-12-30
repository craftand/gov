# Technical Spike: Godot 4 stack, assets and OSM city pipeline for a seagull flight arcade game

## Metadata
- **Date:** 2026-12-29
- **Status:** Completed
- **Verdict:** Adopt
- **Spec:** [[specs/2026-12-29-gulls-of-vengeance-core-loop]]
- **Decisions:** ADR-0001, ADR-0002, ADR-0003
- **Tiers:** none

---

## Abstract
Adopt Godot 4.8 with the Compatibility renderer and GDScript, Kenney CC0 assets, no gameplay addons, and an offline OpenStreetMap bake of uptown Saint John written in GDScript behind a versioned `MapData` format. Generating any location at runtime is on Hold as a post-MVP stretch: mesh building is fast on desktop, but the feature needs a service policy, a web performance test and a density cap first.

## Evaluation Criteria & Requirements
1. Godot 4 Compatibility renderer must run on desktop, mobile and web (desktop first).
2. Assets and addons must be free with licences that allow commercial-or-hobby redistribution, with attribution tracked.
3. Saint John NB uptown map built from OpenStreetMap data (ODbL attribution compliance); a stretch goal is generating a map for any location at runtime.
4. Fun, vibrant low-poly look that stays cheap enough for the Compatibility renderer and web.
5. Beginner-friendly: the user has never used Godot.

## Findings
Paths are relative to the repo root. `data/` means `.superpowers/brain/seagull-godot/data/`. That directory is untracked, so commit or copy the evidence files if this doc needs to stand alone. Researcher notes are `q1.md` to `q4.md` one level up.

### Engine and renderer
- Godot 4.8-stable (2026-12-10) is current — [GitHub releases](https://api.github.com/repos/godotengine/godot/releases?per_page=8). The installed build is `4.8.stable.official.6b1d9928d` (`godot --version`, header of `data/gdscript_extrude_bench.txt`), from `godot = "latest"` in `mise.toml`.
- The project already uses `gl_compatibility` for desktop and mobile, plus Jolt physics — `my-game/project.godot`, `[rendering]` and `[physics]`.
- Compatibility is the only renderer that exports to web (WebGL 2) — [web export](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_web.html).
- Not available in Compatibility: particle trails, volumetric fog, SSR, SSIL, SDFGI, depth of field, TAA/FXAA. Available: standard fog, glow, simplified SSAO, MSAA 3D, and decals (8 per surface, 64 per view, adjustable) — [renderers](https://docs.godotengine.org/en/stable/tutorials/rendering/renderers.html).
- Decals also render on web as of 4.8, so they are a candidate for splats — [4.8 release](https://godotengine.org/releases/4.8/).
- Omni/spot lights are limited to 8 per mesh by default, and shadowed lights cost extra passes — [renderers](https://docs.godotengine.org/en/stable/tutorials/rendering/renderers.html). Large merged city chunks therefore suit one sun rather than many street lamps (`assumption`).
- C# projects cannot be exported to web in Godot 4 — [web export](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_web.html).
- Web is single-threaded by default. Both thread support and GDExtension need COOP/COEP cross-origin isolation headers, and GDExtensions must also be compiled for web — [web export](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_web.html).
- Default web audio ("Sample" playback) has no AudioEffects, reverb, doppler or procedural audio, and positional audio may misbehave. "Stream" playback restores these with more latency — [web export](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_web.html).
- Touch can be tested on desktop with "Emulate Touch From Mouse" — [input examples](https://docs.godotengine.org/en/stable/tutorials/inputs/input_examples.html).

### Assets
- Kenney kits are CC0, low-poly and include glTF: [City Kit Suburban](https://kenney-assets.itch.io/city-kit-suburban), [Car Kit](https://kenney-assets.itch.io/car-kit), [Food Kit](https://kenney-assets.itch.io/food-kit). [City Kit Commercial](https://opengameart.org/content/city-kit-commercial) and [City Kit Roads](https://www.kenney.nl/assets/city-kit-roads) are also reported CC0, from search snippets only.
- Pedestrians: [Animated Characters 3](https://kenney-assets.itch.io/animated-characters-3) is CC0 with one rigged model, 4 skins and 3 animations. File formats are unconfirmed.
- The Food Kit page mentions burgers and pizza but not milkshakes or ice cream. Check the zip before designing around them — [Food Kit](https://kenney-assets.itch.io/food-kit).
- **No animated CC0 seagull was confirmed.** Candidates:
  - Poly by Google gulls, CC BY 3.0, animation unknown — [Seagull](https://poly.pizza/m/0WRzrtCIIRp), [Flying seagull](https://poly.pizza/m/6Tpj_vcWP3f)
  - Quaternius pigeon, animated and marked CC0 on its page — [Pigeon](https://poly.pizza/m/9NGlBTpDEr)
  - BlendSwap gull from 2012, reported CC0 and rigged, search snippet only — [BlendSwap](https://blendswap.com/blend/7419)
- **Quaternius licensing conflicts.** The [animal pack page](https://quaternius.com/packs/ultimateanimatedanimals.html) says CC0. The [site licence](https://quaternius.com/license.html) is QAL v1.0 (updated 2026-08-28), which allows use in commercial games but bans redistributing the assets themselves, does not mention CC0, and says the version in force when you obtained the asset governs. Whether raw files in a public repo count as redistribution is not stated.
- Audio: [Interface Sounds](https://kenney.nl/assets/interface-sounds), [Music Jingles](https://kenney.nl/assets/music-jingles) and [Solo Seagull Sound Effects](https://opengameart.org/content/solo-seagull-sound-effects) are reported CC0, from search snippets only. Other OpenGameArt gull sounds are CC-BY-SA 3.0 — [node 132766](https://opengameart.org/node/132766).

### Addons
- Built-in nodes cover the first playable: `CharacterBody3D` (gull), `RigidBody3D` (droppings), `Area3D` (hit zones), `CPUParticles3D` or decals (splats), `Path3D` (walkers), `ProceduralSkyMaterial` (sky). "Add nothing" is viable for gameplay (`assumption` until prototyped).
- [gdUnit4](https://github.com/godot-gdunit-labs/gdUnit4) is MIT, v6.2.3. Its README badges stop at Godot 4.5.2. [GUT](https://github.com/bitwes/Gut) v9.7.1 lists Godot 4.7.x; its licence was not confirmed. Neither is confirmed on 4.8.
- Optional later: [Virtual-Joystick-Godot](https://github.com/MarcoFazioRandom/Virtual-Joystick-Godot) (MIT, pure GDScript) and [Sky3D](https://github.com/TokisanGames/Sky3D) (MIT, documents Compatibility support, web cost untested).
- [Terrain3D](https://github.com/TokisanGames/Terrain3D) and [godot_debug_draw_3d](https://github.com/DmitriySalnikov/godot_debug_draw_3d) are GDExtensions, so web builds would need the headers above.
- No maintained Godot 4 OSM importer was found. [godot-openstreetmap](https://github.com/RodZill4/godot-openstreetmap) targets 4.2 and was last pushed in June 2024.

### Saint John map data
- The saved query (45.26 to 45.28, −66.07 to −66.04) holds 1,686 buildings, 1,545 highway ways (about 100 km), 148 crossings, 145 sidewalk ways and 230 green areas — `data/stats_output.txt`.
- **Height tags are sparse and uneven.** Across the bbox 83 of 1,686 buildings (4.9%) have `height` or `building:levels` — `data/stats_output.txt`. In the core box 45.2725–45.2760, −66.0650 – −66.0600 it is 45 of 96, all from `building:levels` (recount of `data/overpass_uptown.json`). This reconciles q3 (4.9%) with q4 (45 of 97): the core has real level data and the outskirts need generated heights.
- **The harbour is not a polygon.** It exists only as open `natural=coastline` ways, so the bake must build the sea area — `data/stats_output.txt`.
- The bbox clips Fort Howe (−66.0718) and part of Harbour Passage (−66.0708) — `data/stats_output.txt`.
- Relief in the bbox is 0 to 45 m, land median 16 m — `data/elevation_stats.txt`, from [AWS Terrain Tiles](https://registry.opendata.aws/terrain-tiles/). [NRCan HRDEM](https://registry.opendata.aws/canelevation-dem/) offers 1 m data, but coverage of uptown was not verified.

### Bake language: Python or GDScript
Q3 recommended a Python bake and Q4 a GDScript one, so the synthesizer tested it. A throwaway GDScript, run headless on the installed 4.8 build, read the saved response and extruded every building way with flat roofs — `data/gdscript_extrude_bench.txt` (output and script):

| Buildings | Triangulation failures | Vertices | Triangles | JSON parse | Mesh build |
|---|---|---|---|---|---|
| 1,683 | 0 | 58,925 | 31,989 | 66–103 ms | 29–41 ms |

- `Geometry2D.triangulate_polygon` is built in and returns an empty array on failure — [Geometry2D](https://docs.godotengine.org/en/stable/classes/class_geometry2d.html). No triangulation dependency is needed for this data.
- Not covered by the test: the 3 building relations, roads, water, terrain, collision shapes, rendering, or web and mobile speed.

### Runtime generation (stretch)
- The main Overpass server strongly discourages use by apps that only consume OSM data and says commercial use is against policy in nearly all cases — [OSM wiki](https://wiki.openstreetmap.org/wiki/Overpass_API). Suggested limits are about 10,000 requests/day and 1 GB/day — [Overpass commons](https://dev.overpass-api.de/overpass-doc/en/preface/commons.html).
- Nominatim place search allows 1 request/s, forbids client-side autocomplete, and requires caching and attribution — [policy](https://operations.osmfoundation.org/policies/nominatim/).
- Both services returned `access-control-allow-origin: *` in one test each, so browser calls are technically possible (`q4.md`, headers not saved).
- With no worker threads, `WorkerThreadPool` runs tasks on the calling thread — [4.4 source](https://raw.githubusercontent.com/godotengine/godot/4.4/core/object/worker_thread_pool.cpp). A single-threaded web build would stall on a large build unless the work is spread over frames; same behaviour in 4.8 is an `assumption`.

### OSM licence duties
- Attribution can sit on a splash screen, in the menu, on the credits page or in the game view, with full details available somewhere suitable — [OSMF guidelines](https://osmfoundation.org/wiki/Licence/Attribution_Guidelines).
- A publicly used Produced Work needs a notice. A publicly used Derivative Database must be offered under ODbL — [ODbL 1.0 §4.2–4.5](https://opendatacommons.org/licenses/odbl/1-0/).
- A shipped `MapData` file of footprints, roads and POIs is probably a Derivative Database, while game code and art stay separate (`assumption`, not legal advice).

## Options Compared
| Option | Fit | Cost / footprint | Risk | Source |
|---|---|---|---|---|
| **Compatibility + GDScript** | Desktop, mobile and web | Already configured | Fewer effects | [renderers](https://docs.godotengine.org/en/stable/tutorials/rendering/renderers.html) |
| Forward+ or Mobile renderer | No web | Higher GPU cost | Fails criterion 1 | [web export](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_web.html) |
| **Kenney CC0 packs** | Free to ship and commit | A few MB | Milkshake and formats unchecked | [Food Kit](https://kenney-assets.itch.io/food-kit) |
| Quaternius packs | Good animated models | Free | Unclear in a public repo | [licence](https://quaternius.com/license.html) |
| **GDScript offline bake** | One language; reusable at runtime | No new dependency | Sea, roads and terrain are custom work | `data/gdscript_extrude_bench.txt` |
| Python offline bake | Strong GIS libraries | Second language, optional shapely/rasterio | Runtime stretch needs a port | `q3.md` |
| OSM2World | Quick GLB export | Java 17+ | Hard to restyle; elevation fragile | [OSM wiki](https://wiki.openstreetmap.org/wiki/OSM2World) |
| Blender-OSM | Good buildings | Blender and manual steps | Not scripted per city | [blosm](https://github.com/vvoovv/blosm) |
| Curated city packs (later) | Several cities, no live service | Static files | Not "any location" | `q4.md` |
| Runtime through a caching proxy (later) | Any location | A service to run | Upkeep, policy, web stalls | `q4.md` |

## Operational Trade-offs
- **Setup & runtime complexity:** The engine is installed and the renderer is set. The bake is a developer command; players need no network. The hardest custom parts are the sea polygon, road ribbons and terrain (`assumption`).
- **Resource footprint:** Buildings total about 59k vertices and 32k triangles. A compact buildings-and-roads JSON is 300 KB, or 85 KB gzipped — `data/stats_output.txt`. Frame rate, download size and web memory are unmeasured.
- **License & maintenance:** Kenney needs no credit. CC BY models, OSM and elevation data do, so keep one attribution file from the first asset. Canadian elevation data needs the Open Government Licence – Canada line — [joerd attribution](https://github.com/tilezen/joerd/blob/master/docs/attribution.md).

### Rulings
- Ruling: keep Godot 4.8, Compatibility and GDScript — the only combination here that reaches web, and already configured — evidence: [web export](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_web.html), `my-game/project.godot` — cost if wrong: weaker visuals, or a later renderer change with material rework.
- Ruling: Kenney CC0 first, Quaternius on hold — safe to commit and ship — evidence: [City Kit](https://kenney-assets.itch.io/city-kit-suburban), [QAL](https://quaternius.com/license.html) — cost if wrong: less character variety.
- Ruling: no gameplay addons for the first playable — built-in nodes cover the listed mechanics — evidence: `assumption` — cost if wrong: add one addon later.
- Ruling: bake offline in GDScript, not Python — no new dependency, all 1,683 building ways triangulated, and the code can be reused at runtime — evidence: `data/gdscript_extrude_bench.txt` — cost if wrong: port the normalizer to Python; `MapData` and the builder stay.
- Ruling: split the pipeline into OSM → `MapData` → 3D builder, with tag logic only in the first step — keeps the stretch open without building it now — evidence: `assumption` — cost if wrong: one unneeded file format.
- Ruling: build the MVP bake without frame slicing, proxy or live fetch — an offline bake does not need them — evidence: `assumption` — cost if wrong: rework the builder loop when the stretch starts.
- Ruling: hold runtime generation — public server policy and web performance are unresolved — evidence: [OSM wiki](https://wiki.openstreetmap.org/wiki/Overpass_API) — cost if wrong: the feature arrives later.

## Verdict
**Adopt** — the stack meets criterion 1 on documented platform support, criterion 2 through CC0 assets, criterion 3 for Saint John through the offline bake, and criterion 5 with one language and no gameplay addons. Criterion 4 is plausible from the mesh size but unproven until a real scene runs in a web build.

**Hold** on runtime generation. To unblock it: choose curated packs or a hosted proxy, benchmark generation in a web export, and set an area and density cap.

## Open Questions
Decisions for the spec phase, with a suggested default where the evidence supports one:

1. **Distribution intent:** hobby, free public release or commercial? And will the repo be public? This affects Quaternius, the ODbL data offer and legal review. If commercial, take OSM data from [Geofabrik](https://download.geofabrik.de/north-america/canada/new-brunswick-latest.osm.pbf) rather than public Overpass.
2. **Seagull model:** build one from simple shapes, credit a CC BY 3.0 gull, or recolour the pigeon? Default: simple shapes, with no licence risk and wings animated in code.
3. **Quaternius:** avoid, use only outside a public repo, or ask the author? Default: avoid.
4. **Web timing and threading:** is web in the MVP or later? Default: desktop first, single-threaded web later, no GDExtensions.
5. **Playable area:** keep the saved bbox or widen to about 45.255–45.285, −66.085 – −66.035 to take in Fort Howe and more harbour? Widening needs a new query.
6. **Terrain:** flat, gentle or full 45 m relief? Default: flat for the first playable, with a height field reserved in `MapData`.
7. **Building heights:** what rule fills the roughly 95% without tags, how exaggerated is the skyline, and which landmarks get manual overrides?
8. **`MapData` v1:** which fields are required, and which axis convention? Default: metres from King Square, x east, z south, so north is Godot's −Z (`assumption`).
9. **Bake output:** ship `MapData` and build meshes at load, or also bake mesh files? The desktop benchmark favours building at load; web is untested.
10. **ODbL compliance:** where does the credit appear, and will the `MapData` file be published under ODbL? Default: splash or menu credit plus a credits page, and publish the file.
11. **Runtime scope:** drop it, offer curated city packs, or run a proxy for any location? Default: out of the MVP, packs first.
12. **Pedestrians:** fixed sidewalk paths or full navigation? Default: paths from OSM sidewalks and footways.
13. **Test tool:** gdUnit4, GUT or plain headless scripts? Try the choice on 4.8 before committing to it.
14. **Performance targets:** which desktop, phone and browser, at what frame rate and pedestrian count?
