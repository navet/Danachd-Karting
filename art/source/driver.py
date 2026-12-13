"""HMT Bambino driver. Blender coordinates in metres, +Y forward, +Z up."""
import math
import bpy
from mathutils import Quaternion, Vector
from mesh_tools import ball, box, join, label, mat, mesh, rod

NAVY = mat("Nomex navy", "173452", 0, 0.83)
PANEL = mat("Ribbed stretch panel", "101f36", 0, 0.86)
FLAME = mat("Tangerine twill", "ff671e", 0, 0.67)
WHITE = mat("Suit piping", "fff6df", 0, 0.61)
SHELL = mat("Pearl helmet", "fff6e4", 0.12, 0.25)
ORANGE = mat("Helmet lacquer", "ff6112", 0.15, 0.26)
BLUE = mat("Marine lacquer", "0b2945", 0.21, 0.25)
TRIM = mat("Visor seal", "101822", 0, 0.58)
STEEL = mat("Titanium fastener", "99b1bc", 0.58, 0.32)
SHOULDER = Vector((0.181, -0.166, 0.644))


def skin(name, rows, materials, closed=True, smooth=True):
    """Cross sections run clockwise from the front, bottom row first."""
    n = len(rows[0])
    span = n if closed else n - 1
    faces = []
    for i in range(len(rows)-1):
        for j in range(span):
            a, b = i*n+j, i*n+(j+1)%n
            faces.append((a, a+n, b+n, b))
    if closed:
        faces.extend([tuple(range(n)), tuple(reversed(range(len(rows)*n-n, len(rows)*n)))])
    obj = mesh(name, [point for row in rows for point in row], faces, materials[0])
    for m in dict.fromkeys(materials[1:]):
        if m != materials[0]:
            obj.data.materials.append(m)
    for face in obj.data.polygons:
        band = face.index // span
        if band < len(rows)-1:
            face.use_smooth = smooth
            face.material_index = obj.data.materials.find(materials[band % len(materials)].name)
    return obj


def loft(name, stations, materials, count=16):
    # Height, half-width, depth radius and longitudinal centre.
    angles = [i*math.tau/count for i in range(count)]
    return skin(name, [[(w*math.sin(a), y+d*math.cos(a), z) for a in angles]
                       for z, w, d, y in stations], materials)


def pad(name, center, radii, fabric):
    part = ball(name, center, radii, fabric)
    for face in part.data.polygons:
        face.use_smooth = True
    return part


def build_suit():
    # The cinched waist, forward shoulder line and collar follow the seat angle.
    loft("Racing overall", [
        (.329,.167,.117,-.201), (.405,.192,.135,-.208),
        (.437,.174,.124,-.210), (.446,.175,.125,-.210),
        (.476,.173,.126,-.207), (.485,.173,.125,-.204),
        (.568,.187,.123,-.187), (.619,.202,.122,-.175),
        (.646,.207,.116,-.168), (.658,.201,.113,-.168),
        (.689,.168,.097,-.166), (.709,.098,.084,-.165)
    ], [NAVY, NAVY, FLAME, PANEL, FLAME, NAVY, NAVY, NAVY, WHITE, FLAME, FLAME], 24)
    loft("Padded collar", [(.683,.12,.095,-.166), (.700,.137,.111,-.164),
                           (.714,.132,.11,-.163), (.739,.102,.084,-.158)],
         [PANEL, WHITE, PANEL], 24)
    for start,end in [((0,-.078,.485),(0,-.062,.568)), ((0,-.062,.568),(0,-.051,.644))]:
        rod("Zip tape", start, end, .005, PANEL, 6)
    box("Zip pull", (0,-.048,.624), (.010,.008,.024), STEEL, .003)
    badge = label("Team chest", "HMT", (.087,-.064,.592), .044, WHITE,
                  (math.pi/2, 0, math.pi-.30))
    badge.rotation_euler.rotate_axis("X", -.15)
    for s in (-1, 1):
        hip = Vector((s*.102,-.159,.366))
        knee = Vector((s*.177,.106,.390))
        ankle = Vector((s*.163,.355,.252))
        leg = rod("Thigh", hip, knee, .091, NAVY, 32, .072)
        leg.data.materials.append(FLAME)
        leg.data.materials.append(WHITE)
        # Keep the side panels flush with the fabric, right into the knee.
        for poly in leg.data.polygons:
            if len(poly.vertices) != 4:
                continue
            poly.use_smooth = True
            normal = leg.rotation_euler.to_matrix() @ poly.normal
            angle = math.atan2(normal.z, s*normal.x)
            if .08 < angle < .67:
                poly.material_index = 1 if angle < .475 else 2
        pad("Knee", knee, (.078,.080,.078), PANEL)
        rod("Calf", knee, ankle, .070, NAVY, 16, .049)
        pad("Shoe", (s*.162,.405,.249), (.066,.115,.056), PANEL)
        rod("Boot collar", ankle, ankle+(knee-ankle)*.19, .056, FLAME, 14, .060)
        rod("Boot trim", ankle+(knee-ankle)*.18, ankle+(knee-ankle)*.21, .061, WHITE, 14)


