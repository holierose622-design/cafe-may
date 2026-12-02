"""Bake cut-paper animation directly from the supplied 972 x 690 illustration.

Run with Python, Pillow, NumPy, a spine-animation-ai checkout and the
RevoTale sheet adapter. The installed Mac app only needs the baked PNGs.
"""
import argparse
import json
import math
import subprocess
import tempfile
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
assets = ROOT / 'Assets'
art = ROOT / 'Art' / 'Spine'
parts = art / 'images'
parts.mkdir(parents=True, exist_ok=True)
parser = argparse.ArgumentParser()
parser.add_argument('--spine', type=Path, required=True)
parser.add_argument('--sheet', type=Path, required=True)
args = parser.parse_args()
image = Image.open(assets / 'cafe.png').convert('RGBA')
assert image.size == (972, 690)
# Points lie on the original illustration. Absolute registration is kept across poses.
def mask(points):
    points = [tuple(map(int, xy.split(','))) for xy in points.split()]
    out = Image.new('L', image.size)
    ImageDraw.Draw(out).polygon(points, fill=255)
    return np.asarray(out) > 0

contour = mask("""527,300 527,287 530,276 536,267 545,257 552,246 561,237 567,232 571,221 582,211 595,205 611,202 626,203 639,207 654,214 666,223 678,236 687,248 694,262 698,279 697,294 693,305 688,312 694,323 697,339 694,348 689,353 696,362 699,375 697,389 694,397 690,406 684,414 676,419 671,421 674,430 671,435 660,440 653,440 649,447 643,452 649,453 649,460 643,465 635,469 639,482 633,479 628,483 622,477 616,479 610,489 608,499 607,503 612,506 619,504 624,499 626,494 626,504 621,510 616,514 624,512 632,507 631,514 625,519 616,521 607,518 599,512 593,504 590,496 590,485 594,471 599,461 603,454 596,457 593,465 590,472 583,477 577,476 573,472 568,476 561,477 556,471 554,463 551,458 547,453 544,447 540,441 540,432 544,422 540,422 540,417 548,410 554,407 561,402 568,400 574,396 572,388 577,382 571,380 569,375 562,375 558,377 551,372 545,365 545,355 549,350 549,342 552,334 550,330 541,325 537,320 535,314 537,317 533,306 533,293 531,294""")
# The green chair back is visible through the gap between the sleeve and braid.
chair = mask("""617,398 620,389 625,390 627,392 635,392 636,390 633,385 630,382 639,385 641,386 641,388 650,385 653,384 660,388 655,392 652,397 651,402 652,409 648,411 645,416 643,423 637,415 631,409 624,403""")
saucer = mask("535,379 548,375 562,376 570,380 574,384 573,392 565,396 548,399 535,396")
contour &= ~(chair | saucer)
segments = {
    'right-leg': mask('538,407 561,402 571,405 574,415 568,434 566,439 575,458 572,480 545,480 532,444'),
    'left-leg': mask('563,409 578,403 589,406 593,417 591,425 582,435 590,435 596,458 596,481 574,481 568,464 565,449 557,431'),
    'braid': mask('690,348 698,352 703,378 699,403 682,417 674,423 679,435 656,444 650,451 653,465 635,490 637,525 585,525 586,483 597,462 607,451 608,441 621,432 627,421 632,413 635,402 650,395 656,382 661,367 675,361'),
    'cup-arm': mask('542,344 560,343 571,348 581,356 591,355 607,362 617,369 619,383 613,394 604,399 586,395 576,387 570,378 555,378 543,367'),
    'head': mask('519,196 702,196 703,347 687,355 675,365 661,374 644,362 641,354 630,366 619,365 608,359 599,357 592,354 579,356 566,350 554,344 547,337 534,331 521,317')
}
# Earlier masks own shared pixels, including the edge of the cup in front of the face.
layers = {}
remaining = contour.copy()
for name, region in segments.items():
    layers[name] = remaining & region
    remaining &= ~region
layers['torso'] = remaining
pivot = {'torso': (595,408), 'right-leg': (558,413), 'left-leg': (579,413),
         'braid': (680,356), 'cup-arm': (611,380), 'head': (608,350)}
order = ['right-leg','left-leg','torso','head','braid','cup-arm']
def extract(name):
    part = image.copy()
    part.putalpha(Image.fromarray(np.uint8(layers[name])*255))
    return part
textures = {name:extract(name) for name in order}
config = {'skeleton':{'name':'Café Mây','width':220,'height':360},
          'bones':[{'name':'root'}], 'slots':[], 'attachments':{}, 'animations':[],
          'custom_animations':{}}
for name in order:
    part = textures[name]
    box = part.getbbox()
    part.crop(box).save(parts / (name+'.png'))
    px, py = pivot[name]
    config['bones'].append({'name':name,'parent':'root','x':px-610,'y':521-py})
    config['slots'].append({'name':name,'bone':name,'attachment':name})
    config['attachments'][name]={'width':box[2]-box[0],'height':box[3]-box[1],
        'x':(box[0]+box[2])/2-px,'y':py-(box[1]+box[3])/2}

