"""Build the Album keepsake in Blender 5.2. Run with blender -b -t 6 -P miniature.py."""
from pathlib import Path
import math as m
import random as r
import bpy
import bmesh
from mathutils import Vector, Matrix

out = Path(__file__).parent
out.mkdir(parents=True, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
r.seed(51)
pi = m.pi

def glaze(label, value, rough=.42, metal=0):
    mat=bpy.data.materials.new(label)
    mat.use_nodes=True
    p=mat.node_tree.nodes.get('Principled BSDF')
    rgb=tuple((int(value[i:i+2],16)/255.)**2.2 for i in (0,2,4))+(1,)
    p.inputs['Base Color'].default_value=rgb
    p.inputs['Roughness'].default_value=rough
    p.inputs['Metallic'].default_value=metal
    mat.diffuse_color=rgb
    return mat

cream=glaze('Ivory','fff2ce')
rose=glaze('Rose','f78678')
cantaloupe=glaze('Nectarine','ffbc5a')
blue=glaze('Cornflower','7098df')
mint=glaze('Pistachio','83ceb0')
foam=glaze('Foam','f6ffff')
roof=glaze('Terracotta','ec542b')
verm=glaze('Tram','da3022',.24)
jade=glaze('Patina','159d91',.27)
green=glaze('Trees','2e9977')
lime=glaze('Chartreuse','bada53')
slate=glaze('Slate','28335a')
ink=glaze('Midnight','22203b')
sea=glaze('Vltava','39c3e6',.18)
sand=glaze('Sandstone','e9a978')
honey=glaze('Gilt','ffba28',.28,.32)
lake=glaze('Pedestal','416bcc',.27)
# Group geometry by material for inexpensive turntable rendering on phones.
groups={}
def deposit(bm,mat,loc,rot=(0,0,0),size=(1,1,1),bevel=0,smooth=False):
    from mathutils import Euler
    bmesh.ops.transform(bm,verts=bm.verts[:],matrix=Matrix.Diagonal(Vector((*size,1))))
    if bevel:
        bmesh.ops.bevel(bm,geom=bm.edges[:],offset=bevel,segments=3,affect='EDGES',clamp_overlap=True)
    bmesh.ops.transform(bm,verts=bm.verts[:],matrix=Matrix.Translation(Vector(loc))@Euler(rot).to_matrix().to_4x4())
    verts,faces,flags=groups.setdefault(mat,([],[],[]))
    bm.verts.index_update()
    n=len(verts)
    verts.extend([tuple(v.co) for v in bm.verts])
    for f in bm.faces:
        faces.append([n+v.index for v in f.verts])
        flags.append(smooth or (bool(bevel) and max(map(abs,f.normal))<.992))
    bm.free()

def box(loc,size,mat,b=.025,rot=(0,0,0)):
    bm=bmesh.new()
    bmesh.ops.create_cube(bm,size=1)
    deposit(bm,mat,loc,rot,size,b)

def ball(loc,size,mat):
    bm=bmesh.new()
    bmesh.ops.create_uvsphere(bm,u_segments=20,v_segments=12,radius=1)
    if type(size) in (float,int):size=(size,)*3
    deposit(bm,mat,loc,size=size,smooth=True)

def cone(loc,base,top,h,mat,n=24,b=.0,rot=(0,0,0)):
    bm=bmesh.new()
    bmesh.ops.create_cone(bm,cap_ends=True,segments=n,radius1=base,radius2=top,depth=h)
    deposit(bm,mat,loc,rot,bevel=b)

def rod(loc,radius,h,mat,n=16,b=.0):
    cone(loc,radius,radius,h,mat,n,b)

def wall(outline,y,depth,mat,b=.02):
    bm=bmesh.new()
    a=[[bm.verts.new((x,y+offset,z)) for x,z in outline] for offset in (-depth/2,depth/2)]
    bm.faces.new(a[0])
    bm.faces.new(a[1][::-1])
    for i in range(len(outline)):
        bm.faces.new((a[0][i-1],a[0][i],a[1][i],a[1][i-1]))
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:])
    deposit(bm,mat,(0,0,0),bevel=b)

