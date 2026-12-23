import { Battle, waves } from './battle.js';
import { chamber } from './scene.js';
import { soundBank } from './sound.js';

const $ = id => document.getElementById(id);
const pointer = {x:0,y:0};
const clamp = n=>Math.max(-1,Math.min(1,n));

async function load() {
  const rules = await (await fetch('rules.json')).json();
  const [sound,room] = await Promise.all([
    soundBank(rules.cues).catch(()=>null),
    chamber($('view'), pointer, id=>sound?.play(id), rules),
  ]);
  if (!sound) {
    $('sound').textContent = 'No audio';
    $('sound').disabled = true;
  }
  let battle, live = false, muted = false, alertTime = 0, hitTime = 0, pressed = false;
  const keys = new Set();
  function tell(text) {
    $('alert').textContent = text;
    alertTime = 1.4;
  }
  function event(type,data) {
    switch (type) {
      case 'launch': room.launch(data); break;
      case 'spawn': room.spawn(data); break;
      case 'pose': room.pose(data); break;
      case 'shot':
        room.shoot(data);
        if (data.actor || data.projectile || data.object) hitTime = .12;
        break;
      case 'hurt': tell('Hit!  −1 HP'); break;
      case 'sound': sound?.play(data); break;
      case 'notice': tell(data); break;
      case 'sustain': {
        const s = rules.weapons[data.id].sound.sustain;
        sound?.sustain(s.cue,Math.min(1,(data.age-s.start)/s.fade_in,(s.end-data.age)/s.fade_out));
        break;
      }
    }
  }
  function display() {
    $('hp').textContent = battle.hp;
    $('wave').textContent = (battle.wave+1)+' / '+waves.length;
    $('score').textContent = battle.score;
    $('hud').querySelector('progress').value = battle.hp;
    $('vignette').classList.toggle('hurt',battle.immunity>.74);
    $('aim').classList.toggle('hit',hitTime>0);
    $('aim').hidden = !live;
    $('aim').style.left = (pointer.x+1)*50+'%';
    $('aim').style.top = (1-pointer.y)*50+'%';
    for (const id of ['sean','tony']) {
      $(id).setAttribute('aria-pressed',String(battle.hero===id));
      $(id).disabled = !live || !!battle.power;
    }
    const w = rules.weapons[battle.hero];
    const p = battle.power;
    let label = w.special;
    if (p?.age<0) label = 'Priming';
    else if (!p && battle.web) label = 'Webbed';
    else if (battle.queuedSpecial) label = 'Queued';
    else if (!p && !battle.charges[battle.hero]) label = 'Empty';
    $('special').querySelector('span').textContent = label;
    const left = p && (p.age<0 ? -p.age : w.duration-p.age);
    $('special').querySelector('b').textContent = p ? (Math.ceil(left*10)/10).toFixed(1) : battle.charges[battle.hero];
    $('special').classList.toggle('pending',battle.queuedSpecial);
    $('special').disabled = !live || !!p || battle.queuedSpecial;
    $('fire').textContent = battle.web?'Tear':'Fire';
    $('fire').disabled = !live || (!battle.web && battle.suppressFire);
    $('pause').disabled = !live;
  }

  function stop() {
    live = pressed = false;
    battle.queuedSpecial = false;
    drag = null;
    keys.clear();
    sound?.pause();
    $('cover').hidden = false;
    $('title').textContent = battle.won?'Room secured':battle.over?'Game over':'Paused';
    $('brief').textContent = 'Wave '+(battle.wave+1)+' of '+waves.length+' · '+battle.score+' points';
    $('start').textContent = battle.over?'Play again':'Resume';
    $('alert').textContent = '';
    display();
    $('start').focus({preventScroll:true});
  }
  function start() {
    if (battle.over) {
      sound?.stop();
      room.reset();
      battle.reset();
      pointer.x = pointer.y = 0;
    }
    sound?.resume();
    live = true;
    $('cover').hidden = true;
    if (!battle.clock || battle.clock<0) tell('Wave '+(battle.wave+1)+' / '+waves.length);
    display();
    $('view').focus({preventScroll:true});
  }
  $('sound').onclick = ()=>{
    muted = !muted;
    sound?.mute(muted);
    if (live) sound?.resume();
    $('sound').setAttribute('aria-pressed', String(!muted));
    $('sound').textContent = muted?'Sound off':'Sound on';
  };
  $('start').onclick = start;
  $('pause').onclick = stop;
  function select(id) {
    if (!live) return;
    if (id) battle.equip(id);
    else battle.special();
    display();
    $('view').focus({preventScroll:true});
  }
  for (const id of ['sean','tony']) $(id).onclick = ()=>select(id);
  $('special').onclick = ()=>select();
  let drag;
  function move(e) {
    if (!live) return;
    const r = room.canvas.getBoundingClientRect();
    if (e.pointerType==='mouse') {
      pointer.x = clamp(2*(e.clientX-r.left)/r.width-1);
      pointer.y = clamp(1-2*(e.clientY-r.top)/r.height);
    } else if (drag?.id===e.pointerId) {
      pointer.x = clamp(drag.x+2.6*(e.clientX-drag.left)/r.width);
      pointer.y = clamp(drag.y-2.6*(e.clientY-drag.top)/r.height);
    }
  }
  function press(e) {
    if (!live || e.button!==0) return;
    e.currentTarget.setPointerCapture(e.pointerId);
    if (e.currentTarget===room.canvas) {
      if (e.pointerType!=='mouse') {
        drag = {id:e.pointerId,left:e.clientX,top:e.clientY,...pointer};
        return;
      }
      move(e);
    }
    pressed = !battle.web;
    battle.trigger();
  }
  function release(e) {
    if (drag?.id===e.pointerId) drag = null;
    else pressed = false;
  }
  room.canvas.onpointermove = move;
  for (const element of [room.canvas,$('fire')]) {
    element.onpointerdown = press;
    element.onpointerup = element.onpointercancel = release;
    element.oncontextmenu = e=>e.preventDefault();
  }
  $('fire').onclick = e=>{if (!e.detail && live) battle.trigger();};
  window.addEventListener('keydown',e=>{
    if (e.ctrlKey || e.altKey || e.metaKey) return;
    const key = e.key.toLowerCase();
    if (key==='p' && !e.repeat) {
      if (live) stop();
      else if (!battle.over) start();
      return;
    }
    if (!live || (key===' ' && e.target.tagName==='BUTTON')) return;
    if (key===' ' || key.startsWith('arrow')) e.preventDefault();
    if (e.repeat) return;
    keys.add(key);
    if (key==='1' || key==='2') select(key==='1'?'sean':'tony');
    if (key==='k') select();
    if (key===' ') battle.trigger();
  });
  window.addEventListener('keyup',e=>keys.delete(e.key.toLowerCase()));
  window.addEventListener('blur',()=>{if (live) stop();});
  document.addEventListener('visibilitychange',()=>{if(document.hidden && live) stop();});
  if (matchMedia('(pointer:coarse)').matches) {
    $('brief').textContent = 'Drag to aim. Hold Fire with your other thumb. Switch guns and use each special twice.';
  }
  battle = new Battle(rules,event,room.aim,room.aspect);
  $('start').textContent = 'Start siege';
  $('start').disabled = false;
  $('alert').textContent = '';
  display();
  const viewSize = ()=>room.canvas.width + ':' + room.canvas.height;
  let previousFrame, previous = 0, slow = 0;
  function animate(now) {
    const elapsed = Math.min(.1,(now-previous)/1000);
    previous = now;
    if (live) {
      slow = elapsed>.042?slow+1:Math.max(0,slow-2);
      if (slow>=32) { room.reduce(); slow=0; }
      pointer.x = clamp(pointer.x + (keys.has('arrowright')-keys.has('arrowleft'))*elapsed*1.5);
      pointer.y = clamp(pointer.y + (keys.has('arrowup')-keys.has('arrowdown'))*elapsed*1.5);
      alertTime -= elapsed;
      hitTime -= elapsed;
      if (alertTime<=0) $('alert').textContent = '';
      let left = elapsed;
      while (left>0) {
        const dt = Math.min(1/60,left);
        battle.step(dt,pressed || keys.has(' '));
        left -= dt;
      }
      sound?.sustain('buzz',battle.actors.some(a=>a.hp && a.kind==='sewer-fly-swarm')?1:0);
      if (battle.web) tell('Webbed! Tap Tear × '+battle.web.left);
      else if ($('alert').textContent.startsWith('Webbed!')) tell('Released');
      if (alertTime<=0) {
        const threat = battle.actors.find(a=>a.hp && ['Attack','Charge','Aim','Warning'].includes(a.state));
        if (threat) $('alert').textContent = rules.roster[threat.kind].name+' · '+
          ({Charge:'Shoot the bolts',Aim:'Shoot the web',Warning:threat.form?.replace('_',' ') || 'Dive',Attack:'Incoming'})[threat.state];
      }
      display();
      if (battle.over) stop();
    }
    if (live || previousFrame !== viewSize()) room.render(battle,live?elapsed:0);
    previousFrame = viewSize();
    requestAnimationFrame(animate);
  }
  requestAnimationFrame(animate);
}
load().catch(error=>{
  console.error(error);
  $('start').textContent = 'Unable to load';
  $('brief').textContent = 'Check the connection and reload in a WebGL 2 browser.';
});
