"""Build the orange HMT Bambino and a sampled left-to-right driver steering clip."""
from pathlib import Path
import math
import sys

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from mesh_tools import *
from mathutils import Quaternion

fresh()
orange = mat("Tangerine enamel","f66a17",0.13,0.36)
red = mat("Burnt orange","b74421",0.13,0.39)
ink = mat("Midnight spruce","203e42",0.1,0.46)
cream = mat("Ivory vinyl","fff0ca",0.04,0.42)
black = mat("Graphite rubber","252831",0,0.88)
rubber = mat("Scuffed tread","33363b",0,0.83)
steel = mat("Machined aluminium","acb8bb",0.60,0.36)
dark = mat("Gunmetal","455158",0.50,0.48)
brass = mat("Anodised gold","c89b4c",0.54,0.37)
glass = mat("Smoked blue visor","183746",0.42,0.18)
suit = mat("Petrol twill","294a50",0,0.86)

def tubing(name,points,r,m):
    for a,b in zip(points,points[1:]):
        rod(name,a,b,r,m,10)
    for p in points[1:-1]:
        ball("Mandrel bend",p,(r,r,r),m,1)

def fairing(name, sections, m, x=0):
    # Stations are longitudinal position, half-width, sill and crown heights.
    verts=[]
    for y,w,z,t in sections:
        verts.extend([(x-w*0.77,y,z),(x-w,y,z+0.045),(x-w*0.93,y,t-0.025),
                      (x-w*0.72,y,t),(x+w*0.72,y,t),(x+w*0.93,y,t-0.025),
                      (x+w,y,z+0.045),(x+w*0.77,y,z)])
    faces=[tuple(range(8))]
    for i in range(len(sections)-1):
        for j in range(8):
            a=i*8+j
            b=i*8+(j+1)%8
            faces.append((a,a+8,b+8,b))
    faces.append(tuple(reversed(range(len(verts)-8,len(verts)))))
    obj=mesh(name,verts,faces,m)
    # Establish outward normals on the closed moulding.
    import bmesh
    bm=bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces)
    bm.to_mesh(obj.data)
    bm.free()
    return obj

def ribbon(name, points, m):
    return mesh(name,points,[tuple(range(len(points)))],m)

# Ladder frame, front kingpins, axle carriers, seat stays and rear bumper.
for s in [-1,1]:
    tubing("Powder-coated frame",[(s*0.29,-0.76,0.18),(s*0.35,-0.55,0.16),
            (s*0.34,0.04,0.15),(s*0.27,0.53,0.17),(s*0.42,0.64,0.19)],0.033,red)
    tubing("Nerf bar",[(s*0.32,-0.43,0.19),(s*0.54,-0.35,0.23),(s*0.55,0.29,0.22),
            (s*0.32,0.38,0.19)],0.025,steel)
    rod("Seat stay",(s*0.33,-0.54,0.18),(s*0.22,-0.34,0.47),0.019,steel)
    rod("Track rod",(0,0.43,0.20),(s*0.48,0.62,0.20),0.014,steel)
    box("Rear bearing block",(s*0.33,-0.61,0.21),(0.085,0.13,0.13),brass,0.015)
for y in [-0.65,-0.12,0.41,0.64]:
    rod("Crossmember",(-0.33,y,0.17),(0.33,y,0.17),0.027,red)
rod("Live axle",(-0.64,-0.61,0.195),(0.64,-0.61,0.195),0.029,steel)
rod("Rear brake disc",(-0.28,-0.61,0.195),(-0.263,-0.61,0.195),0.118,steel,24)
box("Calliper",(-0.27,-0.66,0.27),(0.075,0.11,0.065),red,0.013)
tubing("Rear bumper",[(-0.48,-0.73,0.2),(-0.49,-0.87,0.24),(-0.41,-0.92,0.27),
        (0.41,-0.92,0.27),(0.49,-0.87,0.24),(0.48,-0.73,0.20)],0.039,black)
