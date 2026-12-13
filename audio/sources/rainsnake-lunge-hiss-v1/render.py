"""Create sustained approaching-snake hiss auditions from recorded breath foley."""
import array
import hashlib
import json
import math
import subprocess
import uuid
import wave
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
HERE = Path(__file__).resolve().parent
RATE = 44100
SOURCE = ROOT/'audio/sources/recorded-creatures-cc0-v1/rubberduck/breath.ogg'


def main() -> None:
    """Build three hiss textures with an approaching swell, preserving all originals."""
    if (HERE/'manifest.json').exists():
        raise FileExistsError('Preserve delivered auditions')
    registry_path = ROOT/'audio/sound-registry.json'
    registry = json.loads(registry_path.read_text())
    number = max(int(x['id'].split('S')[1]) for x in registry['sounds'])+1
    identity = f'DD-S{number:04}'
    row = dict(id=identity,uuid=str(uuid.uuid4()),key='proposed-residential/rainsnake-lunge',
               section='Level 3',group='Rainsnake auditions',name='Rainsnake — approaching hiss',
               paths=[],status='proposed',alternatives=[],source=str((HERE/'manifest.json').relative_to(ROOT)))
    records = []
    for index,(name,duration,pitch,high,low) in enumerate([
        ('Sharp open-mouth hiss',1.2,1.0,1800,11000),
        ('Deep broad hiss',1.4,.72,700,8000),
        ('Long rising hiss',1.8,.9,1200,10500),
    ],1):
        filters = f'aresample={RATE},asetrate={round(RATE*pitch)},aresample={RATE},highpass=f={high},lowpass=f={low}'
        raw = subprocess.check_output(['ffmpeg','-v','error','-stream_loop','-1','-i',str(SOURCE),
                                       '-af',filters,'-t',str(duration),'-ar',str(RATE),'-ac','1','-f','f32le','-'])
        samples = array.array('f',raw)
        # Quiet source gaps are softened with overlapping delayed breath, not a pitched musical oscillator.
        delay = int(.113*RATE)
        layered = [x+.7*samples[(i+delay)%len(samples)] for i,x in enumerate(samples)]
        peak = max(map(abs,layered))
        values = array.array('h')
        for i,value in enumerate(layered):
            t=i/RATE
            envelope=min(1,t/.035)*min(1,(duration-t)/.14)*(.4+.6*min(1,t/(duration*.7)))
            values.append(round(value/peak*10**(-5/20)*envelope*32767))
        candidate=f'{identity}.{index}'
        output=ROOT/'audio/alternatives'/identity/(candidate+'.wav');output.parent.mkdir(exist_ok=True)
        with wave.open(str(output),'wb') as w:
            w.setparams((1,2,RATE,0,'NONE','not compressed'));w.writeframes(values.tobytes())
        assert max(map(abs,values))>100 and max(map(abs,values))<32767
        record=dict(id=candidate,name=name,path=str(output.relative_to(ROOT)),duration_seconds=len(values)/RATE,
                    filters=filters,sha256=hashlib.sha256(output.read_bytes()).hexdigest())
        records.append(record)
        row['alternatives'].append(dict(id=candidate,path=record['path'],name=name,
            source_manifest=row['source'],generation_prompt='Sustained angry hissssss as Rainsnake flies toward viewer. Recorded breath filtered into hiss, growing louder on approach; no metal impacts or rattle. Timing audition only.',
            review_status='Awaiting Sean selection; no runtime integration.'))
    registry['sounds'].append(row);registry_path.write_text(json.dumps(registry,indent=2)+'\n')
    (HERE/'manifest.json').write_text(json.dumps(dict(date='2026-12-11',status='Three lunge auditions; no integration',
        candidates=records,source_path=str(SOURCE.relative_to(ROOT)),source_sha256=hashlib.sha256(SOURCE.read_bytes()).hexdigest(),
        author='rubberduck; Audio processing',license='CC0-1.0',
        provenance_manifest='audio/sources/recorded-creatures-cc0-v1/manifest.json',
        description='Designed hisses from recorded breath, not field recordings of a real snake.',
        lifecycle='Fit selected hiss to lunge timing; stop on interrupted attack/death/reset, pause with action. No constant idle hiss.',
        validation='All files decode as mono44100Hz PCM16, nonempty and without full-scale clipping.'),indent=2)+'\n')
    print([(x['id'],x['duration_seconds']) for x in records])


if __name__ == '__main__':
    main()