def clock(x,y,z):
    for radius,dy,mat in [(.25,0,honey),(.203,-.03,cream)]:
        cone((x,y+dy,z),radius,radius,.06,mat,32,.012,(pi/2,0,0))
    for angle in (.92,-.42):
        box((x+.056*m.sin(angle),y-.079,z+.056*m.cos(angle)),(.036,.024,.153),ink,.01,(0,angle,0))

def tree(x,y,z,h=1):
    rod((x,y,z+.22*h),.047,.4*h,ink)
    ball((x,y,z+.59*h),(.24*h,.235*h,.422*h),r.choice([lime,green,jade]))

def tower(x,y,z,w,h,top=slate):
    box((x,y,z+h/2),(w,w,h),cream,.042)
    box((x,y,z+h-.35),(w+.07,w+.07,.105),sand)
    box((x,y,z+h),(w+.12,w+.12,.105),top)
    for dx in [-.16,.16]:
        for side in (-1,1):
            box((x+dx*w,y+side*w/2,z+h-.16),(.108,.036,.235),ink,.018)
        box((x+w/2,y+dx*w,z+h-.16),(.036,.10,.235),ink,.015)
    cone((x,y,z+h+.57),w*.74,.024,1.14,top,4,.02,(0,0,pi/4))
    ball((x,y,z+h+1.175),.068,honey)
    for dx in [-1,1]:
        for dy in [-1,1]:
            xx=x+dx*w*.44; yy=y+dy*w*.44
            rod((xx,yy,z+h+.117),.085,.25,top,8)
            cone((xx,yy,z+h+.412),.108,.008,.38,top,8)
            ball((xx,yy,z+h+.613),.034,honey)

def house(x,y,w,d,h,mat):
    z=.26
    box((x,y,z+h/2),(w,d,h),mat,.04)
    wall([(x-w*.56,z+h-.01),(x+w*.56,z+h-.01),(x,z+h+w*.52)],y,d+.1,roof,.034)
    box((x,y,z+h-.06),(w+.05,d+.06,.096),cream,.02)
    box((x-.22*w,y+.2*d,z+h+w*.33),(.12,.15,.41),sand,.02)
    for side in (-1,1):
        for row in range(max(1,round(h/.43))):
            for col in [-1,1]:
                xx=x+col*w*.228
                zz=z+h-.27-.414*row
                if zz<.35:continue
                box((xx,y+side*d/2,zz),(.146,.047,.208),slate,.019)
                box((xx,y+side*d/2,zz-.111),(.193,.071,.044),cream,.009)
        for yi in [-.25,.25]:
            box((x+side*w/2,y+d*yi,z+h-.28),(.042,.132,.215),slate,.014)

import os
butter=glaze('TramYellow','ffbf09')
sienna=glaze('Clay','d45020')
paper=glaze('Ceramic','fff2d6')
quay=glaze('Dock','f7bb8d')
petrol=glaze('DeepSea','017e94')
water=glaze('Water','22c6c8',.22)
sandstone=glaze('Stone','ffe0aa')
cobalt=glaze('Tile','2f5fc0')
cherry=glaze('Red','e64129')
mask = int(os.getenv("MASK","7"))
name="Lisboa" + str(mask)
def line(a,b,width,mat):
    v=Vector(b)-Vector(a)
    cone(tuple((Vector(b)+Vector(a))*.5),width,width,v.length,mat,10,0,v.to_track_quat('Z','Y').to_euler())
