"""Render a 72-view turntable of Prague.blend with its original studio lighting."""
import bpy
import math
import os
from mathutils import Vector
from pathlib import Path
out=Path('/tmp/atlas3d/views')
out.mkdir(parents=True, exist_ok=True)
scene=bpy.context.scene
scene.cycles.samples=4
scene.render.resolution_x=744
scene.render.resolution_y=664
scene.render.image_settings.file_format='WEBP'
scene.render.image_settings.color_mode='RGBA'
scene.render.image_settings.quality=88
cam=scene.camera
cam.data.ortho_scale=7.46
for i in range(72):
    path=out / (Path(bpy.data.filepath).stem + '%02d.webp'%i)
    if path.exists(): continue
    a=math.atan2(4.5,12.5)+i*math.pi/36
    cam.location=(math.sin(a)*13.285,-math.cos(a)*13.285,7.88)
    cam.rotation_euler=(Vector((0,0,1.28))-cam.location).to_track_quat('-Z','Y').to_euler()
    scene.render.filepath=str(path)
    bpy.ops.render.render(write_still=True)
    print(path,flush=True)
