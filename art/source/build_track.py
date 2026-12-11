"""Run with blender -b -P art/source/build_track.py."""
import math
import random
import sys
from pathlib import Path
sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from mesh_tools import *

def palette():
    return (mat("Enamel • spruce","244c49"),mat("Warm linen","eaddbd"),mat("Vermilion","bc5035"),
            mat("Blue-black glazing","314d56",0.22,0.26),mat("Galvanised","9da79d",0.4),
            mat("Dark timber","624e3e"),mat("Muted roof zinc","586b6b",0.18))

def pavilion(name, width, depth, height, roof_color):
    fresh()
    teal,cream,red,glass,metal,wood,zinc = palette()
    roof = mat("Standing seam",roof_color,0.18)
    half, front = width/2, -depth/2
    box("Concrete plinth",(0,0,0.14),(width,depth,0.28),mat("Plinth","878a78"),0.08)
    box("Weatherboard shell",(0,0,height/2+0.1),(width-0.12,depth-0.12,height-0.14),cream,0.05)
    # Standing seam gable with deep eaves; two separate planes catch the sun.
    pitch = 0.20
    for side in (-1,1):
        y = side*depth*0.26
        panel = box("Folded roof",(0,y,height+0.18+depth*pitch*0.26),(width+0.55,depth*0.56,0.12),roof,0.035)
        panel.rotation_euler.x = -side*pitch
        for k in range(round(width/0.85)+1):
            x = -half + k*width/round(width/0.85)
            rod("Roof seam",(x,0,height+0.25+depth*pitch*0.52),(x,side*depth*0.54,height+0.23),0.023,zinc,6)
    box("Ridge cap",(0,0,height+0.25+depth*pitch*0.52),(width+0.57,0.13,0.1),roof)
    bays = max(3,round(width/2.4))
    for side in (-1,1):
        for k in range(bays):
            x = -half+(k+0.5)*width/bays
            y = side*(depth/2+0.025)
            box("Inset window frame",(x,y,height*0.53),(width/bays-0.28,0.13,height*0.52),teal,0.03)
            box("Glazing",(x,y+side*0.075,height*0.53),(width/bays-0.42,0.035,height*0.42),glass)
            box("Mullion",(x,y+side*0.11,height*0.53),(0.055,0.045,height*0.46),cream)
        box("Painted fascia",(0,side*(depth/2+0.1),height-0.1),(width+0.26,0.16,0.42),teal)
    label("Fascia lettering",name,(0,front-0.19,height-0.10),0.39,cream)
    for x in [-half+0.16,half-0.16]:
        box("Rain pipe",(x,front-0.10,height/2),(0.09,0.11,height),metal)
    for k in range(2):
        x = width*(0.23+k*0.11)
        box("Roof vent",(x,depth*0.20,height+0.60),(0.70,0.61,0.30),metal,0.05)
        for j in range(4):
            box("Grille",(x-0.21+0.14*j,depth*0.20,height+0.756),(0.06,0.45,0.02),zinc)
    export("track/"+{"RACE CONTROL":"race_control","CLUBHOUSE":"clubhouse","SCRUTINEERING":"workshop"}[name]+".glb")

