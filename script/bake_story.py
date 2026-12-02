"""Compose registered character keys, desktop encounters, and the seated café loop."""
from pathlib import Path
import math
import subprocess
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageOps

root=Path(__file__).resolve().parents[1]
assets=root/'Assets'
atlas=Image.open(root/'Art/story-poses.png').convert('RGBA')
L=Image.Resampling.LANCZOS
def cell(row,col):
    # The generated rows have unequal gutters; keep the airborne bonnet in row one.
    top,bottom=[(0,376),(376,758),(775,1010)][row]
    im=atlas.crop((362*col,top,362*(col+1),bottom))
    alpha=im.getchannel('A').point(lambda x: 0 if x<32 else x)
    im.putalpha(alpha)
    return im.crop(alpha.getbbox())
girls=[cell(i//4,i%4) for i in range(8)]
cats=[cell(2,i) for i in range(4)]
def place(canvas,im,x,feet,scale,mirror=False,angle=0):
    if mirror: im=ImageOps.mirror(im)
    im=im.resize((max(1,round(im.width*scale)),max(1,round(im.height*scale))),L)
    if angle: im=im.rotate(angle,Image.Resampling.BICUBIC,expand=True)
    canvas.alpha_composite(im,(round(x-im.width/2),round(feet-im.height)))
def sprite(mode,i):
    t=i/24
    a=t*math.tau
    frame=Image.new('RGBA',(168,192))
    cat=cats[(i//2)%4]
    cx=84-59*math.sin(a)
    cy=176-10*math.cos(a)
    if mode=='spill':
        # Cut in toward the ankle before the cup starts to tip.
        cx=np.interp(t,[0,.18,.34,.49,.7,1],[84,27,73,110,143,84])
    def paw(): place(frame,cat,cx,cy,0.165,mirror=(.25<t<.75))
    if math.cos(a)>=0: paw()
    if mode in ('gust','spill'):
        keys=([0,0,1,1,2,2,3,0] if mode=='gust' else [0,0,4,5,5,6,6,7])
        key=keys[i//3]
        place(frame,girls[key],84,166-2*math.sin(a*2),.43,angle=1.8*math.sin(a*2))
    else:
        seq=old[mode]
        j=int(i*({'run':4,'idle':2,'exercise':3,'sleep':1,'jump':3}[mode])/3)%8
        pose=seq.crop((192*j,0,192*(j+1),208))
        place(frame,pose,84,179,.83)
    if math.cos(a)<0: paw()
    return frame
old={m:Image.open(assets/(m+'.png')).convert('RGBA') for m in ['idle','run','exercise','sleep','jump']}
preview=[]
for mode in ['gust','spill',*old]:
    frames=[sprite(mode,i) for i in range(24)]
    out=Image.new('RGBA',(168*24,192))
    for i,frame in enumerate(frames):out.paste(frame,(168*i,0))
    out.save(assets/('duo-'+mode+'.png'))
    if mode in ('gust','spill'): preview.extend(frames)
preview[0].save(root/'Art/desktop-story.gif',save_all=True,append_images=preview[1:],duration=80,loop=0,disposal=2)

scene=Image.open(assets/'cafe.png').convert('RGBA')
floor=Image.open(root/'Art/floor-plate.png').resize((384,192),L).convert('RGBA')
mask=Image.new('L',floor.size)
ImageDraw.Draw(mask).polygon([(81,138),(95,118),(98,94),(98,64),(147,63),(153,87),(204,89),(258,65),(292,64),(299,87),(281,103),(239,112),(270,146),(273,161),(226,159),(184,145),(92,147)],fill=255)
mask=mask.filter(ImageFilter.MaxFilter(7)).filter(ImageFilter.GaussianBlur(2))
scene.paste(floor,(290,450),mask)
# Inverse warp in a compact source patch lifts the teacup to the lips,
# tips its rim, then settles both sleeve and wrist into the starting pose.
box=(524,302,650,408)
tile=np.asarray(scene.crop(box))
h,w=tile.shape[:2]
y,x=np.mgrid[0:h,0:w]
def sip(f):
    weight=np.exp(-(((x-39)/28)**4+((y-54)/24)**4))*np.sin(np.pi*x/(w-1))*np.sin(np.pi*y/(h-1))
    sx=np.clip(x-(20+(y-54)*.18)*weight*f,0,w-1)
    sy=np.clip(y+(15+(x-39)*.22)*weight*f,0,h-1)
    ix,iy=sx.astype(int),sy.astype(int)
    dx,dy=(sx-ix)[:,:,None],(sy-iy)[:,:,None]
    u,v=np.minimum(ix+1,w-1),np.minimum(iy+1,h-1)
    return Image.fromarray(np.uint8((1-dy)*((1-dx)*tile[iy,ix]+dx*tile[iy,u])+dy*((1-dx)*tile[v,ix]+dx*tile[v,u])))
fps=24
movie=assets/'cafe-loop.mp4'
proc=subprocess.Popen(['ffmpeg','-v','error','-y','-f','rawvideo','-pix_fmt','rgb24','-s','972x690','-r',str(fps),'-i','-','-an','-c:v','libx264','-crf','18','-pix_fmt','yuv420p','-movflags','+faststart',str(movie)],stdin=subprocess.PIPE)
for i in range(8*fps):
    a=math.tau*i/(8*fps)
    frame=scene.copy()
    frame.paste(sip(max(0,math.sin(a*2))**1.4),box[:2])
    cx=500-184*math.sin(a)
    feet=547-41*math.cos(a)+6*math.sin(2*a)-abs(math.sin(i*math.pi/6))*3
    place(frame,cats[(i//2)%4],cx,feet,.33-.07*math.cos(a),mirror=math.cos(a)<0)
    # Rear arc passes behind chair and table legs. Restore their original silhouettes.
    if math.cos(a)>0:
        m=Image.new('L',scene.size)
        d=ImageDraw.Draw(m)
        for poly in [[(303,449),(320,453),(320,514),(324,532),(310,539),(306,529)],[(365,453),(386,451),(369,528),(379,539),(377,548),(364,544),(356,534)],[(464,456),(485,466),(486,482),(516,495),(525,505),(518,517),(438,517),(433,503),(462,486)]]:
            d.polygon(poly,fill=255)
        frame.paste(scene,(0,0),m)
    proc.stdin.write(frame.convert('RGB').tobytes())
proc.stdin.close()
assert proc.wait()==0