# The crown is an ellipsoid. The jaw tapers sideways but projects forward,
# with a rolled lip below the chin and a higher cut-out at the neck.
RX, RY, RZ = .183, .205, .187
JAW = [(-.179,.138,.167,.040), (-.170,.151,.178,.039),
       (-.153,.154,.184,.038), (-.146,.161,.189,.037),
       (-.123,.169,.194,.034), (-.080,.178,.202,.019),
       (-.045,.181,.204,.007), (0,RX,RY,0)]


def shell_point(angle, z, extra=0):
    if z >= 0:
        scale = math.sqrt(max(0, 1-(z/RZ)**2))
        xrad, yrad, shift = RX*scale, RY*scale, 0
    else:
        for low, high in zip(JAW, JAW[1:]):
            if z <= high[0]:
                f = (z-low[0])/(high[0]-low[0])
                xrad, yrad, shift = [a+(b-a)*f for a,b in zip(low[1:],high[1:])]
                break
    return (math.sin(angle)*(xrad+extra), shift+math.cos(angle)*(yrad+extra), z)


def band(name, angles, heights, materials, extra):
    rows = [[shell_point(a, fn(a), extra) for a in angles] for fn in heights]
    return skin(name, rows, materials, closed=False)


def build_helmet():
    before = set(bpy.context.scene.objects)
    angles = [i*math.tau/64 for i in range(64)]
    levels = [j[0] for j in JAW] + [RZ*math.sin(math.radians(a)) for a in range(6,91,6)]
    skin("Helmet moulding", [[shell_point(a,z) for a in angles] for z in levels],
         [TRIM, TRIM, ORANGE, BLUE] + [SHELL]*(len(levels)-5))
    # Parallel stripes run over the crown at constant width, including the rear.
    widths = [-.053,-.045,-.009,.009,.045,.053]
    crown = []
    for i in range(33):
        a = math.radians(25 + 118*i/32)
        row = []
        for x in widths:
            f = math.sqrt(1-(x/RX)**2)
            row.append((x, (RY+.002)*f*math.cos(a), (RZ+.002)*f*math.sin(a)))
        crown.append(row)
    skin("Crown stripes", list(zip(*[row[::-1] for row in crown])),
         [BLUE, ORANGE, SHELL, ORANGE, BLUE], closed=False)
    for s in (-1,1):
        arc = [s*math.radians(24+156*i/32) for i in range(33)]
        if s < 0:
            arc.reverse()
        def sweep(a):
            return -.113 + .167*math.sin((abs(a)-.419)*.577)**2
        def width(a):
            return min(1, (abs(a)-.418)*1.3)
        band("Swept team stripe", arc, [
            lambda a: sweep(a)-.027*width(a), lambda a: sweep(a),
            lambda a: sweep(a)+.008*width(a), lambda a: sweep(a)+.047*width(a)
        ], [BLUE, SHELL, ORANGE], .0025)
    label("Helmet number", "42", (0,-.206,-.012), .074, BLUE, (math.pi/2+.12,0,0))
    # Visor ends round off ahead of the hinge, leaving room for the chin bar.
    def shield(name, span, steps, materials, extra):
        arc = [math.radians(span*(i/20-1)) for i in range(41)]
        def height(a, t):
            edge = abs(math.degrees(a)/span)
            return .009 + .012*edge**2 + t*(1-.26*edge**2-.44*edge**12)
        band(name, arc, [lambda a, t=t: height(a,t) for t in steps], materials, extra)
    shield("Rubber gasket", 86, [-.078,-.038,0,.038,.074], [TRIM], .005)
    glass = mat("Midnight mirrored visor", "102138", .35, .19)
    horizon = mat("Cobalt iridium", "193c63", .33, .19)
    sky = mat("Sky blue iridium", "256595", .31, .20)
    glint = mat("Visor highlight", "88cdde", .36, .18)
    shield("Iridium visor", 82, [-.067,-.032,-.003,.021,.033,.040,.062],
           [glass, glass, horizon, sky, glint, BLUE], .009)
    for s in (-1, 1):
        rod("Hinge", (s*.181,.023,.019), (s*.194,.023,.019), .028, TRIM, 20)
        rod("Pivot ring", (s*.194,.023,.019), (s*.197,.023,.019), .019, STEEL, 16)
        rod("Pivot bolt", (s*.197,.023,.019), (s*.199,.023,.019), .010, BLUE, 6)
        for j in range(3):
            vent = box("Chin vent", (s*(.018+j*.017),.226-j*.004,-.105), (.010,.009,.027), TRIM, .003)
            vent.rotation_euler = (-.18, -s*.21, -s*.18)
    helmet = join(list(set(bpy.context.scene.objects)-before), "Helmet")
    helmet.location = (0,-.155,.891)
    return helmet