rod((0,0,-.335),3.29,.34,petrol,96,.093)
rod((0,0,-.181),3.295,.066,honey,96,.02)
rod((0,0,-.068),3.255,.217,water,96,.05)
for i in range(52):
    x=r.uniform(-3.1,3.1);y=r.uniform(-3.1,2.4)
    if x*x+y*y<9.36:box((x,y,.046),(r.uniform(.12,.34),.043,.031),foam,.014)
for x,y,rad in [(.22,.91,2.24),(1.72,.35,1.31),(-1.37,.8,1.27),(-2.01,-.21,.87)]:
    rod((x,y,.151),rad,.296,quay,72,.032)
    rod((x,y,.315),rad+.01,.065,paper,72,.016)
# Suspension bridge
for X in [-1.76,1.52]:
    z=3.12
    for Y in [1.71,2.1]:
        box((X,Y,1.71),(.138,.138,3.32),cherry,.025)
        box((X,Y,3.36),(.154,.15,.07),cream,.016)
    for Z in [1.6,2.15,2.76,3.2]:
        box((X,1.905,Z),(.123,.48,.12),cherry)
    box((X,1.905,.47),(.35,.76,.35),cream,.06)
box((0,1.9,1.39),(4.55,.59,.19),cherry,.046)
for Y in (1.71,2.1):
    for i in range(20):
        def wire(i):
            return (-1.76+i*3.28/20,Y,2.11+1.17*((i-10)/10)**2)
        line(wire(i),wire(i+1),.033,cherry)
        if i%2==0:line(wire(i),(wire(i)[0],Y,1.45),.013,cherry)
    line((-1.76,Y,3.28),(-2.62,Y,1.18),.037,cherry)
    line((1.52,Y,3.28),(2.39,Y,1.21),.037,cherry)
# Hill, Pombaline facades, alternating tiled roofs
def block(x,y,w,d,h,mat,levels,tile=False):
    z=.343
    box((x,y,z+h*.5),(w,d,h),mat,.033)
    box((x,y,z+h-.02),(w+.07,d+.06,.106),paper,.022)
    cone((x,y,z+h+.162),w*.793,w*.31,.33,sienna,4,.02,(0,0,pi/4))
    box((x+w*.21,y+.11,z+h+.31),(.133,.157,.37),paper,.024)
    box((x+w*.21,y+.11,z+h+.50),(.168,.181,.076),roof,.014)
    if tile:
        for i in range(6):
            for j in range(12):
                box((x+(i-2.5)*.136,y-d*.5,z+h-.16-j*.135),(.085,.021,.085),cobalt,.009,(0,pi/4,0))
    for k in range(levels):
        zz=z+h-.32-.47*k
        for sign in (-1,1):
            X=x+sign*w*.21
            Y=y-d/2-.022
            box((X,Y,zz),(.181,.059,.298),paper,.021)
            box((X,Y-.018,zz),(.13,.069,.235),ink,.017)
            box((X,Y-.063,zz-.134),(.228,.116,.048),cream,.012)
            box((x+w*.5,y+sign*d*.193,zz),(.04,.152,.236),slate,.015)
            if k%2==1:
                for dx in [-.081,-.027,.027,.081]:
                    box((X+dx,Y-.113,zz-.082),(.012,.012,.124),ink,.003)
                box((X,Y-.113,zz-.025),(.212,.022,.021),ink,.005)
for a in [(-1.26,.98,.79,.80,1.47,rose,3),(-.42,.97,.86,.84,1.92,honey,4),(.45,.97,.78,.80,1.61,cream,3),(1.28,.97,.84,.86,1.97,mint,4),(2.07,.815,.72,.74,1.21,blue,2),
    (-1.51,.028,.75,.73,.96,cantaloupe,2),(-.714,-.046,.82,.83,1.32,mint,2),(.091,-.083,.785,.75,1.06,rose,2),(.97,-.06,.9,.88,1.79,foam,3,True),(1.858,-.058,.83,.83,1.31,butter,2)]:
    block(*a)