def tree(conifer):
    fresh()
    rng = random.Random(87 if conifer else 173)
    bark=mat("Bark","6c5b47")
    colors=["325548","416849","527b50","608455"] if conifer else ["54774d","6e8a50","809956","94a860"]
    leaves=[mat("Leaf "+str(i),c) for i,c in enumerate(colors)]
    rod("Tapering trunk",(0,0,0),(0.06,0,3.5),0.25,bark,8,0.10)
    if conifer:
        for i,(z,r,h) in enumerate([(1.1,2.15,3.4),(2.45,1.67,3.1),(3.8,1.12,2.8)]):
            verts=[(0.08,0,z+h)]
            for j in range(12):
                a=j*math.tau/12+0.25*i
                rr=r*rng.uniform(0.82,1.10)
                verts.append((rr*math.cos(a),rr*math.sin(a),z+rng.uniform(-0.22,0.22)))
            obj=mesh("Needle tier",verts,[(0,1+j,1+(j+1)%12) for j in range(12)]+[tuple(range(12,0,-1))],leaves[i])
            obj.data.materials.append(leaves[i+1])
            for face in obj.data.polygons:
                face.material_index = int(rng.random()<0.28)
    else:
        for j,(x,y,z,r) in enumerate([(-1.1,-0.45,3.45,1.65),(1.12,-0.44,3.7,1.52),(0,1.12,4.0,1.68),(-0.35,-0.12,5.15,1.65)]):
            rod("Bough",(0,0,1.35),(x,y,z),0.17,bark,7,0.06)
            obj=ball("Faceted crown",(x,y,z),(r,r*0.92,r*0.96),leaves[j%3],2)
            obj.data.materials.append(leaves[min(j+1,3)])
            for vertex in obj.data.vertices:
                vertex.co *= rng.uniform(0.93,1.07)
            for face in obj.data.polygons:
                face.material_index=int(face.center.z>0.05 and rng.random()<0.50)
    export("track/"+("scots_pine" if conifer else "birch")+".glb")

def canopy():
    fresh()
    teal,cream,red,glass,metal,wood,zinc=palette()
    for x in (-2,2):
        for y in (-1.6,1.6):
            rod("Folding leg",(x,y,0),(x,y,2.25),0.055,metal,8)
    pts=[(-2.15,-1.75,2.2),(2.15,-1.75,2.2),(2.15,1.75,2.2),(-2.15,1.75,2.2),(-0.7,0,3.04),(0.7,0,3.04)]
    obj=mesh("Canvas",pts,[(0,1,5,4),(1,2,5),(2,3,4,5),(3,0,4)],red)
    obj.data.materials.append(cream)
    obj.data.polygons[1].material_index=obj.data.polygons[3].material_index=1
    for y in [-1.75,1.75]:
        box("Valance",(0,y,2.13),(4.32,0.05,0.21),red)
    box("Trolley",(0.9,0.4,0.52),(1.0,0.52,0.79),teal,0.06)
    for i in range(3):
        box("Drawer",(0.9,0.13,0.42+i*0.18),(0.82,0.04,0.04),metal)
    box("Bench",(-0.80,0.4,0.77),(1.6,0.68,0.1),cream)
    for x in [-1.45,-0.17]:
        box("Trestle",(x,0.4,0.36),(0.07,0.54,0.72),metal)
    export("track/pit_awning.glb")

def van():
    fresh()
    teal,cream,red,glass,metal,wood,zinc=palette()
    box("Body",(0,-0.22,1.11),(1.72,3.65,1.62),cream,0.16)
    box("Cab",(0,1.47,1.09),(1.67,1.12,1.37),teal,0.14)
    box("Windscreen",(0,2.02,1.43),(1.46,0.07,0.46),glass,0.035)
    for s in [-1,1]:
        box("Flank stripe",(s*0.865,-0.32,0.96),(0.017,3.30,0.20),teal)
        for y in [-1.17,1.23]:
            rod("Road wheel",(s*0.76,y,0.37),(s*0.93,y,0.37),0.34,mat("Tyres","292f30"),16)
            rod("Steel hub",(s*0.935,y,0.37),(s*0.95,y,0.37),0.16,metal,12)
    for x in [-0.57,0.57]:
        box("Front lamp",(x,2.038,0.93),(0.34,0.04,0.16),cream,0.025)
        box("Tail lamp",(x,-2.058,0.90),(0.16,0.06,0.28),red,0.02)
    for side in [-1,1]:
        box("Cab side glass",(side*0.841,1.39,1.46),(0.03,0.61,0.41),glass,0.035)
    for n in range(4):
        box("Roof rib",(0,-1.4+n*0.57,1.926),(1.43,0.039,0.035),metal,0.012)
    box("Rear door split",(0,-2.047,1.16),(0.025,0.018,1.09),zinc)
    export("track/service_van.glb")

