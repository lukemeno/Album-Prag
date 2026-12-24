"""Build the Album keepsake in Blender 5.2. Run with blender -b -t 6 -P miniature.py."""
from pathlib import Path
import math as m
import random as r
import bpy
import bmesh
from mathutils import Vector, Matrix

out = Path('/tmp/atlas3d')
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

def prague():
    # Porcelain base with double brass rim and a raised embankment.
    rod((0,0,-.35),3.29,.34,lake,96,.093)
    rod((0,0,-.188),3.295,.063,honey,96,.02)
    rod((0,0,-.077),3.255,.208,sea,96,.045)
    for i in range(24):
        x=r.uniform(-2.87,2.87); y=r.uniform(-2.88,-.08)
        if x*x+y*y<9.13:box((x,y,.04),(r.uniform(.1,.34),.043,.025),foam,.012)
    rod((0,1.39,.12),1.79,.253,sand,72,.047)
    for x in (-1.84,1.84):
        rod((x,.92,.138),1.065,.271,sand,52,.042)
    # Týn Church, with two fretted roofs, clock, and a stepped gable.
    for x in (-.98,-.10):
        tower(x,1.08,.24,.68,2.29)
        clock(x,.718,1.829)
    box((-.54,1.54,1.08),(1.54,1.21,1.68),cream)
    wall([(-1.32,1.89),(.24,1.89),(-.54,2.66)],1.61,1.24,slate,.025)
    # Copper dome.
    rod((1.22,1.63,.93),.628,1.43,cream,14,.04)
    rod((1.22,1.63,1.65),.696,.119,jade,20,.021)
    ball((1.22,1.63,1.65),(.64,.64,.677),jade)
    rod((1.22,1.63,2.355),.133,.34,cream,12)
    ball((1.22,1.63,2.51),(.167,.167,.155),jade)
    rod((1.22,1.63,2.724),.027,.276,honey)
    ball((1.22,1.63,2.85),.054,honey)
    for i in range(12):
        a=2*pi*i/12
        box((1.22+.62*m.sin(a),1.63-.62*m.cos(a),1.34),(.115,.05,.256),slate,.015,(0,0,a))
    for args in [(-2.21,.97,.72,.68,1.19,mint),(-1.627,.505,.61,.64,.84,cantaloupe),
                 (-.975,.291,.636,.66,1.131,rose),(-.284,.131,.684,.66,.85,cantaloupe),
                 (.477,.209,.781,.733,1.29,cream),(1.27,.438,.741,.692,1.01,rose),
                 (1.986,.477,.68,.634,1.43,cantaloupe),(2.47,.943,.52,.62,.96,mint),
                 (.33,2.257,.61,.59,1.04,blue),(-.663,2.342,.74,.592,1.233,rose)]:house(*args)
    for x,y in [(-2.56,.35),(-1.71,1.48),(-1.29,2.03),(.4,1.32),(1.87,1.39),(2.62,.26),(1.67,-.05),(-1.83,-.06),(.02,2.758)]:
        tree(x,y,.23,r.uniform(.81,1.39))
    # Three physical arches. The gaps go all the way through the masonry.
    outline=[(-2.83,.9),(-2.83,.0)]
    for center in (-1.82,0,1.82):
        outline+= [(center-.746,0)]
        for i in range(17):
            angle=i*pi/16
            outline.append((center-.746*m.cos(angle),.108+.617*m.sin(angle)))
        outline.append((center+.746,0))
    outline.extend([(2.83,.0),(2.83,.9)])
    wall(outline,-1.286,.6,sand,.018)
    box((0,-1.286,.918),(5.72,.736,.117),cream,.03)
    for x in [-2.68,-.91,.91,2.68]:
        rod((x,-1.446,.39),.231,.811,sand,16,.037)
        for y in [-1.589,-.974]:
            box((x,y,1.035),(.154,.15,.185),sand,.019)
            rod((x,y,1.279),.029,.37,ink)
            ball((x,y,1.475),.09,honey)
    # Red streetcar with glazed windows and a diamond pantograph.
    xx=.246
    box((xx,-1.282,1.313),(1.51,.553,.581),verm,.093)
    box((xx,-1.282,1.429),(1.51,.562,.265),cream,.035)
    box((xx,-1.282,1.602),(1.478,.585,.093),foam,.041)
    for i in range(-2,3):
        for y in (-1.567,-.997):box((xx+.279*i,y,1.448),(.22,.025,.202),slate,.012)
    for x in (-.515,1.007):
        box((x,-1.282,1.439),(.03,.392,.21),slate,.012)
        ball((x,-1.282,1.19),.061,honey)
    for x in [-.214,.671]:
        cone((x,-1.282,1.064),.124,.124,.498,ink,20,.019,(pi/2,0,0))
    for s in (-1,1):
        for t in (1,-1):
            box((xx+s*.102,-1.282,1.782+t*.066),(.254,.032,.029),slate,.008,(0,s*t*.59,0))
    # A little sailing boat and its mast.
    ball((-.53,-2.337,.119),(.541,.177,.123),verm)
    rod((-.53,-2.337,.542),.022,.819,cream)
    wall([(-.5,.268),(-.12,.268),(-.50,.932)],-2.337,.041,foam,.014)
    wall([(-.899,.277),(-.561,.277),(-.561,.77)],-2.337,.04,honey,.012)
    # Striped hot air balloon.
    x,y,z=2.236,.541,3.257
    for i in range(12):
        a=i*2*pi/12
        ball((x+.269*m.cos(a),y+.269*m.sin(a),z),(.227,.227,.583),verm if i%2 else cream)
    cone((x,y,z-.469),.116,.366,.36,verm,24,.009)
    box((x,y,z-.87),(.21,.213,.169),honey,.036)
    for s in (-1,1):rod((x+s*.084,y,z-.693),.012,.259,slate,8)


