"""Render a compact body thud and subordinate glass tick at contact."""
import array
import hashlib
import json
import subprocess
import wave
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
RATE = 44100
DURATION = .24
LAYERS = [
    ('audio/sources/residential-air-auditions-v1/originals/soft-impact.ogg', .8, -5, 3800),
    ('audio/sources/flushfiend-shatter-v1/bfh1_glass_breaking_02.ogg', 1.1, -15, 10000),
]


def main() -> None:
    """Trim leading silence, layer onsets and fade a short nonlooping impact."""
    output=ROOT/'assets/audio/sfx/rainsnake-glass-v1/thud.wav'
    if output.exists(): raise FileExistsError('Preserve frozen asset')
    mix=[0.0]*round(RATE*DURATION);sources=[]
    for path,pitch,level,low in LAYERS:
        source=ROOT/path
        filters=f'aresample={RATE},asetrate={round(RATE*pitch)},aresample={RATE},highpass=f=45,lowpass=f={low}'
        raw=subprocess.check_output(['ffmpeg','-v','error','-i',str(source),'-af',filters,
                                     '-ac','1','-ar',str(RATE),'-f','f32le','-'])
        values=array.array('f',raw);peak=max(map(abs,values))
        onset=next(i for i,x in enumerate(values) if abs(x)>=peak*.03)
        values=values[max(0,onset-44):max(0,onset-44)+len(mix)]
        scale=10**(level/20)/max(map(abs,values))
        for i,x in enumerate(values):
            fade=max(0,min(1,i/(.001*RATE),(len(values)-1-i)/(.055*RATE)))
            mix[i]+=x*scale*fade
        sources.append(dict(path=path,sha256=hashlib.sha256(source.read_bytes()).hexdigest(),
                            filters=filters,trimmed_samples=max(0,onset-44),peak_target_dbfs=level))
    scale=min(1,10**(-4/20)/max(map(abs,mix)))
    pcm=array.array('h',(round(x*scale*32767) for x in mix))
    with wave.open(str(output),'wb') as w:
        w.setparams((1,2,RATE,0,'NONE','not compressed'));w.writeframes(pcm.tobytes())
    manifest=dict(status='Frozen for Engineering integration; subjective mix pending',path=str(output.relative_to(ROOT)),
        gain_db=0,duration_seconds=len(pcm)/RATE,loop=False,sources=sources,
        sha256=hashlib.sha256(output.read_bytes()).hexdigest(),
        provenance=['audio/sources/residential-air-auditions-v1/manifest.json','audio/sources/flushfiend-shatter-v1/manifest.json'],
        license='CC0-1.0',description='Kenney soft impact with low-level retained glass-breaking foley; immediate contact, .24s fade.',
        validation=dict(peak_pcm=max(map(abs,pcm)),end_sample=pcm[-1],first_audible_ms=next(i for i,x in enumerate(pcm) if abs(x)>100)/RATE*1000))
    Path(__file__).with_name('manifest.json').write_text(json.dumps(manifest,indent=2)+'\n')


if __name__ == '__main__':
    main()
