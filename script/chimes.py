"""A single struck-bell envelope per reminder, with a longer decay after rest."""
import math
import struct
import wave
from pathlib import Path

for name, duration, pitch in [('rest',0.72,784), ('return',1.48,659.25)]:
    with wave.open(str(Path(__file__).resolve().parents[1]/'Assets'/(name+'.wav')),'wb') as out:
        out.setparams((1,2,22050,0,'NONE','not compressed'))
        for n in range(round(duration*22050)):
            t=n/22050
            envelope=(1-math.exp(-t/0.014))*math.exp(-5*t/duration)*min(1,(duration-t)/0.04)
            tone=math.sin(2*math.pi*pitch*t)+0.18*math.sin(2*math.pi*pitch*2.01*t)*math.exp(-6*t)
            out.writeframesraw(struct.pack('<h',round(8900*envelope*tone)))
