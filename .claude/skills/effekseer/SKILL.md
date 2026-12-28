---
name: effekseer
description: Use when playing, spawning or debugging Effekseer particle effects (.efkefc) in Godot 4 — EffekseerEmitter3D/2D, EffekseerSystem, dynamic inputs, triggers, import scale, project settings
---

# Effekseer for Godot 4

Written from the docs and C++ bindings of EffekseerForGodot4 `1.80.7` (MIT). The examples were not run in Godot.
Source: https://github.com/effekseer/EffekseerForGodot4 — get a local copy with the **godot-sources** skill.

Effects are authored in the separate Effekseer editor (https://effekseer.github.io). For effects made inside Godot, use
**particles-vfx** instead.

## Install

1. Use the **release zip**, not the repo: the repo holds no compiled libraries. Copy its `addons/effekseer` into the project.
2. Enable "Effekseer for Godot" in Project Settings → Plugins.
3. Needs **Godot 4.6+** since 1.80.2 (release notes), although the `.gdextension` file says 4.2.
   Use 1.70e.10 for Godot 4.4 and 4.5.

## Import

- Copy the `.efkefc` file with its textures, models, materials and sounds, keeping their relative paths.
- Subresources not linked in the inspector: reimport the `.efkefc`.
- Effect too small or large: change `scale` in the Import tab and reimport. Scaling the emitter node does not work for
  every effect.

## API

`EffekseerEmitter3D` and `EffekseerEmitter2D` share:

| Member | Notes |
|---|---|
| `effect: EffekseerEffect` | Imported resource |
| `autoplay`, `autofree`, `paused: bool` | `autofree` frees the node when playback finishes |
| `speed: float` | 0.0–10.0 |
| `color: Color` | Multiplied with the effect's colour |
| `target_position` | `Vector3` in 3D, `Vector2` in 2D; for effects that use a target |
| `play()`, `stop()`, `stop_root()`, `is_playing()` | `stop_root()` stops the root node only |
| `set_dynamic_input(index, value)` | index 0–3, float |
| `send_trigger(index)` | index 0–3 |
| signal `finished` | Playback ended |

2D only: `orientation: Vector3`. 2D units are pixels, so raise the node's `scale`.

Singleton `EffekseerSystem`:

- `spawn_effect_3d(effect, parent, xform: Transform3D)` / `spawn_effect_2d(effect, parent, xform: Transform2D)`:
  plays once, returns the emitter, frees it at the end.
- `stop_all_effects()`, `set_paused_to_all_effects(paused)`
- `get_total_instance_count()`, `get_total_draw_call_count()`, `get_total_draw_vertex_count()`

The official docs write `func ready()` and `global_transform()` in their spawn sample. In Godot 4 these are `_ready()` and
the `global_transform` property.

```gdscript
extends Node3D

@export var hit_effect: EffekseerEffect
@onready var _aura: EffekseerEmitter3D = $Aura


func spawn_hit(at: Vector3) -> void:
	EffekseerSystem.spawn_effect_3d(
		hit_effect, get_tree().current_scene, Transform3D(Basis.IDENTITY, at))


func set_charge(amount: float) -> void:
	_aura.set_dynamic_input(0, amount)  # the effect must read dynamic input 0
```

C# has no generated bindings for GDExtension classes: use `Call`, `Get`, `Set` and `ClassDB.Instantiate`.

## Project settings (`effekseer/...`)

`instance_max_count` (4000), `square_max_count` (16000), `draw_max_count` (256), `sound_script`,
`color_space` (Gamma or Linear). When particles go missing in busy scenes, compare the `EffekseerSystem` counters with these limits.
