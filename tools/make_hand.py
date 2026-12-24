# Cuts Nora's right hand and coat cuff out of her model, posed gripping a phone, and exports it in a
# wrist frame (x: index side, y: toward the fingers, z: out of the back of the hand) for the phone.
#   blender --background --python tools/make_hand.py [-- evan]
#   (no argument: Nora's hand round her phone; "evan": his gloved hand, clawed, for the catch)
import bpy, math, sys, bmesh, os
from mathutils import Vector, Matrix
WHO = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else "nora"
PEOPLE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "characters", "people")
OUT = os.path.join(PEOPLE, WHO + "_hand.glb")
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=os.path.join(PEOPLE, WHO + ".glb"))
arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
pb = arm.pose.bones
def rot(name, axis, deg):
    b = pb[name]
    b.rotation_mode = "XYZ"
    e = list(b.rotation_euler)
    e["XYZ".index(axis)] += math.radians(deg)
    b.rotation_euler = e
if WHO == "evan":
    # Reaching for her: fingers half curled and spread, the thumb out.
    for f, base, mid, tip, spread in [("index", 22, 35, 20, 6), ("middle", 25, 38, 20, 0), ("ring", 28, 40, 22, -6), ("pinky", 32, 42, 22, -12)]:
        rot(f + "_01_r", "X", base)
        rot(f + "_01_r", "Z", spread)
        rot(f + "_02_r", "X", mid)
        rot(f + "_03_r", "X", tip)
    rot("thumb_01_r", "Z", -25)
    rot("thumb_02_r", "X", 12)
else:
    # A grip round a phone's back: fingers curl to reach its far edge, the thumb lies along the near one.
    for f, base, mid, tip in [("index", 40, 55, 30), ("middle", 48, 60, 30), ("ring", 55, 62, 30), ("pinky", 62, 62, 30)]:
        rot(f + "_01_r", "X", base)
        rot(f + "_02_r", "X", mid)
        rot(f + "_03_r", "X", tip)
    rot("thumb_01_r", "Z", -15)
    rot("thumb_02_r", "X", 10)
    rot("thumb_03_r", "X", 8)
bpy.context.view_layer.update()
W = lambda n: arm.matrix_world @ pb[n].head
wrist = W("hand_r")
y = (W("middle_01_r") - wrist).normalized()
x = (W("index_01_r") - W("pinky_01_r"))
x = (x - y * x.dot(y)).normalized()
z = x.cross(y)
frame = Matrix((x, y, z)).transposed().to_4x4()
frame.translation = wrist
inv = frame.inverted()
print("FRAME x", tuple(round(c, 3) for c in x), "y", tuple(round(c, 3) for c in y), "z", tuple(round(c, 3) for c in z))
keep = {"Human_x": 0.26, "Human.punkduck_winter_coat_x": 0.24}
if WHO == "evan":
    keep = {"Human_x": 0.55, "Human.punkduck_winter_coat_x": 0.55, "Human.toigo_gloves_short_x": 0.3,
            "Human.mindfront_knitted_sweater_01_x": 0.55}
for o in list(bpy.data.objects):
    if o.type == "MESH" and o.name not in keep:
        bpy.data.objects.remove(o, do_unlink=True)
for o in [o for o in bpy.data.objects if o.type == "MESH"]:
    bpy.context.view_layer.objects.active = o
    for mod in list(o.modifiers):
        if mod.type == "ARMATURE":
            with bpy.context.temp_override(object=o, active_object=o):
                bpy.ops.object.modifier_apply(modifier=mod.name)
    o.parent = None
    me = o.data
    me.transform(o.matrix_world)
    o.matrix_world = Matrix.Identity(4)
    bm = bmesh.new()
    bm.from_mesh(me)
    lim = keep[o.name]
    gone = [v for v in bm.verts if (v.co - wrist).length > lim or v.co.x > wrist.x + (0.4 if WHO == "evan" else 0.12)]
    bmesh.ops.delete(bm, geom=gone, context="VERTS")
    bm.to_mesh(me)
    bm.free()
    me.transform(inv)
    for p in me.polygons:
        p.use_smooth = True
    print("KEPT", o.name, len(me.vertices))
bpy.data.objects.remove(arm, do_unlink=True)
for o in list(bpy.data.objects):
    if o.type != "MESH":
        bpy.data.objects.remove(o, do_unlink=True)
for o in bpy.data.objects:
    o.select_set(True)
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", use_selection=True, export_apply=True,
                          export_animations=False, export_skins=False, export_morph=False)
print("WROTE", OUT)
