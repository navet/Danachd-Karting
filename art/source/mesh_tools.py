"""Blender helpers. Author in metres, with +Y forward and +Z up."""
import math
from pathlib import Path

import bpy
from mathutils import Vector

OUTPUT = Path(__file__).resolve().parents[1] / "models"

def fresh():
    bpy.ops.wm.read_factory_settings(use_empty=True)

def mat(name, hex_color, metal=0.0, rough=0.68):
    existing = bpy.data.materials.get(name)
    if existing:
        return existing
    rgb = [int(hex_color[i:i+2], 16) / 255 for i in (0,2,4)]
    rgba = tuple(v/12.92 if v < 0.04045 else ((v+0.055)/1.055)**2.4 for v in rgb) + (1,)
    m = bpy.data.materials.new(name)
    m.diffuse_color = rgba
    m.use_nodes = True
    bs = m.node_tree.nodes.get("Principled BSDF")
    bs.inputs["Base Color"].default_value = rgba
    bs.inputs["Roughness"].default_value = rough
    bs.inputs["Metallic"].default_value = metal
    return m

def finish(name, material):
    obj = bpy.context.object
    obj.name = name
    obj.data.materials.append(material)
    return obj

def box(name, pos, size, material, bevel=0):
    bpy.ops.mesh.primitive_cube_add(size=1, location=pos)
    obj = finish(name, material)
    obj.dimensions = size
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    if bevel:
        chamfer = obj.modifiers.new("Pressed edge", "BEVEL")
        chamfer.width = bevel
        chamfer.segments = 2
        bpy.ops.object.modifier_apply(modifier=chamfer.name)
        weighted = obj.modifiers.new("Face normals","WEIGHTED_NORMAL")
        bpy.ops.object.modifier_apply(modifier=weighted.name)
    return obj

def rod(name, a, b, radius, material, sides=10, radius_end=None):
    start, end = Vector(a), Vector(b)
    delta = end - start
    bpy.ops.mesh.primitive_cone_add(vertices=sides, radius1=radius, radius2=radius if radius_end is None else radius_end,
                                    depth=delta.length, location=(start+end)/2)
    obj = finish(name, material)
    obj.rotation_euler = delta.to_track_quat('Z','Y').to_euler()
    return obj

def ball(name, pos, scale, material, subdivisions=2):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=subdivisions, radius=1, location=pos)
    obj = finish(name,material)
    obj.scale = scale
    return obj

def mesh(name, vertices, faces, material):
    data = bpy.data.meshes.new(name)
    data.from_pydata(vertices, [], faces)
    data.update()
    obj = bpy.data.objects.new(name,data)
    bpy.context.collection.objects.link(obj)
    data.materials.append(material)
    return obj

def ring(name, pos, radius, tube, material):
    bpy.ops.mesh.primitive_torus_add(location=pos,major_segments=24,minor_segments=8,major_radius=radius,minor_radius=tube)
    return finish(name,material)

def label(name, value, pos, height, material, rotation=(math.pi/2,0,0)):
    data = bpy.data.curves.new(name,'FONT')
    data.body = value
    data.align_x = 'CENTER'
    data.align_y = 'CENTER'
    data.size = height
    font = Path("C:/Windows/Fonts/arialbd.ttf")
    if font.exists():
        data.font = bpy.data.fonts.load(str(font),check_existing=True)
    obj = bpy.data.objects.new(name,data)
    bpy.context.collection.objects.link(obj)
    obj.location, obj.rotation_euler = pos, rotation
    data.materials.append(material)
    bpy.ops.object.select_all(action='DESELECT')
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.convert(target='MESH')
    return bpy.context.object

def join(objects, name, origin=(0,0,0)):
    bpy.ops.object.select_all(action='DESELECT')
    for obj in objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    bpy.ops.object.join()
    obj = bpy.context.object
    bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
    bpy.context.scene.cursor.location = origin
    bpy.ops.object.origin_set(type='ORIGIN_CURSOR')
    bpy.context.scene.cursor.location = (0,0,0)
    obj.name = name
    return obj

def export(relative, merge=True):
    if merge:
        join(list(bpy.context.scene.objects), Path(relative).stem)
    bpy.ops.export_scene.gltf(filepath=str(OUTPUT/relative),export_format='GLB',export_yup=True,
                              export_animations=True,export_cameras=False,export_lights=False)
