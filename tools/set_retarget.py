# Points a skeleton GLB's import settings at a humanoid BoneMap, so Godot renames
# its bones to the shared humanoid names and fixes rest poses on import. Every
# character and animation source then uses the same "%GeneralSkeleton" tracks.
#   python3 tools/set_retarget.py <file.glb.import> <Skeleton node path> <bonemap.tres>
import re, sys
imp, node, bmap = sys.argv[1:4]
s = open(imp).read()
sub = ('_subresources={\n"nodes": {\n"PATH:%s": {\n"retarget/bone_map": Resource("%s"),\n"retarget/rest_fixer/fix_silhouette/enable": true\n}\n}\n}' % (node, bmap))
s = s.replace('_subresources={}', sub) if '_subresources={}' in s else re.sub(r'_subresources=\{.*?\n\}(?=\n)', lambda m: sub, s, flags=re.S)
open(imp, 'w').write(s)
print(imp, 'ok' if 'retarget/bone_map' in s else 'FAILED')
