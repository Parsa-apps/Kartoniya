"""Original 3D cinema miniature; run with blender -b -t 6 --python ..."""
import bpy, math, os, random
from mathutils import Vector
from math import pi
bpy.ops.object.select_all(action='SELECT'); bpy.ops.object.delete(use_global=False)
def mat(name, color, metallic=0, rough=.35):
    m=bpy.data.materials.new(name);m.diffuse_color=(*color,1);m.use_nodes=True
    p=m.node_tree.nodes.get('Principled BSDF');p.inputs['Base Color'].default_value=(*color,1)
    p.inputs['Metallic'].default_value=metallic;p.inputs['Roughness'].default_value=rough
    return m
gold=mat('Champagne brass',(.87,.48,.12),.68,.24)
red=mat('Cherry velvet',(.28,.019,.063),.08,.61)
dark=mat('Plum lacquer',(.07,.018,.058),.32,.29)
ivory=mat('Vanilla',(.98,.86,.61),.04,.36)
cream=mat('Popped corn',(.96,.75,.32),0,.55)
blue=mat('Movie glass',(.055,.20,.27),.55,.18)
black=mat('Black film',(.018,.012,.025),.2,.36)
floor=mat('Stage floor',(.11,.028,.064),.2,.38)
def apply(o,m):o.data.materials.append(m);return o
def cube(n, loc, scale, m, bevel=.08,rot=None):
    bpy.ops.mesh.primitive_cube_add(size=1,location=loc);o=bpy.context.object;o.name=n;o.dimensions=scale
    if rot:o.rotation_euler=rot
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    b=o.modifiers.new('Soft toy edges','BEVEL');b.width=bevel;b.segments=4
    o.modifiers.new('Weighted normals','WEIGHTED_NORMAL')
    return apply(o,m)
def cyl(n,loc,r,depth,m,rot=None):
    bpy.ops.mesh.primitive_cylinder_add(vertices=64,radius=r,depth=depth,location=loc);o=bpy.context.object;o.name=n
    if rot:o.rotation_euler=rot
    b=o.modifiers.new('Edge highlight','BEVEL');b.width=.035;b.segments=3
    o.modifiers.new('Weighted normals','WEIGHTED_NORMAL')
    return apply(o,m)
def sphere(n,loc,scale,m):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=16,ring_count=8,location=loc);o=bpy.context.object;o.name=n;o.scale=scale
    for p in o.data.polygons:p.use_smooth=True
    return apply(o,m)
# Curved, brass-trimmed dais.
cyl('Stage bottom',(0,0,.12),2.15,.24,dark)
cyl('Gold rim',(0,0,.25),2.11,.055,gold)
cyl('Stage top',(0,0,.33),2.06,.14,red)
cube('Floor',(0,0,-.17),(200,200,.25),floor,.03)
# Vintage film camera body and luminous glass lens.
cube('Camera base',(-.48,.14,.53),(1.2,.85,.25),gold,.12)
cube('Camera body',(-.48,.14,1.02),(1.24,.86,.76),dark,.13)
cube('Camera face',(-.48,-.31,1.02),(1.03,.12,.58),red,.09)
for radius,dep,y,m in [(.33,.31,-.50,gold),(.26,.26,-.64,black),(.20,.06,-.79,blue),(.085,.02,-.835,ivory)]:
    cyl('Lens',(-.48,y,1.04),radius,dep,m,(pi/2,0,0))
for x,z,r in [(-.91,1.78,.44),(-.17,1.83,.48)]:
    cyl('Reel disc',(x,.11,z),r,.21,gold,(pi/2,0,0))
    cyl('Film inset',(x,-.01,z),r*.83,.055,black,(pi/2,0,0))
    cyl('Reel hub',(x,-.05,z),r*.19,.095,gold,(pi/2,0,0))
    for k in range(5):
        a=k*2*pi/5;cyl('Reel hole',(x+r*.54*math.cos(a),-.051,z+r*.54*math.sin(a)),r*.16,.018,red,(pi/2,0,0))
# Popcorn box, taper from base to top.
bpy.ops.mesh.primitive_cone_add(vertices=4,radius1=.40,radius2=.62,depth=.99,location=(.89,-.35,.93),rotation=(0,0,pi/4))
box=bpy.context.object;apply(box,red)
b=box.modifiers.new('Rounded carton','BEVEL');b.width=.047;b.segments=3
for x in [.65,.89,1.13]:
    cube('Vanilla stripe',(x,-.703,.93),(.115,.055,.87),ivory,.015,(-.12,0,0))
cube('Carton lip',(.89,-.35,1.43),(.90,.90,.075),gold,.035)
random.seed(31)
for i in range(38):
    x=.89+random.uniform(-.35,.35);y=-.35+random.uniform(-.35,.35);z=1.48+random.uniform(0,.27)
    sphere('Popcorn',(x,y,z),(.11,.11,.095),cream if i%3==0 else ivory)
# Small ticket at front.
cube('Ticket',(-.13,-1.28,.52),(1.14,.55,.12),gold,.065,(0,.02,-.17))
for i in range(6):
    cube('Ticket perforation',(-.57+i*.17,-1.32,.59),(.061,.026,.008),red,.004,(0,0,-.17))
# Curtain folds, discreet warm bokeh.
for i in range(13):
    x=-3.4+i*.52
    cyl('Velvet fold',(x,2.4,1.61),.33,3.8,red)
cube('Gold valance',(0,2.19,3.30),(7.5,.30,.15),gold,.05)
def area(n,loc,target,energy,color,size):
    bpy.ops.object.light_add(type='AREA',location=loc);o=bpy.context.object;o.name=n;o.data.energy=energy;o.data.color=color;o.data.shape='DISK';o.data.size=size
    o.rotation_euler=(Vector(target)-o.location).to_track_quat('-Z','Y').to_euler()
area('Warm key',(-4,-5,6),(0,0,1),700,(1,.72,.44),5)
area('Soft rose fill',(4,-3,4),(0,0,1),500,(1,.38,.55),4)
area('Cool rim',(0,2,5),(0,0,1),850,(.43,.68,1),3)
bpy.ops.object.camera_add(location=(4.5,-8,4.8));cam=bpy.context.object
cam.rotation_euler=(Vector((0,0,1.1))-cam.location).to_track_quat('-Z','Y').to_euler();cam.data.type='ORTHO';cam.data.ortho_scale=5.1
s=bpy.context.scene;s.camera=cam;s.render.engine='CYCLES';s.cycles.samples=48;s.cycles.use_denoising=False
s.render.resolution_x=720;s.render.resolution_y=480;s.render.resolution_percentage=100
s.world.color=(.10,.045,.065);s.render.image_settings.file_format='PNG';s.render.filepath='/tmp/kartoniya-premiere.png'
bpy.ops.render.render(write_still=True)
