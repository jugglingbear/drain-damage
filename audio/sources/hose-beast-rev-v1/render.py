"""Build two-throttle burnout cues from retained CC0 vehicle recordings."""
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


def decode(name: str, offset: float) -> list[float]:
    """Decode an active source passage without normalizing quiet gaps."""
    raw = subprocess.check_output(['ffmpeg','-v','error','-ss',str(offset),'-i',str(HERE/'originals'/(name+'.mp3')),
                                   '-t','2','-ac','1','-ar',str(RATE),'-f','f32le','-'])
    values = list(array.array('f',raw))
    peak = max(map(abs,values))
    return [x/peak for x in values]


def main() -> None:
    """Render fixed-duration mono cues with two audible throttle envelopes."""
    if (HERE/'manifest.json').exists(): raise FileExistsError('Keep delivered versions')
    engine = decode('engine',6.0)
    tire = decode('tire',6.1)
    rp = ROOT/'audio/sound-registry.json';registry=json.loads(rp.read_text())
    number=max(int(x['id'].split('S')[1]) for x in registry['sounds'])+1
    identity=f'DD-S{number:04}'
    row=dict(id=identity,uuid=str(uuid.uuid4()),key='proposed-residential/hose-beast-windup',section='Level 3',
             group='Hose Beast auditions',name='Hose Beast — double rev burnout',paths=[],status='proposed',
             source=str((HERE/'manifest.json').relative_to(ROOT)),alternatives=[])
    records=[]
    for index,(title,pitch,squeal_level) in enumerate([
        ('Double throttle — balanced',1.0,.40),('Heavy engine — low revs',.72,.27),
        ('Burnout — squeal forward',1.18,.70)],1):
        mix=[0.0]*round(1.2*RATE)
        for start,length in [(0,.43),(.49,.49)]:
            position=0.0
            for i in range(round(length*RATE)):
                t=i/(length*RATE)
                position+=pitch*(.7+1.15*t)
                left=int(position)% (len(engine)-1);fraction=position-int(position)
                sample=engine[left]*(1-fraction)+engine[left+1]*fraction
                envelope=math.sin(math.pi*t)**.7
                mix[round(start*RATE)+i]+=sample*envelope*.72
        for i in range(round(.60*RATE)):
            t=i/RATE
            envelope=min(1,t/.04)*min(1,(.60-t)/.035)
            mix[round(.60*RATE)+i]+=tire[i]*squeal_level*envelope
        peak=max(map(abs,mix));scale=10**(-4/20)/peak
        values=array.array('h',(round(x*scale*32767) for x in mix))
        candidate=identity+'.'+str(index);out=ROOT/'audio/alternatives'/identity/(candidate+'.wav')
        out.parent.mkdir(exist_ok=True)
        with wave.open(str(out),'wb') as w:
            w.setparams((1,2,RATE,0,'NONE','not compressed'));w.writeframes(values.tobytes())
        record=dict(id=candidate,title=title,path=str(out.relative_to(ROOT)),duration_seconds=1.2,
                    pitch_scale=pitch,squeal_level=squeal_level,sha256=hashlib.sha256(out.read_bytes()).hexdigest())
        records.append(record)
        row['alternatives'].append(dict(id=candidate,path=record['path'],name=title,source_manifest=row['source'],
            generation_prompt='Two vroom-vroom throttle revs plus burning-rubber tire squeal in1.2s Hose Beast spin. Clean cutoff at launch, mono for both directions.',
            review_status='Awaiting Sean selection; not integrated.'))
    registry['sounds'].append(row);rp.write_text(json.dumps(registry,indent=2)+'\n')
    sources=json.loads((HERE/'originals/sources.json').read_text())
    for source in sources:
        p=HERE/'originals'/(source['name']+'.mp3')
        source.update(path=str(p.relative_to(ROOT)),sha256=hashlib.sha256(p.read_bytes()).hexdigest(),
                      license_evidence=str((HERE/'originals'/(source['name']+'.html')).relative_to(ROOT)),
                      format='Public HQ MP3 preview, not original lossless WAV')
    (HERE/'manifest.json').write_text(json.dumps(dict(date='2026-12-11',status='Three unselected auditions',
        candidates=records,sources=sources,recipe=str(Path(__file__).relative_to(ROOT)),recommended=identity+'.1',
        recommendation_basis='Balanced construction prioritizes two separated rev envelopes with audible squeal space; subjective listening pending.',
        timing={'rev1':[0,.43],'rev2':[.49,.98],'squeal':[.60,1.2],'cutoff':1.2},
        lifecycle='One-shot on fresh windup; stop on cancellation/death/reset and at launch. Mono applies to either direction.',
        limitations='Recording/mix not yet auditioned perceptually; production timing and PCM checks do not establish timbre approval.'),indent=2)+'\n')
    print([(r['id'],r['title']) for r in records])


if __name__ == '__main__':
    main()
