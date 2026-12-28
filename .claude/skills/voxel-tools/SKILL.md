---
name: voxel-tools
description: Use when building or editing voxel terrain in Godot 4 with Zylann's Voxel Tools (godot_voxel) — VoxelTerrain, VoxelLodTerrain, VoxelTool digging and building, generators, meshers, streams, saving, destructible terrain
---

# Voxel Tools (godot_voxel)

Written from the official docs of the GDExtension release `v1.7x` (MIT). The examples were not run in Godot.
Source: https://github.com/Zylann/godot_voxel · Docs: https://voxel-tools.readthedocs.io — get a local copy with the
**godot-sources** skill; class pages are in `doc/source/api/`.

## Is it the right tool?

Use it for terrain that players dig or build, with caves and overhangs. For terrain that is only sculpted by the developer, a
heightmap (**terrain3d**) is faster and simpler. It is not suited to tiny Teardown-style voxels.

## Install

- **GDExtension** (tags ending in `x`): copy `addons/zylann.voxel` from the release zip into an official Godot 4.4.1+.
  `FastNoise2` is not included. The docs call it less tested than the module.
- **Module** (tags without `x`): a custom Godot build. Exporting also needs matching export templates.
- Never use both together: the classes conflict.
- The repo holds no compiled libraries, and its `voxel.gdextension` is a developer file. Use the release zip.

## Choose the pieces

| | Blocky (Minecraft-like) | Smooth |
|---|---|---|
| Node | `VoxelTerrain` | `VoxelLodTerrain` for large worlds, or `VoxelTerrain` |
| Mesher | `VoxelMesherBlocky` + `VoxelBlockyLibrary` | `VoxelMesherTransvoxel` |
| Channel | `VoxelBuffer.CHANNEL_TYPE` | `VoxelBuffer.CHANNEL_SDF` |
| Generator | `VoxelGeneratorNoise2D` | `VoxelGeneratorNoise`, `VoxelGeneratorGraph` |

`VoxelMesherCubes` uses `CHANNEL_COLOR`. The generator, mesher and tool must all use the **same channel**.

Every scene also needs a `VoxelViewer` under the camera or player. Without one, nothing loads in game.
In a blocky library, model 0 should be `VoxelBlockyModelEmpty` (air).

## Edit at runtime

Keep one `VoxelTool`; each `get_voxel_tool()` call creates a new one.

```gdscript
extends Node3D

@export var terrain: VoxelLodTerrain
@export var camera: Camera3D
var _tool: VoxelTool


func _ready() -> void:
	_tool = terrain.get_voxel_tool()
	_tool.channel = VoxelBuffer.CHANNEL_SDF


func dig(radius: float) -> void:
	_edit(VoxelTool.MODE_REMOVE, radius)


func build(radius: float) -> void:
	_edit(VoxelTool.MODE_ADD, radius)


func _edit(mode: VoxelTool.Mode, radius: float) -> void:
	# raycast() takes world space; edits use the terrain's local voxel space.
	var hit := _tool.raycast(camera.global_position, -camera.global_basis.z, 20.0)
	if hit == null:
		return
	var center := Vector3(hit.position)
	var area := AABB(center - Vector3.ONE * radius, Vector3.ONE * radius * 2.0)
	if not _tool.is_area_editable(area):
		return
	_tool.mode = mode
	_tool.do_sphere(center, radius)
```

Blocky: set `channel = CHANNEL_TYPE`, `mode = MODE_SET`, `value = <model id>`, then `do_point(hit.position)`. To place a
block, use `hit.previous_position`; to remove one, set `value = 0`.

- Only loaded areas can be edited, and with LOD only LOD 0 (near the viewer).
- Prefer bulk calls (`do_sphere`, `do_box`, `do_path`, `copy`/`paste`) to per-voxel loops.
- Debris: `VoxelToolLodTerrain.separate_floating_chunks(box, parent)` turns floating pieces into rigid bodies. It is
  expensive; keep the box around 30 voxels.

## Custom generators

Extend `VoxelGeneratorScript` and override `_get_used_channels_mask()` and `_generate_block(buffer, origin, lod)`.

- SDF is negative inside matter and positive in air. Write gradients with `set_voxel_f`, not just 1 and -1.
- With LOD, world position = `origin + (local << lod)`.
- It runs on **several threads**: no scene-tree access, no shared mutable state, and call `Curve.bake()` in `_init()`.
- `VoxelGeneratorGraph` avoids scripting.

## Saving

Assign a stream at runtime. By default only modified blocks are stored.

```gdscript
func open_world(path: String) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())  # the folder must exist
	var stream := VoxelStreamSQLite.new()
	stream.database_path = path
	terrain.stream = stream


func save_world() -> void:
	var tracker := terrain.save_modified_blocks()
	while not tracker.is_complete() and not tracker.is_aborted():
		await get_tree().process_frame
```

Saving is asynchronous. To switch worlds, create a **new** stream instead of changing `database_path`, and do not embed the
stream in a `.tscn`.

## Navigation

There is no built-in navmesh for voxel terrain. Options in the docs: `VoxelAStarGrid3D` (blocky, short range, agents of 1×2
voxels), `AStar3D` waypoints placed with raycasts, or baking your own navmesh, which can stutter.

## Pitfalls

| Symptom | Check |
|---|---|
| Nothing in game, fine in editor | `VoxelViewer` missing |
| Terrain is flat grey | No light or `WorldEnvironment` |
| Edits do nothing | Wrong `channel`, or the area is not editable |
| Smooth terrain looks blocky | SDF without gradients |
| Generator crashes at random | Thread safety |
| C# cannot see the classes | GDExtension has no C# bindings: use `Call`, `Get`, `Set`, `ClassDB.Instantiate` |
