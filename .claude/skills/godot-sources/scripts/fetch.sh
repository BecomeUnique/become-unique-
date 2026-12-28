#!/usr/bin/env bash
# Shallow-clones pinned library sources for reference. Existing clones are kept.
set -euo pipefail

dest="${GODOT_SOURCES_DIR:-$HOME/godot-sources}"
mkdir -p "$dest"
[ $# -gt 0 ] || set -- jolt terrain3d effekseer voxel recast

for name in "$@"; do
	case "$name" in
		jolt) repo=jrouwe/JoltPhysics tag=v5.7.0 ;;
		terrain3d) repo=TokisanGames/Terrain3D tag=v1.1.0-stable ;;
		effekseer) repo=effekseer/EffekseerForGodot4 tag=1.80.7 ;;
		voxel) repo=Zylann/godot_voxel tag=v1.7x ;;
		recast) repo=recastnavigation/recastnavigation tag=v1.6.0 ;;
		*) echo "Unknown library: $name" >&2; exit 1 ;;
	esac
	if git --git-dir="$dest/$name/.git" rev-parse HEAD >/dev/null 2>&1; then
		echo "$name: already in $dest/$name"
		continue
	fi
	(cd / && GIT_LFS_SKIP_SMUDGE=1 git -c advice.detachedHead=false clone -q --depth 1 --branch "$tag" \
		"https://github.com/$repo.git" "$dest/$name")
	echo "$name: $tag -> $dest/$name"
done