box("Aluminium floor",(0,0.23,0.185),(0.54,0.72,0.031),dark,0.013)
for s in [-1,1]:
    x=s*0.49
    fairing("Sidepod", [(-0.42,0.074,0.16,0.29),(-0.30,0.145,0.14,0.38),
            (0.11,0.143,0.14,0.365),(0.35,0.075,0.17,0.27)],orange,x)
    ribbon("Pod spear",[(x-0.072,-0.30,0.383),(x+0.072,-0.30,0.383),
            (x+0.053,0.11,0.369),(x+0.001,0.21,0.33),(x-0.043,0.11,0.369)],ink)
    box("Pod scuff rail",(x+s*0.143,-0.095,0.222),(0.022,0.39,0.045),black,0.006)
    label("Race team","HMT",(x,-0.106,0.381),0.094,cream,(-0.032,0,math.pi/2*s))
fairing("Front spoiler",[(0.68,0.44,0.145,0.22),(0.76,0.59,0.115,0.295),
        (0.88,0.58,0.125,0.28),(0.98,0.45,0.13,0.20)],orange)
ribbon("Bumper highlight",[(-0.49,0.87,0.284),(0.49,0.87,0.284),(0.46,0.91,0.259),(-0.46,0.91,0.259)],cream)
for s in [-1,1]:
    ribbon("Spoiler chevron",[(s*0.34,0.758,0.298),(s*0.47,0.758,0.298),
            (s*0.42,0.878,0.284),(s*0.315,0.878,0.284)],ink)
fairing("Nassau panel",[(0.335,0.16,0.28,0.563),(0.40,0.205,0.24,0.55),
        (0.57,0.205,0.225,0.465),(0.77,0.148,0.20,0.365)],orange)
ribbon("Number shield",[(-0.138,0.417,0.550),(0.138,0.417,0.550),(0.13,0.63,0.443),
        (0.106,0.703,0.407),(-0.106,0.703,0.407),(-0.13,0.63,0.443)],cream)
label("Number 42","42",(0,0.555,0.486),0.243,ink,(math.atan(0.50),0,math.pi))

# Exposed air-cooled single, cooling fins, carb bell, spark lead and silencer.
box("Crankcase",(0.34,-0.43,0.29),(0.24,0.25,0.19),steel,0.037)
rod("Finned barrel",(0.34,-0.45,0.33),(0.34,-0.49,0.51),0.096,dark)
for k in range(6):
    box("Cooling fin",(0.34,-0.456-k*0.006,0.356+k*0.031),(0.242-k*0.005,0.178,0.016),steel,0.006)
for x in [0.272,0.408]:
    for y in [-0.54,-0.45]:
        rod("Head nut",(x,y,0.513),(x,y,0.528),0.015,dark,6)
rod("Spark plug",(0.34,-0.49,0.517),(0.34,-0.49,0.565),0.019,cream)
tubing("HT lead",[(0.34,-0.49,0.566),(0.368,-0.53,0.59),(0.44,-0.57,0.50),(0.445,-0.51,0.34)],0.012,black)
rod("Pull-start cover",(0.423,-0.424,0.30),(0.488,-0.424,0.30),0.093,red,20)
rod("Carburettor",(0.34,-0.40,0.40),(0.35,-0.30,0.40),0.043,brass)
ball("Air filter",(0.355,-0.26,0.41),(0.09,0.09,0.068),black)
tubing("Exhaust header",[(0.34,-0.49,0.39),(0.32,-0.62,0.38),(0.24,-0.71,0.38)],0.033,dark)
rod("Silencer",(0.24,-0.72,0.38),(-0.15,-0.75,0.40),0.068,dark,16)
rod("Tailpipe",(-0.15,-0.75,0.40),(-0.22,-0.755,0.41),0.035,steel)
box("Tank",(0,0.18,0.26),(0.21,0.21,0.16),mat("Translucent ivory","dccca2"),0.038)
rod("Filler cap",(0,0.19,0.33),(0,0.19,0.36),0.047,red)
ball("Seat",(0,-0.19,0.30),(0.247,0.30,0.116),black)
seat=box("Seat back",(0,-0.376,0.42),(0.43,0.085,0.35),black,0.04)
seat.rotation_euler.x=-0.20

# Driver seated low with bent legs, ankle boots and a piped two-tone race suit.
for s in [-1,1]:
    rod("Thigh",(s*0.105,-0.15,0.37),(s*0.182,0.13,0.365),0.091,suit,12,0.078)
    rod("Shin",(s*0.183,0.13,0.365),(s*0.157,0.37,0.235),0.076,suit,12,0.056)
    ball("Boot",(s*0.157,0.405,0.247),(0.076,0.115,0.06),black)
    rod("Boot piping",(s*0.205,0.32,0.25),(s*0.205,0.42,0.25),0.011,orange)
