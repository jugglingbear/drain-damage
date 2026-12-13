"""Create individual review-only hydrant cues from retained recorded foley."""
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
MECH = 'audio/sources/shartplate-transform-auditions-v2/originals/'
METAL = 'audio/sources/ride-human-fall-and-smash-v1/sfx_breaking_and_falling/'
WATER = 'audio/sources/player-death-flush-v1/toilet_01.ogg'
# Layers specify source, onset, duration, source offset, rate multiplier, peak dBFS.
CUES = [
    ('warning', 'Cap winding loose', .55, [(MECH+'mechanical1.wav',0,.5,0,.85,-10)]),
    ('warning', 'Cap ratchet and pressure leak', .55, [(MECH+'mechanical2.wav',0,.35,0,1,-12),
                                                      (WATER,.2,.35,1,1.4,-18)]),
    ('movement', 'Heavy short hydrant step', .22, [(METAL+'bfh1_metal_hit_03.ogg',0,.22,0,.75,-13)]),
    ('charge', 'Water recoil and iron skid', .65, [(WATER,0,.65,1,.85,-10),
                                               (METAL+'bfh1_metal_falling_04.ogg',.03,.55,0,.85,-16)]),
    ('hit', 'Hollow body dent', .20, [(METAL+'bfh1_metal_hit_01.ogg',0,.2,0,.8,-10)]),
    ('death', 'Pressure collapse and loose cap', .95, [(METAL+'bfh1_metal_falling_05.ogg',0,.6,0,.7,-11),
                                                   (WATER,.08,.85,2,.7,-13)]),
]


def main() -> None:
    """Append permanent proposed slots without changing runtime mappings."""
    if (HERE/'manifest.json').exists():
        raise FileExistsError('Keep original auditions')
    registry_path = ROOT/'audio/sound-registry.json'
    registry = json.loads(registry_path.read_text())
    number = max(int(x['id'].split('S')[1]) for x in registry['sounds'])
    rows = {}
    outputs = []
    for role, title, duration, layers in CUES:
        if role not in rows:
            number += 1
            rows[role] = dict(id=f'DD-S{number:04}', uuid=str(uuid.uuid4()),
                              key='proposed-plug-ugly/'+role, section='Level 3', group='Plug Ugly auditions',
                              name='Plug Ugly — '+role, paths=[], status='proposed', alternatives=[],
                              source=str((HERE/'manifest.json').relative_to(ROOT)))
        row = rows[role]
        identity = row['id']+'.'+str(len(row['alternatives'])+1)
        mix = [0.0]*round(duration*RATE)
        evidence = []
        for relative, onset, length, offset, pitch, gain in layers:
            source = ROOT/relative
            raw = subprocess.check_output(['ffmpeg','-v','error','-ss',str(offset),'-i',str(source),
                                           '-af',f'aresample={RATE},asetrate={round(RATE*pitch)},aresample={RATE},highpass=f=70',
                                           '-t',str(length),'-ar',str(RATE),'-ac','1','-f','f32le','-'])
            samples = array.array('f',raw)
            scale = 10**(gain/20)/max(.00001,max(abs(x) for x in samples))
            for i,x in enumerate(samples):
                position = round(onset*RATE)+i
                if position >= len(mix): break
                fade = max(0,min(1,i/(.004*RATE),(len(samples)-1-i)/(.04*RATE)))
                mix[position] += x*scale*fade
            evidence.append(dict(path=relative,sha256=hashlib.sha256(source.read_bytes()).hexdigest(),
                                 onset=onset,source_offset=offset,duration=length,rate_multiplier=pitch,peak_dbfs=gain))
        output = ROOT/'audio/alternatives'/row['id']/(identity+'.wav')
        output.parent.mkdir(exist_ok=True)
        peak = max(abs(x) for x in mix)
        assert 0 < peak < .95
        with wave.open(str(output),'wb') as w:
            w.setparams((1,2,RATE,0,'NONE','not compressed'))
            w.writeframes(array.array('h',(round(x*32767) for x in mix)).tobytes())
        record = dict(id=identity,role=role,title=title,path=str(output.relative_to(ROOT)),duration_seconds=duration,
                      peak_dbfs=20*math.log10(peak),sources=evidence,sha256=hashlib.sha256(output.read_bytes()).hexdigest())
        outputs.append(record)
        row['alternatives'].append(dict(id=identity,path=record['path'],name=title,
                                       source_manifest=str((HERE/'manifest.json').relative_to(ROOT)),
                                       generation_prompt='Living iron hydrant: cap warning, harmless water recoil, short metal body cues. Individual cues, not a concatenated action sequence.',
                                       review_status='Audition only; no SFX approval or runtime integration.'))
    registry['sounds'].extend(rows.values())
    registry_path.write_text(json.dumps(registry,indent=2)+'\n')
    (HERE/'manifest.json').write_text(json.dumps(dict(date='2026-12-08',status='First batch audition only',
        cues=outputs,provenance_manifests=['audio/sources/shartplate-transform-auditions-v2/manifest.json',
        'audio/sources/ride-human-fall-and-smash-v1/manifest.json','audio/sources/player-death-flush-v1/manifest.json'],
        license='CC0-1.0',integration='None. Timing adaptation follows Monsters confirmation and Sean selection.',
        lifecycle_proposal='Warning once per tell, movement rate-limited and quiet, charge bounded to active phase, hit throttled, death takes priority. Harmless rear jet has no damage sting.',
        gaps='No dedicated arrival cue proposed; avoid redundant spawn noise. Other residential species deferred to separate manageable audition batches.'),indent=2)+'\n')
    print([(x['id'],x['title']) for x in outputs])


if __name__ == '__main__':
    main()
