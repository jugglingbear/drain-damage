// Relative panning is independent of the orientation of the listener's physical device.
export function soundBank(rules) {
  const ctx=new AudioContext(), output=ctx.createDynamicsCompressor();
  output.connect(ctx.destination);
  const cues={...rules.cues};
  for (const [id,gain] of Object.entries({latch:-5,gate:-6,flow:-6,wet:-14,steam:-18,room:-23})) {
    cues[id]=['audio/'+id+'.wav',gain];
  }
  const active=new Set(),loops=new Map(),buffers=new Map();
  let enabled=true;
  const ready=Promise.allSettled(Object.entries(cues).map(async ([id,[url]])=>{
    const response=await fetch(new URL(url.startsWith('audio/') && !rules.cues[id]?url:'../sewer-siege/'+url,import.meta.url));
    if (!response.ok) throw Error(id);
    buffers.set(id,await ctx.decodeAudioData(await response.arrayBuffer()));
  }));
  function stop() {
    for (const node of active) node.stop();
    active.clear();
    loops.clear();
  }
  function start(id,loop=false) {
    if (!enabled || !buffers.has(id) || active.size>48) return;
    const node=ctx.createBufferSource(),gain=ctx.createGain(),pan=ctx.createStereoPanner();
    node.buffer=buffers.get(id);
    node.loop=loop;
    node.connect(gain).connect(pan).connect(output);
    node.onended=()=>active.delete(node);
    active.add(node);
    node.start();
    return {node,gain,pan};
  }
  function play(id,game,at,volume=1,loop=false) {
    if (volume<=0) {
      loops.get(id)?.node.stop();
      loops.delete(id);
      return;
    }
    const src=(loop && loops.get(id)) || start(id,loop);
    if (!src) return;
    if (loop) loops.set(id,src);
    if (at && game) {
      const x=at.x-game.player.x,z=at.z-game.player.z,d=Math.max(1,Math.hypot(x,z));
      src.pan.pan.value=.84*(x*Math.cos(game.yaw)-z*Math.sin(game.yaw))/d;
      volume*=Math.min(1,6/d);
    }
    src.gain.gain.value=volume*10**(cues[id][1]/20);
  }
  return {play,stop,ready,resume:()=>ctx.resume(),pause:()=>ctx.suspend(),mute(on){enabled=!on;if (on) stop();}};
}
