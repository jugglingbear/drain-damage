"""Render clearly exposed snake hiss/rattle alternatives from active source passages."""
import array
import hashlib
import json
import subprocess
import wave
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
HERE = Path(__file__).resolve().parent
SOURCE = ROOT/'audio/sources/residential-air-auditions-v1/originals/snake-hq.mp3'
RATE = 44100


def main() -> None:
    """Preserve rejected versions and register three unlayered snake auditions."""
    registry_path = ROOT/'audio/sound-registry.json'
    registry = json.loads(registry_path.read_text())
    row = next(x for x in registry['sounds'] if x['id']=='DD-S0243')
    outputs = []
    for offset, length, pitch, title in [
        (7.8, 1.5, 1.0, 'Angry dry hiss and rattle'),
        (15.1, 1.8, .85, 'Lower threatening hiss and rattle'),
        (23.0, 1.25, 1.12, 'Sharp defensive rattle burst'),
    ]:
        suffix = max(int(x['id'].split('.')[-1]) for x in row['alternatives'])+1
        identity = row['id']+'.'+str(suffix)
        output = ROOT/'audio/alternatives'/row['id']/(identity+'.wav')
        filters = f'pan=mono|c0=c0,aresample={RATE},asetrate={round(RATE*pitch)},aresample={RATE},highpass=f=180'
        raw = subprocess.check_output(['ffmpeg','-v','error','-ss',str(offset),'-i',str(SOURCE),
                                       '-af',filters,'-t',str(length),'-f','f32le','-'])
        samples = array.array('f',raw)
        scale = 10**(-5/20)/max(abs(x) for x in samples)
        values = array.array('h')
        for i,x in enumerate(samples):
            fade = max(0,min(1,i/(.008*RATE),(len(samples)-1-i)/(.09*RATE)))
            values.append(round(x*scale*fade*32767))
        with wave.open(str(output),'wb') as w:
            w.setparams((1,2,RATE,0,'NONE','not compressed'));w.writeframes(values.tobytes())
        record = dict(id=identity,title=title,path=str(output.relative_to(ROOT)),duration_seconds=len(values)/RATE,
                      source_offset=offset,rate_multiplier=pitch,filters=filters,
                      sha256=hashlib.sha256(output.read_bytes()).hexdigest())
        outputs.append(record)
        row['alternatives'].append(dict(id=identity,path=record['path'],name=title,
            source_manifest=str((HERE/'manifest.json').relative_to(ROOT)),
            generation_prompt='Sean rejected impact-dominated Rattlerang cues. Angry exposed snake hiss and dry tail rattle, no impact layers. Longer character auditions; action fitting after selection.',
            review_status='New audition awaiting Sean; not integrated.'))
    for target in registry['sounds']:
        if target['id'] in ['DD-S0243','DD-S0244']:
            for alt in target['alternatives']:
                if alt['id'].endswith('.1'):alt['review_status']='Rejected by Sean: wrong vibe, no recognizable snake hiss/rattle.'
    registry_path.write_text(json.dumps(registry,indent=2)+'\n')
    (HERE/'manifest.json').write_text(json.dumps(dict(date='2026-12-11',status='Three character auditions, not integrated',
        source_path=str(SOURCE.relative_to(ROOT)),source_sha256=hashlib.sha256(SOURCE.read_bytes()).hexdigest(),
        author='7h3_lark',license='CC0-1.0',source_url='https://freesound.org/people/7h3_lark/sounds/268580/',
        license_evidence='audio/sources/residential-air-auditions-v1/originals/snake-license.html',
        source_format='Retained public HQ MP3 preview',candidates=outputs,
        correction='Previous offset3s was near a quiet gap; impact layers overwhelmed the snake. New excerpts expose active passages without impacts.',
        timing='Character auditions only; do not force longer samples into .08s hit flash or .65s death. Derive short reactive cues after selection.'),indent=2)+'\n')
    print([(x['id'],x['duration_seconds']) for x in outputs])


if __name__ == '__main__':
    main()
