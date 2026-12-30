---
status: accepted
date: 2026-12-29
---
# ADR-0001: Godot 4.8, Compatibility renderer, GDScript only

**Decision.** Build on Godot 4.8-stable using the `gl_compatibility` renderer and GDScript for all game code. Desktop first; web and mobile follow on the same project.

**Why.** Compatibility is the only renderer that exports to web and the project already uses it (`my-game/project.godot:37-38`). C# cannot export to web in Godot 4. Evidence: research doc `research/03-completed/2026-12-29-seagull-godot-stack.md` (q1: docs.godotengine.org/en/stable/tutorials/rendering/renderers.html).

**Trade-off.** No volumetric fog, SSR, SSIL or SDFGI, simplified SSAO, multi-pass shadows. Stylized flat shading avoids all of these. No GDExtension addons, since web support for them is conditional.