for x,y,z in [(2.61,-.3,.32),(2.36,.41,.32),(-1.94,.533,.32),(-2.266,.15,.32),(-2.39,.81,.32),(-.97,1.36,.32),(1.76,-.81,.32)]:
    tree(x,y,z,1.04)
for i in range(3):
    x=1.98+i*.205;y=-.52
    box((x,y,.656),(.19,.62,.125),verm if i%2 else cream,.019,(-.22,0,0))
    cone((x,y-.295,.574),.092,.092,.225,verm if i%2 else cream,16,.012,(pi/2,0,0))
# Promenade and track
box((.06,-.917,.204),(4.18,.877,.312),quay,.071)
box((.06,-.917,.367),(4.237,.916,.105),paper,.046)
for y in [-.824,-1.22]:box((.06,y,.427),(3.973,.038,.027),slate,.012)
for x in [-1.44,1.62]:
    rod((x,-.668,.908),.036,1.03,ink)
    ball((x,-.668,1.46),.13,cream)
    cone((x,-.668,1.585),.132,.033,.08,ink,16,.015)
for x in [-1.75,-.995,-.23,.54,1.27,1.95]:
    rod((x,-1.366,.274),.068,.43,petrol,16,.018)
    rod((x,-1.366,.48),.075,.079,honey,16,.012)
# Tram
if mask&1:
    x=.20;y=-1.047
    for i in (-1,1):
        cone((x+i*.49,y,.552),.123,.123,.532,ink,22,.013,(pi/2,0,0))
    box((x,y,.917),(1.69,.67,.736),butter,.13)
    box((x,y,.615),(1.694,.68,.094),slate,.046)
    box((x,y,1.065),(1.69,.687,.371),cream,.098)
    for j in range(-2,3):
        for side in (-1,1):
            box((x+j*.297,y+side*.342,1.073),(.237,.032,.272),ink,.03)
    for side in (-1,1):
        box((x+side*.843,y,1.07),(.032,.42,.245),slate,.021)
        ball((x+side*.85,y,.766),.074,cream)
    box((x,y,1.288),(1.79,.738,.127),foam,.061)
    box((x,y,1.357),(1.21,.429,.073),slate,.032)
    for side in (-1,1):
        line((x,y,1.39),(x+.199*side,y,1.568),.018,ink)
        line((x,y,1.75),(x+.199*side,y,1.568),.018,ink)
    box((x,y,1.751),(.32,.08,.028),ink,.012)
# Belém tower
if mask&2:
    x=-2.094;y=-1.053
    box((x,y,.247),(1.283,1.244,.46),sandstone,.168)
    box((x,y,.483),(1.325,1.26,.112),cream,.044)
    box((x,y,.986),(.848,.831,1.73),sandstone,.037)
    for zz in [1.14,1.73,2.148]:
        box((x,y,zz),(.984,.97,.107),cream,.023)
    box((x,y,1.927),(.883,.878,.416),sandstone,.022)
    for j in [-1,0,1]:
        for zz in [.82,1.442,1.941]:
            for loc,size in [((x+j*.237,y-.441,zz),(.127,.055,.207)),((x+.441,y+j*.237,zz),(.055,.127,.207))]:
                box(loc,size,slate,.033)
        for side in [-1,1]:
            box((x+.33*j,y+side*.427,2.25),(.155,.121,.21),cream,.015)
            box((x+side*.427,y+.33*j,2.25),(.121,.155,.21),cream,.015)
    for side in [-1,1]:
        for sign in [-1,1]:
            for w,z,rad in [(.481,2.043,.125),(.538,.62,.148)]:
                X=x+w*side; Y=y+w*sign
                rod((X,Y,z),rad,.424,cream)
                ball((X,Y,z+.203),(rad,rad,.156),sandstone)
                rod((X,Y,z+.38),.025,.131,honey)
    rod((x,y,2.55),.026,.755,ink)
    box((x+.174,y,2.759),(.362,.054,.21),cherry,.016)
    box((x+.058,y,2.76),(.127,.071,.211),jade,.017)
