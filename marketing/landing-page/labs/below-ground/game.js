import { chamber } from './scene.js';
import { controls } from './controls.js';
import { Mission } from './mission.js';
import { rooms, distance } from './space.js';
import { soundBank } from './sound.js';

const $=id=>document.getElementById(id);
const json=async url=>(await fetch(url)).json();
const text=(id,s)=>{if ($(id).textContent!==s) $(id).textContent=s;};

async function load() {
  const [rules,layout]=await Promise.all([json('../sewer-siege/rules.json'),json('layout.json')]);
  let sound,game,input,live=false,muted=false,started=false,notice=0,flash=0;
  try { sound=soundBank(rules); } catch { $('sound').disabled=true; text('sound','No audio'); }
  const room=await chamber($('view'),id=>sound?.play(id),rules,layout);
  function tell(message) {
    text('notice',message);
    notice=game.time+1.8;
  }
  function event(kind,data) {
    switch (kind) {
      case 'reset': case 'spawn': case 'pose': case 'launch': room[kind](data); break;
      case 'step': room.step(data); if (data) sound?.play('wet'); break;
      case 'sound': {
        const source=game?.source || game?.actors.find(a=>data.startsWith(a.kind+'-'));
        sound?.play(data,game,source?.pos);
        break;
      }
      case 'shot':
        room.shoot(data);
        if (data.actor || data.projectile || data.object) flash=.14;
        break;
      case 'notice': if (started) tell(data); break;
      case 'hurt': tell('Hit · Find cover'); break;
      case 'silence': sound?.stop(); input.reset(); break;
      case 'sustain': {
        const s=rules.weapons[data.id].sound.sustain;
        sound?.play(s.cue,game,null,Math.min(1,(data.age-s.start)/s.fade_in,(s.end-data.age)/s.fade_out),true);
        break;
      }
    }
  }
  game=new Mission(rules,layout,event);
  game.scenery=room.scenery;
  input=controls(room.canvas,game,pause);
  const icons=(id,n)=>Array.from({length:n},()=>$(id).appendChild(new Image()));
  const heads=icons('life',3), hp=icons('health',6);
  for (const icon of hp) icon.src='health.webp';
  let hero;
  const coarse=matchMedia('(any-pointer:coarse)');
  function display() {
    if (hero!==game.hero) {
      hero=game.hero;
      for (const icon of heads) icon.src=hero+'.webp';
    }
    for (const [list,n] of [[hp,game.hp],[heads,game.lives]]) {
      list.forEach((icon,i)=>{
        const opacity=i<n?'1':'0.18';
        if (icon.style.opacity!==opacity) icon.style.opacity=opacity;
      });
    }
    $('life').ariaLabel=game.lives+' lives';
    $('health').ariaLabel=game.hp+' health';
    $('hud').classList.toggle('hurt',game.hp<6 && game.immunity>.7);
    $('aim').classList.toggle('hit',flash>0);
    const n=game.valves, t=game.waypoint, p=game.player, w=rules.weapons[hero];
    text('zone',rooms[game.zone]+'  ·  '+n+'/3');
    const action=['Isolate the intake','Open the bypass','Seal the main','Leave through the gate'][n];
    text('objective',game.saving?'Turning valve…':game.canUse && game.remaining?'Clear threats · '+game.remaining:action);
    const bearing=Math.atan2(t.x-p.x,p.z-t.z)+game.yaw;
    $('bearing').style.transform='rotate('+bearing+'rad)';
    text('meters',Math.ceil(distance(t,p))+' m');
    $('use').hidden=!game.canUse;
    text('use',(coarse.matches?'':'E · ')+'Turn valve '+(n+1));
    $('switch').disabled=!!game.power;
    text('switch',w.name+' ⇄');
    const power=game.power;
    text('special',power?(power.age<0?'Priming ':'Active ')+(Math.ceil(10*(power.age<0?-power.age:w.duration-power.age))/10).toFixed(1):
      (game.queuedSpecial?'Queued':w.special)+' · '+game.charges[hero]);
    $('special').disabled=!!power||game.queuedSpecial;
    text('fire',game.web?'Tear':'Fire');
    $('fire').disabled=game.suppressFire && !game.web;
    if (game.respawn) tell('Life lost · Returning to safety');
    else if (game.web) tell('Webbed · Tap '+(coarse.matches?'Tear':'Fire')+' × '+game.web.left);
    else if (game.time>=notice || $('notice').textContent.startsWith('Webbed')) {
      const a=game.actors.find(a=>a.zone===game.zone && ['Warning','Charge','Aim','Attack'].includes(a.state));
      text('notice',a?({Aim:'Web · Shoot the silk',Charge:'Bolt · Sidestep',Warning:'Move away',Attack:'Dodge'})[a.state]:'');
    }
  }
  function pause() {
    if (!live) return;
    live=false;
    input.disable();
    game.queuedSpecial=false;
    sound?.pause();
    $('cover').hidden=false;
    $('hud').hidden=true;
    text('title',game.won?'Main sealed':game.over?'Game over':'Paused');
    text('brief',rooms[game.zone]+' · '+game.valves+' of 3 valves · '+game.kills+' kills · '+Math.floor(game.time)+' s');
    text('start',game.over?'Play again':'Resume');
    $('restart').hidden=game.over;
  }
  function start(e) {
    if (live) return;
    if (game.over || e.target.id==='restart') {
      sound?.stop();
      started=false;
      game.restart();
      room.render(game,0);
    }
    if (!started || !game.time) tell('Follow the compass to valve 1');
    live=started=true;
    $('cover').hidden=true;
    $('hud').hidden=false;
    sound?.resume();
    input.enable(e.pointerType==='mouse' || !coarse.matches);
    display();
  }
  $('pause').onclick=pause;
  $('start').onclick=$('restart').onclick=start;
  $('sound').onclick=()=>{
    muted=!muted;
    sound?.mute(muted);
    text('sound',muted?'Sound off':'Sound on');
    $('sound').setAttribute('aria-pressed',String(!muted));
  };
  let previous=0,slow=0,size='';
  function animate(now) {
    const elapsed=Math.min(.1,(now-previous)/1000);
    previous=now;
    if (live) {
      slow=elapsed>.042?slow+1:Math.max(0,slow-2);
      if (slow>30) { room.reduce(); slow=0; }
      flash-=elapsed;
      const buttons=input.read();
      for (let left=elapsed;left>0;left-=1/60) game.step(Math.min(left,1/60),buttons);
      const swarm=game.actors.find(a=>a.kind==='sewer-fly-swarm' && a.hp && a.zone===game.zone);
      sound?.play('buzz',game,swarm?.pos,swarm?.awake ? .75 : 0,true);
      sound?.play('steam',game,{x:5,z:-6.6},game.valves===0 ? .4 : 0,true);
      sound?.play('room',game,{x:-5,z:-56},game.valves<3?1:0,true);
      display();
    }
    const next=room.canvas.width+':'+room.canvas.height;
    if (live || size!==next) room.render(game,live?elapsed:0);
    size=next;
    if (game.over) pause();
    requestAnimationFrame(animate);
  }
  room.render(game,0);
  text('start','Enter sewer');
  $('start').disabled=false;
  requestAnimationFrame(animate);
}
load().catch(error=>{
  console.error(error);
  text('start','Unavailable');
  text('brief','Check the connection and reload with WebGL 2 enabled.');
});