torso=ball("Race suit",(0,-0.196,0.506),(0.228,0.148,0.268),suit,2)
torso.rotation_euler.x=0.13
for s in [-1,1]:
    ball("Shoulder flash",(s*0.149,-0.18,0.652),(0.105,0.123,0.056),cream)
rod("Zip",(0,-0.052,0.44),(0,-0.069,0.666),0.008,cream,6)
rod("Collar",(0,-0.193,0.678),(0,-0.193,0.721),0.105,black,16)
rod("Steering column",(0,0.39,0.20),(0,0.148,0.526),0.016,steel)
static=list(bpy.context.scene.objects)
join(static,"Chassis")

# Wheel assemblies have independent kingpin and axle pivots for runtime animation.
for s,side in [(-1,"L"),(1,"R")]:
    for y,axle in [(-0.61,"Rear"),(0.60,"Front")]:
        before=set(bpy.context.scene.objects)
        x=s*0.556
        z=0.192
        profile=[(-0.12,0.094),(-0.12,0.144),(-0.102,0.177),(-0.082,0.192),
                 (0.081,0.192),(0.107,0.177),(0.121,0.141),(0.121,0.094)]
        verts=[]
        for distance,radius in profile:
            for k in range(24):
                a=k*math.tau/24
                verts.append((x+distance,y+radius*math.sin(a),z+radius*math.cos(a)))
        faces=[(i*24+k,i*24+(k+1)%24,(i+1)*24+(k+1)%24,(i+1)*24+k) for i in range(len(profile)-1) for k in range(24)]
        tyre=mesh("Slick carcass",verts,[tuple(reversed(face)) for face in faces],black)
        tyre.data.materials.append(rubber)
        for poly in tyre.data.polygons:
            poly.use_smooth=True
            poly.material_index=int(poly.index//24==3)
        rod("Rim",(x-s*0.115,y,z),(x+s*0.122,y,z),0.101,brass,20)
        rod("Hub recess",(x+s*0.123,y,z),(x+s*0.125,y,z),0.074,dark,20)
        rod("Axle nut",(x+s*0.126,y,z),(x+s*0.139,y,z),0.029,steel,6)
        for j in range(3):
            a=j*math.tau/3
            yy,zz=y+0.055*math.sin(a),z+0.055*math.cos(a)
            rod("Wheel stud",(x+s*0.126,yy,zz),(x+s*0.136,yy,zz),0.010,steel,6)
        for j in [0,1,2]:
            a=0.50+j*0.13
            yy,zz=y+0.15*math.sin(a),z+0.15*math.cos(a)
            stamp=box("Sidewall inspection stamp",(x+s*0.119,yy,zz),(0.006,0.011,0.006),cream)
            stamp.rotation_euler.x=-a
        wheel=join(list(set(bpy.context.scene.objects)-before),axle+"Wheel"+side,(x,y,z))
        pivot=bpy.data.objects.new(axle+"Pivot"+side,None)
        bpy.context.collection.objects.link(pivot)
        pivot.location=(x,y,z)
        wheel.parent=pivot
        wheel.location=(0,0,0)

# Sculpt helmet shell, visor gasket, visor and a pair of crown stripes.
before=set(bpy.context.scene.objects)
head=Vector((0,-0.176,0.847))
def helmet_point(yaw,pitch,pad=0):
    a,b=math.radians(yaw),math.radians(pitch)
    return head+Vector(((0.213+pad)*math.sin(a)*math.cos(b),
                        (0.217+pad)*math.cos(a)*math.cos(b),(0.223+pad)*math.sin(b)))

def patch(name, az0,az1,el0,el1,m,pad,n=16,h=4):
    verts=[helmet_point(az0+(az1-az0)*i/n,el0+(el1-el0)*j/h,pad) for j in range(h+1) for i in range(n+1)]
    faces=[(j*(n+1)+i,(j+1)*(n+1)+i,(j+1)*(n+1)+i+1,j*(n+1)+i+1) for j in range(h) for i in range(n)]
    obj=mesh(name,verts,faces,m)
    for face in obj.data.polygons:
        face.use_smooth=True
    return obj
patch("Helmet shell",-180,180,-89,89,cream,0,40,20)
patch("Lower helmet trim",-180,180,-46,-35,ink,0.002,36,2)
for a in [-17,8,163,-172]:
    patch("Tangerine crown band",a,a+10,12,89,orange,0.003,3,12)
patch("Visor gasket",-85,85,-14,25,black,0.003,26,7)
patch("Smoked visor",-80,80,-10,21,glass,0.007,26,6)
patch("Visor reflection",-58,50,14,17,mat("Visor glint","678995",0.4,0.19),0.009,20,1)
for s in [-1,1]:
    rod("Visor pivot",(s*0.21,-0.155,0.855),(s*0.218,-0.155,0.855),0.026,dark,12)
helmet=join(list(set(bpy.context.scene.objects)-before),"Helmet",head)

# Sample hands, elbows, wheel and head together into a single glTF NLA clip.
hub=Vector((0,0.148,0.526))
wheel_tilt=math.radians(43)
axis=Vector((0,-math.sin(wheel_tilt),math.cos(wheel_tilt)))
before=set(bpy.context.scene.objects)
rim=ring("Suede steering rim",hub,0.143,0.019,black)
rim.rotation_euler.x=wheel_tilt
for angle in [0,math.pi,math.pi*1.53]:
    radial=Vector((math.cos(angle),math.sin(angle)*math.cos(wheel_tilt),math.sin(angle)*math.sin(wheel_tilt)))
    rod("Wheel spoke",hub,hub+radial*0.136,0.012,steel,8)
stripe=ball("Twelve o'clock",hub+Vector((0,0.143*math.cos(wheel_tilt),0.143*math.sin(wheel_tilt))),(0.023,0.021,0.018),orange)
steering=join(list(set(bpy.context.scene.objects)-before),"SteeringWheel",hub)
steering.rotation_mode='QUATERNION'
upper_length, lower_length = 0.209, 0.201
arms=[]
for s in [-1,1]:
    shoulder=Vector((s*0.196,-0.153,0.627))
    upper=rod("UpperSleeve",shoulder,shoulder+Vector((0,0,upper_length)),0.071,suit,12,0.058)
    lower=rod("Forearm",shoulder,shoulder+Vector((0,0,lower_length)),0.057,cream,12,0.044)
    glove=ball("Glove",hub,(0.049,0.06,0.048),red)
    arms.append((s,shoulder,upper,lower,glove))
def fit_segment(obj,a,b):
    obj.location=(a+b)/2
    obj.rotation_mode='QUATERNION'
    obj.rotation_quaternion=(b-a).to_track_quat('Z','Y')
for frame,turn in [(1,1.0),(7,0.5),(13,0.0),(19,-0.5),(25,-1.0)]:
    rot=Quaternion(axis,turn*0.92)
    steering.rotation_quaternion=rot
    steering.keyframe_insert(data_path="rotation_quaternion",frame=frame)
    helmet.rotation_euler=(0,turn*0.065,turn*0.20)
    helmet.keyframe_insert(data_path="rotation_euler",frame=frame)
    for s,shoulder,upper,lower,glove in arms:
        hand=hub+rot@Vector((s*0.142,0,0))
        reach=hand-shoulder
        unit=reach.normalized()
        bend=Vector((s*0.60,-0.12,-0.82))
        bend=(bend-unit*bend.dot(unit)).normalized()
        along=(upper_length**2-lower_length**2+reach.length_squared)/(2*reach.length)
        elbow=shoulder+along*unit+math.sqrt(max(0,upper_length**2-along**2))*bend
        fit_segment(upper,shoulder,elbow)
        fit_segment(lower,elbow,hand)
        glove.location=hand
        for part in (upper,lower,glove):
            part.keyframe_insert(data_path="location",frame=frame)
            if part!=glove:
                part.keyframe_insert(data_path="rotation_quaternion",frame=frame)
for obj in bpy.context.scene.objects:
    data=obj.animation_data
    if data and data.action:
        action=data.action
        track=data.nla_tracks.new()
        track.name="DriverSteer"
        track.strips.new(action.name,1,action)
        data.action=None
bpy.context.scene.frame_start=1
bpy.context.scene.frame_end=25
bpy.context.scene.render.fps=24
bpy.context.scene.frame_set(13)
bpy.ops.export_scene.gltf(filepath=str(OUTPUT/"kart/bambino_42.glb"),export_format='GLB',
                          export_yup=True,export_animation_mode='NLA_TRACKS',export_frame_range=True)