def luggage():
    # Paired leather straps, handle, brass locks and corner guards, postcard stickers.
    box((0,.39,1.36),(4.34,1.61,3.21),cantaloupe,.275)
    box((0,.39,1.36),(4.37,.084,3.255),honey,.036)
    for x in [-1.41,1.41]:
        box((x,.39,1.36),(.33,1.687,3.31),rose,.148)
        box((x,-.467,1.92),(.42,.091,.47),honey,.063)
        box((x,-.516,1.92),(.29,.039,.327),ink,.017)
        box((x,-.544,1.92),(.15,.038,.187),honey,.017)
        for z in [.49,.75,1,1.25,2.4,2.65]:
            ball((x,-.46,z),.045,cream)
        for z in [.34,2.48]: box((x,1.245,z),(.424,.06,.17),honey,.023)
    for x in [-1.935,1.935]:
        for z in [-.025,2.739]:
            box((x,.39,z),(.52,1.699,.517),verm,.166)
    for x in [-.56,.56]:
        box((x,.36,3.015),(.416,.412,.18),honey,.071)
        box((x,.36,3.307),(.244,.246,.541),slate,.084)
    box((0,.36,3.561),(1.36,.268,.258),slate,.106)
    box((0,-.469,1.656),(1.53,.1,1.036),cream,.046,(0,-.197,0))
    box((0,-.524,1.656),(1.367,.04,.867),blue,.018,(0,-.197,0))
    cone((.328,-.567,1.89),.174,.174,.059,honey,32,.009,(pi/2,0,0))
    wall([(-.693,1.37),(-.388,1.857),(.186,1.531),(.48,1.914),(.674,1.637),(.61,1.336),(-.571,1.12)],-.564,.049,green,.009)
    for x,z,mat in [(-.496,.512,jade),(.798,2.413,verm),(.713,.842,rose)]:
        cone((x,-.456,z),.33,.33,.06,foam,32,.018,(pi/2,0,0))
        cone((x,-.49,z),.275,.275,.021,mat,32,.01,(pi/2,0,0))
        box((x,-.51,z),(.395,.045,.089),cream,.012,(0,.4,0))
    # Compact camera in front.
    x,y=1.397,-1.329
    box((x,y,.447),(1.96,.79,1.26),mint,.118)
    box((x,y,.864),(1.973,.817,.456),cream,.139)
    box((x,y,1.166),(.713,.522,.209),cream,.083)
    box((x+.596,y-.423,.877),(.391,.073,.199),slate,.029)
    rod((x-.59,y,1.147),.149,.123,verm,24,.04)
    for i,(radius,mat) in enumerate([(.53,slate),(.463,honey),(.416,ink),(.266,blue),(.203,slate)]):
        cone((x,y-.455-.068*i,.433),radius,radius,.16,mat,40,.035,(pi/2,0,0))
    ball((x-.062,y-.819,.532),.066,foam)
    # Potted cactus and a folded map.
    for i,mat in enumerate([jade,cream,verm]):
        box((-1.214,-1.164,.013+.152*i),(1.686,1.246,.173),mat,.066,(0,0,.22*(-1)**i))
    cone((-1.467,-1.125,.696),.287,.426,.567,rose,32,.047)
    rod((-1.467,-1.125,.965),.46,.141,verm,32,.035)
    for dx,h in [(0,1.287),(.281,.806),(-.241,.626)]:
        ball((-1.467+dx,-1.125,1+h*.42),(.189,.185,h*.49),green)
    for i in range(5):
        a=i*pi*2/5
        ball((-1.467+.128*m.cos(a),-1.125+.128*m.sin(a),2.185),.102,rose)
    ball((-1.467,-1.125,2.246),.104,honey)

import os
name = os.environ.get('ALBUM_MODEL', 'Prague')
if name == 'Prague':
    prague()
else:
    luggage()

for mat,(verts,faces,flags) in groups.items():
    mesh=bpy.data.meshes.new(mat.name)
    mesh.from_pydata(verts,[],faces)
    mesh.materials.append(mat)
    mesh.polygons.foreach_set('use_smooth',flags)
    mesh.update()
    obj=bpy.data.objects.new(mat.name,mesh)
    scene.collection.objects.link(obj)
    obj.select_set(True)
bpy.ops.wm.usd_export(filepath=str(out/f'{name}.usdz'),selected_objects_only=True,export_materials=True)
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
bpy.ops.object.camera_add(location=(4.5,-12.5,7.88))
camera=bpy.context.object
camera.data.type='ORTHO'
camera.data.ortho_scale=7.21
aim(camera,(0,0,1.236))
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
bpy.ops.wm.save_as_mainfile(filepath=str(out/f'{name}.blend'),compress=True)
bpy.ops.render.render(write_still=True)
