const $=id=>document.getElementById(id);
export function controls(canvas,game,pause) {
  const keys=new Set();
  const stick=$('joystick'), knob=stick.firstElementChild;
  let live=false,look,move,fire,x=0,z=0,locked=false;
  function reset() {
    keys.clear();
    x=z=0;
    look=move=fire=null;
    knob.style.transform='';
  }
  function turn(dx,dy,touch) {
    const k=Number($('speed').value)*(touch?.000065:.000026);
    game.yaw-=dx*k;
    game.pitch=Math.max(-1.4,Math.min(1.4,game.pitch-dy*k));
  }
  function act(id) {
    if (!live || game.respawn || game.over) return;
    if (id==='switch') id=game.hero==='sean'?'tony':'sean';
    if (id==='sean'||id==='tony') game.equip(id);
    else if (id==='fire') game.trigger();
    else game[id]();
  }
  for (const id of ['switch','jump','use','special']) $(id).onclick=()=>act(id);
  function begin(e) {
    if (!live || e.button!==0) return;
    const node=e.currentTarget;
    if (!locked) node.setPointerCapture(e.pointerId);
    if (node===stick && move==null) {
      move=e.pointerId;
      motion(e);
    } else if (node===$('fire') || (node===canvas && e.pointerType==='mouse')) {
      if (fire==null && !game.web) fire=e.pointerId;
      act('fire');
      if (node===canvas && !locked) look={id:e.pointerId,x:e.clientX,y:e.clientY};
    } else if (node===canvas && !look) look={id:e.pointerId,x:e.clientX,y:e.clientY};
  }
  function motion(e) {
    if (!live) return;
    if (e.pointerId===move) {
      const rect=stick.getBoundingClientRect();
      const dx=e.clientX-rect.x-rect.width/2,dy=e.clientY-rect.y-rect.height/2;
      const r=Math.max(34,Math.hypot(dx,dy));
      x=dx/r; z=-dy/r;
      knob.style.transform='translate('+x*32+'px,'+(-z*32)+'px)';
    } else if (look?.id===e.pointerId && !locked) {
      turn(e.clientX-look.x,e.clientY-look.y,e.pointerType!=='mouse');
      look.x=e.clientX;
      look.y=e.clientY;
    }
  }
  function release(e) {
    if (move===e.pointerId) { move=null; x=z=0; knob.style.transform=''; }
    if (fire===e.pointerId) fire=null;
    if (look?.id===e.pointerId) look=null;
  }
  for (const el of [canvas,stick,$('fire')]) {
    el.onpointerdown=begin;
    el.onpointermove=motion;
    el.onpointerup=el.onpointercancel=el.onlostpointercapture=release;
    el.oncontextmenu=e=>e.preventDefault();
  }
  document.addEventListener('mouseup',()=>{if (locked) fire=null;});
  document.addEventListener('mousemove',e=>{if (live && locked) turn(e.movementX,e.movementY,false);});
  document.addEventListener('pointerlockchange',()=>{
    const was=locked;
    locked=document.pointerLockElement===canvas;
    if (was && !locked && live) pause();
    if (locked && !live) document.exitPointerLock();
  });
  const actions={Space:'jump',KeyE:'use',Digit1:'sean',Digit2:'tony',KeyK:'special',KeyF:'fire',KeyQ:'switch'};
  window.addEventListener('keydown',e=>{
    if (!live || e.ctrlKey || e.altKey || e.metaKey || e.repeat) return;
    if (['KeyP','Escape'].includes(e.code)) return pause();
    if (actions[e.code]) { e.preventDefault(); act(actions[e.code]); }
    keys.add(e.code);
  });
  window.addEventListener('keyup',e=>keys.delete(e.code));
  window.addEventListener('blur',pause);
  document.addEventListener('visibilitychange',()=>{if (document.hidden) pause();});
  matchMedia('(orientation:portrait) and (any-pointer:coarse)').addEventListener('change',pause);
  return {
    reset,
    enable(mouse) {
      live=true;
      if (mouse && $('capture').checked) {
        try { canvas.requestPointerLock?.()?.catch(()=>{}); } catch { /* Drag remains available. */ }
      }
    },
    disable() {
      live=false;
      reset();
      if (locked) document.exitPointerLock();
    },
    read() {
      return {forward:z+keys.has('KeyW')-keys.has('KeyS'),right:x+keys.has('KeyD')-keys.has('KeyA'),
        fire:fire!=null||keys.has('KeyF')};
    },
  };
}