def sleeve(upper, length):
    # Round the joint ends so the cuffs overlap throughout the steering arc.
    h = length*.5
    if upper:
        return loft("UpperSleeve", [
            (-h-.062,.014,.014,0), (-h-.047,.050,.050,0),
            (-h-.018,.073,.073,0), (-h+.018,.077,.077,0),
            (-h+.035,.075,.075,0), (-h+.044,.074,.074,0),
            (-h+.055,.072,.072,0), (.035,.063,.063,0),
            (.060,.060,.060,0), (h,.058,.058,0),
            (h+.036,.046,.046,0), (h+.054,.016,.016,0)
        ], [FLAME, FLAME, FLAME, FLAME, WHITE, NAVY, NAVY, NAVY, PANEL, PANEL, PANEL])
    return loft("Forearm", [
        (-h,.057,.057,0), (-h+.028,.061,.061,0),
        (-h+.055,.061,.061,0), (-.008,.053,.053,0),
        (.002,.054,.054,0), (.013,.055,.055,0),
        (.023,.055,.055,0), (.053,.049,.049,0),
        (.063,.049,.049,0), (h,.039,.039,0)
    ], [PANEL, NAVY, NAVY, WHITE, FLAME, TRIM, FLAME, WHITE, PANEL])


def glove(s):
    # In wheel space the fingers curl around the outside of the rim.
    before = set(bpy.context.scene.objects)
    pad("Palm", (s*.007,-.014,.000), (.047,.046,.054), PANEL)
    pad("Gauntlet", (s*.028,-.014,.006), (.029,.043,.051), FLAME)
    for i in range(4):
        z = (i-1.5)*.022
        pad("Finger", (s*.012,.021,z), (.038,.022,.015), PANEL)
        pad("Finger guard", (s*.034,.015,z), (.018,.021,.012), WHITE if i==3 else FLAME)
    pad("Thumb", (-s*.024,-.009,.021), (.021,.029,.028), FLAME)
    return join(list(set(bpy.context.scene.objects)-before), "Glove")


def fit_segment(obj, a, b):
    obj.location = (a+b)*.5
    obj.rotation_quaternion = Vector((0,0,1)).rotation_difference((b-a).normalized())


def build_driver(steering, hub, axis):
    helmet = build_helmet()
    steering.rotation_mode = 'QUATERNION'
    upper_length, lower_length = .214, .211
    arms = []
    for s in (-1,1):
        shoulder = Vector((s*SHOULDER.x, SHOULDER.y, SHOULDER.z))
        upper, lower = sleeve(True, upper_length), sleeve(False, lower_length)
        hand = glove(s)
        for part in (upper, lower, hand):
            part.rotation_mode = 'QUATERNION'
        arms.append((s, shoulder, upper, lower, hand))

    # Sample both arms at every frame so the bent elbows follow the circular
    # hand path between full lock and centre as well as at the extremes.
    for frame in range(1,26):
        turn = (13-frame)/12
        rot = Quaternion(axis, turn*.92)
        steering.rotation_quaternion = rot
        steering.keyframe_insert(data_path="rotation_quaternion", frame=frame)
        helmet.rotation_euler = (-.052, turn*.064, turn*.235)
        helmet.keyframe_insert(data_path="rotation_euler", frame=frame)
        for s, shoulder, upper, lower, hand in arms:
            hand.location = hub+rot@Vector((s*.143,0,0))
            hand.rotation_quaternion = rot@Quaternion((1,0,0), -.66)
            reach = hand.location-shoulder
            assert reach.length < upper_length+lower_length
            unit = reach.normalized()
            bend = Vector((s*.77,-.12,-.68))
            bend = (bend-unit*bend.dot(unit)).normalized()
            along = (upper_length**2-lower_length**2+reach.length_squared)/(2*reach.length)
            elbow = shoulder+along*unit+math.sqrt(upper_length**2-along**2)*bend
            fit_segment(upper, shoulder, elbow)
            fit_segment(lower, elbow, hand.location)
            for part in (upper, lower, hand):
                part.keyframe_insert(data_path="location", frame=frame)
                part.keyframe_insert(data_path="rotation_quaternion", frame=frame)