def gantry():
    fresh()
    teal,cream,red,glass,metal,wood,zinc=palette()
    # The pit exit runs alongside the racing surface on the negative-X side.
    towers = (-9.75, 5.35)
    middle = sum(towers)/2
    span = towers[1] - towers[0] + 0.64
    for x in towers:
        box("Foot",(x,0,0.15),(0.72,2.60,0.30),zinc,0.05)
        for y in (-1.09,1.09):
            rod("Upright",(x,y,0.24),(x,y,3.61),0.12,metal)
        for k in range(3):
            z = 0.30+k*1.08
            rod("Cross brace",(x,-1.09,z),(x,1.09,z+1.08),0.06,metal)
            rod("Cross brace",(x,1.09,z),(x,-1.09,z+1.08),0.06,metal)

    # A solid deck occludes the whole Bambino during a crossing in the race camera.
    box("Timing deck",(middle,0,3.80),(span,3.20,0.52),teal,0.055)
    box("Deck cap",(middle,0,4.10),(span+0.08,3.28,0.09),cream,0.025)
    label("Roof sign","L A R K H A L L",(0,0,4.151),0.91,teal,(0,0,0))
    label("Circuit sign","L A R K H A L L",(0,-1.605,3.80),0.47,cream)
    for y in (-1.52,1.52):
        for k in range(9):
            x = towers[0]+k*(towers[1]-towers[0])/8
            rod("Rail stanchion",(x,y,4.14),(x,y,4.70),0.037,metal,8)
        rod("Handrail",(towers[0],y,4.70),(towers[1],y,4.70),0.046,metal,8)
    box("Start lights",(0,-1.42,3.34),(2.3,0.32,0.42),mat("Signal housing","233132"),0.05)
    for k in range(5):
        x = -0.82+k*0.41
        rod("Lens",(x,-1.588,3.34),(x,-1.62,3.34),0.117,red,12)

    join(list(bpy.context.scene.objects), "TimingDeck")
    # Godot imports these boxes as static walls. Wheel probes see only the road.
    for i,x in enumerate(towers):
        box(f"BridgePier{i}-colonly",(x,0,1.78),(0.72,2.60,3.56),zinc)
    export("track/timing_bridge.glb",merge=False)


def trackside():
    fresh()
    teal,cream,red,glass,metal,wood,zinc=palette()
    for x in [-0.78,0.78]:
        for y in [-0.48,0.48]:
            box("Timber post",(x,y,1.06),(0.09,0.09,2.12),wood)
    box("Shelter back",(0,0.49,1.04),(1.64,0.08,1.73),teal)
    box("Half-height front",(0,-0.5,0.50),(1.68,0.07,0.96),teal)
    roof = box("Weather hood",(0,-0.05,2.19),(1.99,1.54,0.13),cream,0.03)
    roof.rotation_euler.x=0.09
    person=(0.23,-0.1)
    ball("Marshal coat",(*person,1.17),(0.28,0.17,0.4),red)
    ball("High vis bib",(*person,1.27),(0.282,0.174,0.20),mat("Signal orange","fb783c"))
    ball("Head",(*person,1.64),(0.145,0.137,0.173),mat("Face","b57f5d"))
    ball("Cap",(*person,1.75),(0.16,0.15,0.077),cream)
    label("Post sign","M",(0,-0.543,0.62),0.55,cream)
    export("track/marshal_post.glb")
    fresh()
    teal,cream,red,glass,metal,wood,zinc=palette()
    for x in [-1.49,1.49]:
        box("Stake",(x,0,0.59),(0.105,0.12,1.18),wood)
    box("Board",(0,0,1.0),(3.4,0.1,0.73),teal,0.035)
    box("Painted border",(0,-0.058,0.696),(3.25,0.016,0.036),red)
    label("Club mark","H M T   /   R A C I N G",(0,-0.061,1.04),0.265,cream)
    export("track/club_board.glb")
    fresh()
    teal,cream,red,glass,metal,wood,zinc=palette()
    rod("Flagstaff",(0,0,0),(0,0,4.4),0.047,metal,8,0.035)
    rod("Foot",(0,0,0),(0,0,0.14),0.226,zinc)
    verts=[(0.045,0,4.26),(0.48,0.09,4.23),(0.90,0.04,4.14),(1.34,-0.13,4.04),
           (0.045,0,3.47),(0.48,0.09,3.48),(0.90,0.04,3.46),(1.34,-0.13,3.37)]
    flag=mesh("Windswept pennant",verts,[(0,1,5,4),(1,2,6,5),(2,3,7,6)],cream)
    flag.data.materials.append(red)
    flag.data.polygons[1].material_index=1
    flag.data.materials[0].use_backface_culling=False
    flag.data.materials[1].use_backface_culling=False
    export("track/club_flag.glb")

