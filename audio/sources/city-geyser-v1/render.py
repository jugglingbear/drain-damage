"""Render a recorded-water eruption aligned to the Residential fountain pressure curve."""
import array
import hashlib
import json
import math
import subprocess
import wave
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
HERE = Path(__file__).resolve().parent
RATE = 44100
DURATION = 4.57
SOURCES = [
    ('water','audio/sources/player-death-flush-v1/toilet_01.ogg',.8,65,7000),
    ('splash','audio/sources/starter-specials-auditions-v1/originals/splash_01.ogg',.85,100,9500),
    ('weight','audio/sources/starter-specials-auditions-v1/originals/splash_02.ogg',.7,60,4500),
]


def smooth(value: float) -> float:
    """Return a clamped smoothstep envelope."""
    value=max(0,min(1,value))
    return value*value*(3-2*value)


def main() -> None:
    """Layer water pressure and drops, ending exactly at the runtime dry frame."""
    output=ROOT/'assets/audio/sfx/city-geyser-v1/geyser.wav'
    if output.exists(): raise FileExistsError('Preserve versions')
    samples={};records=[]
    for name,path,pitch,high,low in SOURCES:
        source=ROOT/path
        filters=f'aresample={RATE},asetrate={round(RATE*pitch)},aresample={RATE},highpass=f={high},lowpass=f={low}'
        raw=subprocess.check_output(['ffmpeg','-v','error','-i',str(source),'-af',filters,
                                     '-ac','1','-ar',str(RATE),'-f','f32le','-'])
        values=array.array('f',raw);peak=max(map(abs,values))
        samples[name]=[x/peak for x in values]
        records.append(dict(name=name,path=path,sha256=hashlib.sha256(source.read_bytes()).hexdigest(),filters=filters))
    count=round(DURATION*RATE);mix=[0.0]*count
    water=samples['water']
    # Overlapped source rotations prevent one source's quiet stretch from emptying the pressure bed.
    for i in range(count):
        t=i/RATE
        rise=.25+.75*smooth(t/.44)
        release=1-smooth((t-2.97)/1.6)
        wet=water[i%len(water)]*.52+water[(i+int(.71*RATE))%len(water)]*.34
        mix[i]+=wet*rise*release
    for name,start,gain,length in [('splash',0,.65,.6),('weight',.02,.65,.85),
                                   ('splash',.65,.22,.7),('splash',1.6,.18,.6),
                                   ('weight',2.35,.18,.6),('splash',3.25,.13,.65),
                                   ('splash',3.95,.055,.45)]:
        values=samples[name];n=min(len(values),round(length*RATE))
        for j in range(n):
            i=round(start*RATE)+j
            if i>=count:break
            envelope=min(1,j/(.008*RATE),(n-1-j)/(.08*RATE))
            mix[i]+=values[j]*gain*max(0,envelope)
    peak=max(map(abs,mix));gain=10**(-4/20)/peak
    out=array.array('h')
    for i,x in enumerate(mix):
        edge=min(1,i/(.008*RATE),(count-1-i)/(.04*RATE))
        out.append(round(x*gain*max(0,edge)*32767))
    with wave.open(str(output),'wb') as w:
        w.setparams((1,2,RATE,0,'NONE','not compressed'));w.writeframes(out.tobytes())
    manifest=dict(date='2026-12-11',status='Best-fit production cue requested; Engineering integration pending',
        path=str(output.relative_to(ROOT)),gain_db=-3,duration_seconds=len(out)/RATE,
        sha256=hashlib.sha256(output.read_bytes()).hexdigest(),sources=records,license='CC0-1.0',author='rubberduck; Audio arrangement',
        provenance_manifests=['audio/sources/player-death-flush-v1/manifest.json',
                              'audio/sources/starter-specials-auditions-v1/manifest.json'],
        timing={'street_start':.28,'local_full_pressure':.44,'local_hold_end':2.97,'local_dry':4.57},
        lifecycle='Single nonloop cue at first visible water. Stop on skip/reset/title/dispose; pause with street clock. Master SFX mute, independent music.',
        validation={'frames':len(out),'peak_pcm':max(map(abs,out)),'last_sample':out[-1],'no_clipping':max(map(abs,out))<32767},
        limitation='Technical synchronization and waveform checks do not establish subjective listening approval.')
    (HERE/'manifest.json').write_text(json.dumps(manifest,indent=2)+'\n')


if __name__ == '__main__':
    main()
