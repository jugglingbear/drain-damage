"""Create material-specific residential hit and death auditions."""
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
RUBBER = 'audio/sources/residential-viper-hose-auditions-v1/originals/rubber-stretch-hq.mp3'
CUES = [
    ('viper-hit', 'Joint Viper — struck iron coupling', .16,
     [(METAL+'bfh1_metal_hit_02.ogg',0,.16,0,.85,-10)]),
    ('viper-death', 'Joint Viper — joints collapse and drain', .65,
     [(METAL+'bfh1_metal_falling_04.ogg',0,.55,0,.85,-11),
      (MECH+'mechanical1.wav',.14,.3,0,.7,-15), (WATER,.25,.4,1,.8,-17)]),
    ('hose-hit', 'Hose Beast — rubber compression', .16,
     [(RUBBER,0,.16,4.75,.9,-10)]),
    ('hose-death', 'Hose Beast — rubber unravel and nozzle drop', .65,
     [(RUBBER,0,.6,13.3,.75,-11), (METAL+'bfh1_metal_hit_03.ogg',.4,.22,0,1.2,-18)]),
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
                              key='proposed-residential/'+role, section='Level 3', group='Joint Viper and Hose Beast auditions',
                              name=title, paths=[], status='proposed', alternatives=[],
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
                                       generation_prompt='Material-specific hit/death: iron pipe couplings for Joint Viper, physical stretched rubber for Hose Beast. Death .65s then silent held wreck; lethal death only.',
                                       review_status='Audition only; no SFX approval or runtime integration.'))
    registry['sounds'].extend(rows.values())
    registry_path.write_text(json.dumps(registry,indent=2)+'\n')
    (HERE/'manifest.json').write_text(json.dumps(dict(date='2026-12-10',status='First batch audition only',
        cues=outputs,provenance_manifests=['audio/sources/shartplate-transform-auditions-v2/manifest.json',
        'audio/sources/ride-human-fall-and-smash-v1/manifest.json','audio/sources/player-death-flush-v1/manifest.json'],
        license='CC0-1.0',integration='None. Monsters confirmed .65s death then silent wreck, .08s hit flash without stun. Short .16s sound tails do not imply hit stun.',
        lifecycle_proposal='Throttle hits; lethal plays death only and cancels hit. One death per creature, no sound on held wreck. Pause/mute/reset required after selection.',
        gaps='Attack/warning/movement cues remain separate future batches. No voice or runtime integration requested.'),indent=2)+'\n')
    print([(x['id'],x['title']) for x in outputs])


if __name__ == '__main__':
    main()
