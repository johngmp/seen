#!/bin/bash
# Import the MakeHuman characters and point each at the humanoid bone map.
cd "$(dirname "$0")/.."
godot --headless --path . --import > /dev/null 2>&1
for f in assets/characters/people/*.glb; do
  grep -q retarget/bone_map "$f.import" || python3 tools/set_retarget.py "$f.import" Human_rig_x/Skeleton3D res://assets/characters/bonemap_mh.tres
done
godot --headless --path . --import 2>&1 | grep -E "SCRIPT ERROR|ERROR: .*glb" | head
