"""
Headless Blender script: inspect a .blend stage scene and export it to glTF 2.0 Binary (.glb).
Usage: blender --background scene.blend --python blend_to_glb.py -- out.glb
"""
import bpy, sys

argv = sys.argv
out_glb = argv[argv.index("--") + 1] if "--" in argv else "out.glb"

print("=== BLEND SCENE SUMMARY ===")
print(f"Objects ({len(bpy.data.objects)}):")
for o in bpy.data.objects[:40]:
    print(f"  {o.type:8s} {o.name} loc=({o.location.x:.2f},{o.location.y:.2f},{o.location.z:.2f}) anim={bool(o.animation_data and o.animation_data.action)}")
print(f"Actions ({len(bpy.data.actions)}): {[a.name for a in bpy.data.actions[:20]]}")
print(f"Images ({len(bpy.data.images)}): {len([i for i in bpy.data.images if i.packed_file])} packed")

# Make sure all mesh objects are visible for export
for o in bpy.data.objects:
    if o.type in ('MESH', 'EMPTY', 'ARMATURE'):
        o.hide_viewport = False
        o.hide_render = False

bpy.ops.export_scene.gltf(
    filepath=out_glb,
    export_format='GLB',
    export_yup=True,
    export_apply=False,
    export_texcoords=True,
    export_normals=True,
    export_attributes=True,
    export_materials='EXPORT',
    export_animations=True,
    export_lights=False,
    export_cameras=False
)
print(f"EXPORTED -> {out_glb}")
