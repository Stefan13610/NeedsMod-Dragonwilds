# Blender (headless): low-poly "Toaleta" - drewniana skrzynia z deska i dziura, oparcie, wiadro w srodku.
# Uzycie: blender -b -P model/make_toilet.py -- <out_dir>
# Wynik: SM_Toaleta.fbx (metry -> UE cm), preview_toaleta.png, toaleta.blend. Jeden material "M_Toaleta_Wood".
import bpy, bmesh, sys, os, math

out_dir = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else "."
os.makedirs(out_dir, exist_ok=True)

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene

def box(name, size, loc, mat):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc)
    o = bpy.context.active_object
    o.name = name
    o.scale = size
    bpy.ops.object.transform_apply(scale=True)
    o.data.materials.append(mat)
    return o

wood = bpy.data.materials.new("M_Toaleta_Wood")
wood.diffuse_color = (0.42, 0.27, 0.14, 1.0)
dark = bpy.data.materials.new("M_Toaleta_Dark")
dark.diffuse_color = (0.12, 0.10, 0.08, 1.0)
metal = bpy.data.materials.new("M_Toaleta_Metal")
metal.diffuse_color = (0.35, 0.36, 0.38, 1.0)

parts = []
# skrzynia: 4 sciany (bez gory), podloga
parts.append(box("Floor", (0.60, 0.60, 0.03), (0, 0, 0.015), wood))
parts.append(box("WallL", (0.03, 0.60, 0.42), (-0.285, 0, 0.21), wood))
parts.append(box("WallR", (0.03, 0.60, 0.42), (0.285, 0, 0.21), wood))
parts.append(box("WallF", (0.54, 0.03, 0.42), (0, -0.285, 0.21), wood))
parts.append(box("WallB", (0.54, 0.03, 0.42), (0, 0.285, 0.21), wood))
# deska siedziska z dziura (boolean)
seat = box("Seat", (0.62, 0.62, 0.04), (0, 0, 0.44), wood)
bpy.ops.mesh.primitive_cylinder_add(vertices=16, radius=0.15, depth=0.2, location=(0, -0.02, 0.44))
hole = bpy.context.active_object
mod = seat.modifiers.new("Hole", "BOOLEAN")
mod.operation = "DIFFERENCE"
mod.object = hole
bpy.context.view_layer.objects.active = seat
bpy.ops.object.modifier_apply(modifier="Hole")
bpy.data.objects.remove(hole)
parts.append(seat)
# oparcie z dwoch desek
parts.append(box("BackA", (0.62, 0.03, 0.30), (0, 0.30, 0.60), wood))
parts.append(box("BackB", (0.62, 0.03, 0.12), (0, 0.30, 0.82), wood))
parts.append(box("PostL", (0.04, 0.04, 0.90), (-0.29, 0.30, 0.45), dark))
parts.append(box("PostR", (0.04, 0.04, 0.90), (0.29, 0.30, 0.45), dark))
# wiadro w srodku
bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.17, depth=0.34, location=(0, -0.02, 0.20))
bucket = bpy.context.active_object
bucket.name = "Bucket"
bucket.data.materials.append(metal)
parts.append(bucket)

# polacz w jeden mesh
for o in parts: o.select_set(True)
bpy.context.view_layer.objects.active = parts[0]
bpy.ops.object.join()
mesh = bpy.context.active_object
mesh.name = "SM_Toaleta"
bpy.ops.object.shade_flat()
# UV (prosty smart project), origin na podlodze
bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=0.02)
bpy.ops.object.mode_set(mode="OBJECT")
mesh.location = (0, 0, 0)

tris = sum(len(p.vertices) - 2 for p in mesh.data.polygons)
print(f"[make_toilet] polygons={len(mesh.data.polygons)} tris={tris} materials={[m.name for m in mesh.data.materials if m]}")

# eksport FBX (UE: cm, Z up; eksporter sam konwertuje osie)
fbx = os.path.join(out_dir, "SM_Toaleta.fbx")
bpy.ops.object.select_all(action="DESELECT")
mesh.select_set(True)
bpy.ops.export_scene.fbx(filepath=fbx, use_selection=True, apply_unit_scale=True, apply_scale_options="FBX_SCALE_ALL",
                         mesh_smooth_type="FACE", use_mesh_modifiers=True, add_leaf_bones=False, path_mode="COPY")
print("[make_toilet] fbx:", fbx)

# podglad
bpy.ops.object.light_add(type="SUN", location=(2, -2, 4))
bpy.context.active_object.data.energy = 3.0
bpy.context.active_object.rotation_euler = (math.radians(50), 0, math.radians(35))
bpy.ops.object.camera_add(location=(1.6, -1.9, 1.4))
cam = bpy.context.active_object
cam.rotation_euler = (math.radians(65), 0, math.radians(40))
scene.camera = cam
scene.render.engine = "BLENDER_WORKBENCH"
scene.display.shading.light = "STUDIO"
scene.display.shading.color_type = "MATERIAL"
scene.render.resolution_x, scene.render.resolution_y = 800, 600
scene.render.filepath = os.path.join(out_dir, "preview_toaleta.png")
bpy.ops.render.render(write_still=True)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(out_dir, "toaleta.blend"))
print("[make_toilet] done")
