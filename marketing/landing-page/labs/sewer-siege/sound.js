export async function soundBank(cues) {
  const ctx = new AudioContext();
  const output = ctx.createDynamicsCompressor();
  output.connect(ctx.destination);
  const buffers = new Map(), active = new Set(), loops = new Map();
  let enabled = true;
  await Promise.all(Object.entries(cues).map(async ([id,[url]]) => {
    const response = await fetch(url);
    if (!response.ok) throw new Error(url);
    buffers.set(id, await ctx.decodeAudioData(await response.arrayBuffer()));
  }));
  function stop() {
    for (const source of active) source.stop();
    active.clear();
    loops.clear();
  }
  function play(id, loop = false) {
    if (!enabled || !buffers.has(id)) return;
    const source = ctx.createBufferSource(), gain = ctx.createGain();
    source.buffer = buffers.get(id);
    source.loop = loop;
    gain.gain.value = 10 ** (cues[id][1] / 20);
    source.connect(gain).connect(output);
    source.onended = () => active.delete(source);
    source.start();
    active.add(source);
    if (loop) loops.set(id, {source,gain});
  }
  function sustain(id, volume) {
    if (!enabled) return;
    if (volume <= 0) {
      loops.get(id)?.source.stop();
      loops.delete(id);
      return;
    }
    if (!loops.has(id)) play(id, true);
    loops.get(id).gain.gain.setTargetAtTime(volume * 10 ** (cues[id][1]/20),ctx.currentTime,.02);
  }
  return {
    play, stop, sustain,
    mute(value) { enabled = !value; if (value) stop(); },
    resume() { if (ctx.state !== 'running') ctx.resume(); },
    pause() { ctx.suspend(); },
  };
}