# Sailing the Tagus
if mask&4:
    x=1.036;y=-2.28
    ball((x,y,.149),(.788,.237,.153),cherry)
    ball((x,y,.249),(.68,.178,.085),cream)
    rod((x,y,.861),.028,1.263,slate)
    wall([(x+.046,.342),(x+.659,.342),(x+.061,1.45)],y,.076,paper,.026)
    wall([(x-.616,.358),(x-.049,.358),(x-.051,1.249)],y,.068,honey,.025)
    wall([(x-.038,1.441),(x-.307,1.559),(x-.038,1.618)],y,.045,cherry,.018)
    for side in [-1,1]:
        for j in range(3):box((x-.455-j*.265,y+side*(.29+j*.063),.059),(.186,.037,.018),foam,.006,(0,0,-side*.19))
# Mandarin sun, white clouds and gulls
ball((1.77,1.826,3.094),.579,butter)
for x,y,z,sc in [(-2.346,.29,2.86,1),(.67,1.81,3.14,.69),(2.21,.59,2.88,.75)]:
    for dx,dz,radius in [(-.29,0,.197),(-.083,.078,.279),(.21,.036,.201),(.369,-.023,.139)]:
        ball((x+dx*sc,y,z+dz*sc),(radius*sc,.165*sc,radius*sc),foam)
for x,y,z in [(-.95,.49,3.309),(-.41,.655,3.091)]:
    for i in [-1,1]:
        line((x,y,z),(x+i*.14,y,z+.073),.027,foam)
        line((x+i*.14,y,z+.073),(x+i*.245,y,z+.047),.021,foam)
for mat,(verts,faces,flags) in groups.items():
    mesh=bpy.data.meshes.new(mat.name)
    mesh.from_pydata(verts,[],faces)
    mesh.materials.append(mat)
    mesh.polygons.foreach_set('use_smooth',flags)
    mesh.update()
    obj=bpy.data.objects.new(mat.name,mesh)
    scene.collection.objects.link(obj)
    obj.select_set(True)
if mask == 7: bpy.ops.wm.usd_export(filepath=str(out/f'{name}.usdz'),selected_objects_only=True,export_materials=True)
def aim(obj,target):
    obj.rotation_euler=(Vector(target)-obj.location).to_track_quat('-Z','Y').to_euler()
def light(loc,power,size,tint):
    bpy.ops.object.light_add(type='AREA',location=loc)
    ob=bpy.context.object
    ob.data.energy=power
    ob.data.color=tint
    ob.data.shape='DISK'
    ob.data.size=size
    aim(ob,(0,0,1))
light((-4,-5,9),1190,5,(1,.86,.722))
light((4,-3,6),645,5,(.681,.837,1))
light((1,5,6),980,4,(1,.844,.672))
scene.world=bpy.data.worlds.new("Sky")
scene.world.color=(.395,.475,.60)
bpy.ops.object.camera_add(location=(3.85,-13.5,7.35))
camera=bpy.context.object
camera.data.type='ORTHO'
camera.data.ortho_scale=7.43
aim(camera,(0,0,1.24))
scene.camera=camera
scene.render.engine='CYCLES'
scene.cycles.samples=6
scene.cycles.max_bounces=4
scene.cycles.use_denoising=True
scene.render.resolution_x=960
scene.render.resolution_y=838
scene.render.resolution_percentage=100
scene.render.film_transparent=True
scene.render.image_settings.file_format='PNG'
scene.render.filepath=str(out/f'{name}.png')
scene.view_settings.view_transform='AgX'
scene.view_settings.look='AgX - Medium High Contrast'
if mask == 7: bpy.ops.wm.save_as_mainfile(filepath=str(out/f'{name}.blend'),compress=True)
bpy.ops.render.render(write_still=True)
