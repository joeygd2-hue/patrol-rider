"""Cycles renders of kit cars (bpy). Views: studio angles, or the solved camera of a reference photo."""
import math, sys
import numpy as np
import bpy

LOOK = {  # name: (rgb, roughness, metallic, coat, emission)
    'paint': ((.55, .56, .58), .28, .0, 1.0, 0), 'gloss': ((.012, .012, .014), .12, 0, 1, 0), 'black': ((.02, .02, .022), .55, 0, 0, 0),
    'glass': ((.012, .015, .02), .04, 0, 1, 0), 'metal': ((.75, .75, .77), .22, 1, 0, 0), 'rim': ((.05, .05, .055), .3, .6, .6, 0),
    'tyre': ((.018, .018, .019), .8, 0, 0, 0), 'red': ((.45, .008, .01), .15, 0, 1, .15), 'lamp': ((.9, .92, .95), .2, 0, 0, 1.6), 'redlamp': ((.75, .01, .01), .2, 0, 1, .55),
    'amber': ((.42, .16, .02), .25, 0, 1, 0), 'white': ((.8, .8, .8), .5, 0, 0, 0), 'disc': ((.45, .45, .46), .35, 1, 0, 0), 'caliper': ((.02, .07, .45), .3, 0, 1, 0), 'interior': ((.05, .05, .055), .7, 0, 0, 0)}


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s = bpy.context.scene; s.render.engine = 'CYCLES'; s.cycles.device = 'CPU'; s.cycles.use_denoising = True; s.cycles.max_bounces = 5
    s.view_settings.view_transform = 'AgX'; s.view_settings.look = 'AgX - Medium High Contrast'; return s


def material(name, look, vertex=False):
    m = bpy.data.materials.new(name); m.use_nodes = True; b = m.node_tree.nodes['Principled BSDF']; rgb, rough, metal, coat, em = look
    b.inputs['Base Color'].default_value = (*rgb, 1); b.inputs['Roughness'].default_value = rough; b.inputs['Metallic'].default_value = metal
    b.inputs['Coat Weight'].default_value = coat; b.inputs['Coat Roughness'].default_value = .04
    if em: b.inputs['Emission Color'].default_value = (*rgb, 1); b.inputs['Emission Strength'].default_value = em
    if vertex:
        a = m.node_tree.nodes.new('ShaderNodeVertexColor'); a.layer_name = 'Col'; m.node_tree.links.new(a.outputs['Color'], b.inputs['Base Color'])
    return m


def add(name, mesh, look):
    """mesh in car mm; Blender space: x right, y forward (= -z), z up, metres."""
    V = np.stack([mesh.V[:, 0], -mesh.V[:, 2], mesh.V[:, 1]], 1) / 1000; N = np.stack([mesh.N[:, 0], -mesh.N[:, 2], mesh.N[:, 1]], 1)
    me = bpy.data.meshes.new(name); me.from_pydata(V.tolist(), [], mesh.F.tolist()); me.polygons.foreach_set('use_smooth', [True] * len(me.polygons)); me.update()
    if len(me.polygons) == len(mesh.F): me.normals_split_custom_set(N[mesh.F.ravel()].tolist())
    if mesh.C is not None:
        c = me.color_attributes.new('Col', 'FLOAT_COLOR', 'POINT'); c.data.foreach_set('color', np.concatenate([mesh.C ** 2.2, np.ones((len(mesh.V), 1))], 1).ravel())
    o = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(o); me.materials.append(look); return o


def studio(floor=True, night=False):
    w = bpy.data.worlds.new('w'); bpy.context.scene.world = w; w.use_nodes = True; bg = w.node_tree.nodes['Background']; bg.inputs[0].default_value = (.55, .6, .68, 1) if not night else (.02, .03, .06, 1); bg.inputs[1].default_value = .55 if not night else .5
    def area(loc, rot, size, power, col=(1, 1, 1)):
        l = bpy.data.lights.new('a', 'AREA'); l.shape = 'RECTANGLE'; l.size, l.size_y = size; l.energy = power; l.color = col; o = bpy.data.objects.new('a', l); o.location = loc; o.rotation_euler = [math.radians(a) for a in rot]; bpy.context.collection.objects.link(o)
    k = .25 if night else 1
    area((0, -1.4, 5.2), (0, 0, 0), (1.6, 7), 520 * k); area((6, -1.4, 3), (0, 65, 0), (3, 8), 380 * k); area((-6, -1.4, 3), (0, -65, 0), (3, 8), 380 * k); area((0, 6.5, 2.6), (-70, 0, 0), (6, 2), 200 * k); area((0, -9.5, 2.6), (70, 0, 0), (6, 2), 200 * k)
    if floor:
        bpy.ops.mesh.primitive_plane_add(size=80); p = bpy.context.object; p.data.materials.append(material('floor', ((.16, .165, .175), .38, 0, 0, 0)))


def camera(eye, at, lens=60):
    """eye / at in car mm."""
    from mathutils import Vector
    c = bpy.data.cameras.new('c'); c.lens = lens; o = bpy.data.objects.new('c', c); f = lambda p: Vector((p[0] / 1000, -p[2] / 1000, p[1] / 1000)); o.location = f(eye); o.rotation_euler = (f(at) - f(eye)).to_track_quat('-Z', 'Y').to_euler(); bpy.context.collection.objects.link(o); bpy.context.scene.camera = o; return o


def shoot(path, size=(960, 540), samples=24):
    s = bpy.context.scene; s.render.resolution_x, s.render.resolution_y = size; s.cycles.samples = samples; s.render.filepath = path; s.render.image_settings.file_format = 'JPEG'; s.render.image_settings.quality = 92; s.cycles.use_adaptive_sampling = True; bpy.ops.render.render(write_still=True)
