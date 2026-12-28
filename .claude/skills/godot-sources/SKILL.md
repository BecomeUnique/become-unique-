---
name: godot-sources
description: Use to look up or download the official source and docs of Jolt Physics, Terrain3D, Effekseer for Godot, Voxel Tools (godot_voxel) or Recast Navigation, and to check which need installing in a Godot project
---

# Godot library sources

Download pinned copies for reading (all, or only the names given):

```bash
bash .claude/skills/godot-sources/scripts/fetch.sh [jolt terrain3d effekseer voxel recast]
```

They go to `~/godot-sources` (override with `GODOT_SOURCES_DIR`), outside the project. Cloud containers are temporary, so
run it again in a new session.

| Name | Version | In a Godot project | Docs in the clone | Skill |
|---|---|---|---|---|
| jolt | v5.7.0 | **Built into Godot 4.4+**, default for new 3D projects from 4.6 | `Docs/`, `Jolt/` | physics-system |
| recast | v1.6.0 | **Built into Godot** (baking behind `NavigationRegion3D`) | headers in `Recast/Include`, `Detour/Include` | ai-navigation |
| terrain3d | v1.1.0-stable | Addon, Godot 4.5+ | `doc/docs`, `doc/api` | terrain3d |
| effekseer | 1.80.7 | Addon, Godot 4.6+ | `Docs/source/en` | effekseer |
| voxel | v1.7x | Addon, Godot 4.4.1+ | `doc/source` | voxel-tools |

- Do not add Jolt or Recast to a Godot project: use the engine's own nodes. Godot 4.8 bundles Jolt 5.6.0 and Recast 1.6.0, so
  the Jolt clone is slightly newer.
- These clones have no compiled addon libraries. Install addons from each project's GitHub Releases or the Godot asset
  library.