def paddock_trailer():
    fresh()
    teal,cream,red,glass,metal,wood,zinc=palette()
    box("Transporter shell",(0,0,1.72),(2.35,6.3,2.60),teal,0.10)
    box("Roof",(0,0,3.04),(2.40,6.36,0.13),cream,0.045)
    for x in [-1.18,1.18]:
        box("Ivory belt",(x,0,1.67),(0.027,6.10,0.23),cream)
        box("Orange pinstripe",(x,0,1.48),(0.03,6.10,0.06),red)
        for y in [-0.9,0.0]:
            rod("Twin axle tyre",(x*0.90,y,0.48),(x*1.048,y,0.48),0.39,mat("Transport tyre","2d3233"),16)
            rod("Hub",(x*1.05,y,0.48),(x*1.064,y,0.48),0.19,metal,12)
    box("Rear door",(0,-3.17,1.71),(2.16,0.05,2.30),zinc,0.025)
    for x in [-0.69,0.69]:
        rod("Door latch",(x,-3.22,0.75),(x,-3.22,2.74),0.033,metal)
        rod("Tow bar",(x,3.1,0.6),(0,4.12,0.50),0.055,metal)
    label("Team roof lettering","HMT   /   42",(0,0,3.113),0.83,teal,(0,0,math.pi/2))
    export("track/team_trailer.glb")

def spectator_bank():
    fresh()
    teal,cream,red,glass,metal,wood,zinc=palette()
    for tier in range(3):
        y,height=tier*0.76,0.30+tier*0.43
        box("Terrace",(0,y,height*0.5),(7.0,0.77,height),teal,0.04)
        box("Timber seat",(0,y,height+0.04),(7.03,0.67,0.09),wood,0.025)
        for seat in range(6):
            if (seat+tier*2)%5==0:
                continue
            x=-2.7+seat*1.08
            coat=[cream,red,teal,zinc][(seat+2*tier)%4]
            skin=[mat("FaceA","bc8f6d"),mat("FaceB","996e53"),mat("FaceC","ddad82")][(seat+tier)%3]
            for side in [-1,1]:
                rod("Trouser",(x+side*0.09,y-0.26,height-0.02),(x+side*0.09,y-0.28,height-0.23),0.061,glass)
            ball("Jacket",(x,y-0.10,height+0.34),(0.235,0.165,0.32),coat,2)
            ball("Head",(x,y-0.10,height+0.73),(0.143,0.136,0.174),skin,2)
            ball("Cap",(x,y-0.12,height+0.84),(0.148,0.15,0.079),[glass,wood,red][seat%3],2)
    for x in [-3.51,3.51]:
        rod("Rear guard",(x,1.88,0),(x,1.88,2.16),0.045,metal)
    rod("Rail",(-3.51,1.88,2.12),(3.51,1.88,2.12),0.049,metal)
    export("track/terrace.glb")

if __name__ == '__main__':
    spectator_bank()
    paddock_trailer()

    trackside()
    pavilion("RACE CONTROL",19,5,2.1,"506869")
    pavilion("CLUBHOUSE",13,9,2.2,"915d49")
    pavilion("SCRUTINEERING",13,6,1.7,"717c72")
    tree(False)
    tree(True)
    canopy()
    van()
    gantry()