# Deltas at the rig pivots. The ankles cycle in opposition during running.
modes = {
    'idle': (2.4, {'head':(0,1.2,0,-0.6,0),'braid':(0,-2,0,1,0)}, (0,1,2,1,0)),
    'run': (0.68, {'right-leg':(0,30,0,-29,0),'left-leg':(0,-29,0,30,0),
                   'cup-arm':(0,5,0,-4,0),'braid':(0,5,1,-5,0),'head':(0,2,0,-2,0)}, (0,7,0,7,0)),
    'exercise': (1.65, {'right-leg':(0,8,0,8,0),'left-leg':(0,-9,0,-9,0),
                       'cup-arm':(0,-16,0,-16,0),'head':(0,4,0,4,0),
                       'braid':(0,6,0,6,0)}, (0,-5,0,-5,0)),
    'sleep': (3.2, {'head':(4,5,6,5,4),'braid':(1,2,3,2,1)}, (0,1,2,1,0)),
    'jump': (0.72, {'right-leg':(0,4,16,-4,0),'left-leg':(0,-5,-18,4,0),
                    'braid':(0,-2,6,-4,0),'cup-arm':(0,2,-5,2,0)}, (0,-3,24,8,0))
}
for mode,(duration,angles,lift) in modes.items():
    motion={'root':{'translate':[{'time':i*duration/4,'x':0,'y':v} for i,v in enumerate(lift)]}}
    for name,values in angles.items():
        motion[name]={'rotate':[{'time':i*duration/4,'angle':v} for i,v in enumerate(values)]}
    config['custom_animations'][mode]={'bones':motion}
(art/'rig-input.json').write_text(json.dumps(config,indent=2))
def spine(script,*argv):
    import sys
    subprocess.run([sys.executable,str(args.spine/'scripts'/script),*map(str,argv)],check=True)
spine('build_spine_json.py','--config',art/'rig-input.json','--output',art/'chibi.json')
spine('make_atlas.py','--parts',parts,'--output',art,'--name','chibi')
rig = json.loads((art/'chibi.json').read_text())
def sample(frames, field, t):
    return np.interp(t,[k['time'] for k in frames],[k[field] for k in frames])

# Close the eyes using the original face colours and an eyelash sampled from each eye.
closed = textures['head'].copy()
for x,y,w,h in [(558,309,17,25),(593,306,33,30)]:
    eye = closed.crop((x,y,x+w,y+h))
    skin = closed.crop((x,y+h,x+w,y+h+1)).resize((w,h))
    eyelash = eye.crop((0,0,w,10)).resize((w,3),Image.Resampling.LANCZOS)
    skin.paste(eyelash,(0,h//2))
    m = Image.new('L',(w,h))
    ImageDraw.Draw(m).ellipse((0,0,w-1,h-1), fill=255)
    closed.paste(skin,(x,y),m)
def pet_frame(mode, t):
    bones=rig['animations'][mode]['bones']
    frame=Image.new('RGBA',image.size)
    for name in order:
        tex=closed if name=='head' and mode=='sleep' else textures[name]
        if name in bones:
            angle=sample(bones[name]['rotate'],'value',t)
            tex=tex.rotate(angle,Image.Resampling.BICUBIC,center=pivot[name])
        frame.alpha_composite(tex)
    y=int(round(sample(bones['root']['translate'],'y',t)))
    frame=frame.crop((459,167+y,771,505+y+41))
    frame.thumbnail((192,208),Image.Resampling.LANCZOS)
    cell=Image.new('RGBA',(192,208))
    cell.alpha_composite(frame,((192-frame.width)//2,(208-frame.height)//2))
    return cell
def write_strip(frames,name,temp):
    files=[]
    for i,frame in enumerate(frames):
        path=temp/f'{i:02}.png'
        frame.save(path)
        files.append(str(path))
    subprocess.run([str(args.sheet),str(assets/(name+'.png')),*files],check=True)

# Displace only these contiguous source patches. Edges are mathematically fixed.
scenes = {'breath':((526,202,699,480),(608,345),(76,121),(0.5,2.0)),
          'tail':((504,507,587,566),(566,528),(21,13),(1.1,3.5)),
          'lamp':((557,119,628,177),(589,157),(23,16),(1.2,0.25))}
def scene_patch(box,center,spread,amplitude,t):
    tile=image.crop(box)
    yy,xx=np.mgrid[0:tile.height,0:tile.width]
    X,Y=xx+box[0],yy+box[1]
    weight=np.exp(-0.5*(((X-center[0])/spread[0])**2+((Y-center[1])/spread[1])**2))
    weight*=np.sin(np.pi*xx/(tile.width-1))*np.sin(np.pi*yy/(tile.height-1))*math.sin(t*2*math.pi)
    sx=np.clip(xx+amplitude[0]*weight,0,tile.width-1)
    sy=np.clip(yy+amplitude[1]*weight,0,tile.height-1)
    x0,y0=sx.astype(int),sy.astype(int)
    x1,y1=np.minimum(tile.width-1,x0+1),np.minimum(tile.height-1,y0+1)
    wx,wy=(sx-x0)[:,:,None],(sy-y0)[:,:,None]
    pix=np.array(tile)
    rgba=(1-wy)*((1-wx)*pix[y0,x0]+wx*pix[y0,x1])+wy*((1-wx)*pix[y1,x0]+wx*pix[y1,x1])
    return Image.fromarray(np.uint8(rgba.round()))
with tempfile.TemporaryDirectory() as tmp:
    temp=Path(tmp)
    preview=[]
    for mode,(duration,_,_) in modes.items():
        frames=[pet_frame(mode,i*duration/8) for i in range(8)]
        write_strip(frames,mode,temp)
        preview.extend(frames)
    preview[0].save(ROOT/'Art'/'chibi-preview.gif',save_all=True,append_images=preview[1:],
                    duration=[round(modes[m][0]*1000/8) for m in modes for _ in range(8)],loop=0,disposal=2)
    for name,(box,center,spread,amp) in scenes.items():
        frames=[scene_patch(box,center,spread,amp,i/12) for i in range(12)]
        assert np.array_equal(np.array(frames[0]),np.array(image.crop(box)))
        write_strip(frames,name,temp)
