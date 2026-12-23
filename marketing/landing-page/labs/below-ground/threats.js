import { bug, fly, forms, valve } from '../sewer-siege/opponents.js';
import { clamp, distance, eye, mix } from './space.js';

const chest=p=>({...p,y:p.y+1.1});
function mouth(a) {
  const web=a.kind===bug;
  const r=web ? .93 : .897;
  return {x:a.pos.x+r*Math.sin(a.yaw),y:a.pos.y+(web?-.65:.704),z:a.pos.z+r*Math.cos(a.yaw)};
}
function shoot(game,a) {
  const origin=mouth(a),goal=a.lock;
  const range=Math.hypot(goal.x-origin.x,goal.y-origin.y,goal.z-origin.z);
  const web=a.kind===bug;
  const shot={owner:a,origin,pos:{...origin},goal,web,age:0,duration:Math.max(.25,range/(web?4.8:4.4))};
  if (!game.map.clear(chest(a.pos),origin) && !web) return;
  game.shots.push(shot);
  game.emit('launch',shot);
}

export function incoming(game,dt) {
  for (const s of game.shots) {
    if (s.dead) continue;
    s.age+=dt;
    const next=mix(s.origin,s.goal,Math.min(1,s.age/s.duration));
    if (!game.map.clear(s.pos,next,.09)) { s.dead=true; continue; }
    s.pos=next;
    const p=game.player;
    if (distance(p,next)<.48 && next.y>=p.y && next.y<p.y+1.85) {
      s.dead=true;
      if (!s.web) {
        game.emit('sound','sputtervalve-impact');
        game.hurt(s.owner);
      } else if (s.owner.hp && !game.web && !game.immunity && !game.respawn) {
        game.web={owner:s.owner,left:6};
        game.emit('sound','devil-spider-attach');
        game.enter(s.owner,'Haul',2.8,'haul');
      }
    }
  }
  game.shots=game.shots.filter(s=>!s.dead && s.age<s.duration);
}

export function advance(game,a,dt) {
  const p=a.pos, hero=game.player, gap=distance(p,hero);
  const widow=a.kind==='spider', swarm=a.kind===fly, flush=a.kind==='toilet';
  const source=flush||widow?chest(p):swarm?p:{...p,y:p.y+(a.kind===bug?-.65:.704)};
  const sight=game.zone===a.zone && game.map.clear(source,eye(hero),.08);
  if (!a.awake) {
    const range=widow?17:a.kind===bug?10:swarm?9:13;
    if (!sight || gap>range) return;
    game.wake(a);
  }
  a.age+=dt;
  a.clock+=dt;
  a.hurt=Math.max(0,a.hurt-dt);
  const done=a.age>=a.duration, t=Math.min(1,a.age/a.duration);
  const enter=(state,time,cue)=>game.enter(a,state,time,cue);
  function beat(name,period) {
    if (a.age>=a.beat) { game.emit('sound',a.kind+'-'+name); a.beat+=period; }
  }
  if (!['Warning','Attack','Dive','Fire','Charge','Aim','Launch','Recovery'].includes(a.state)) {
    const turn=Math.atan2(hero.x-p.x,hero.z-p.z)-a.yaw;
    a.yaw+=clamp(Math.atan2(Math.sin(turn),Math.cos(turn)),-dt*5,dt*5);
  }
  if (flush) {
    if (a.state==='Attack') {
      if (done) {
        if (sight && gap<2.2 && hero.y<.8 && distance(hero,a.lock)<1.15) game.hurt(a);
        enter('Idle',1.15);
      }
      return;
    }
    if (a.state==='Idle' && !done) return;
    if (a.state==='Jump') {
      p.y=4*t*(1-t);
      if (done) enter('Walk',3,'land');
    } else if (gap<=2.1 && sight) {
      a.lock={...hero};
      enter('Attack',.8);
      return;
    } else if (a.state==='Idle') enter('Walk',2);
    else if (done && sight) enter('Jump',1,'hop');
    if (a.state==='Walk') beat('step',.38);
    const goal=sight?hero:a.home, d=distance(p,goal);
    if (d>(sight?1.6:.2)) {
      const step=dt*2.3/d;
      const ground={...p,y:0};
      game.map.move(ground,(goal.x-p.x)*step,(goal.z-p.z)*step,.72);
      p.x=ground.x;
      p.z=ground.z;
    }
    return;
  }
  if (a.kind===valve || a.kind===bug) {
    const web=a.kind===bug;
    switch (a.state) {
      case 'Idle':
        if (sight && done) {
          if (web) { a.direction*=-1; enter('Crawl',.5,'rustle'); }
          else { a.lock=chest(hero); enter('Charge',.55,'charge'); }
        }
        break;
      case 'Crawl':
        beat('crawl',.5);
        p.x+=a.direction*dt*.7;
        if (done) { a.lock=chest(hero); enter('Aim',.7,'aim'); }
        break;
      case 'Charge': case 'Aim':
        if (done) {
          a.left=web?1:1+a.volley++%3;
          enter(web?'Launch':'Fire',web?.34:.18,web?'launch':'fire');
          shoot(game,a);
        }
        break;
      case 'Fire':
        if (done) {
          if (--a.left) { enter('Fire',.18,'fire'); shoot(game,a); }
          else enter('Vent',.72,'vent');
        }
        break;
      case 'Launch': case 'Vent': if (done) enter('Idle',web?1.16:1.3); break;
      case 'Haul':
        if (a.age>=2 && !a.beat) beat('hunger',3);
        if (done) { game.web=null; game.hurt(a); enter('Idle',1.5); }
        break;
    }
    return;
  }

  if (widow && ['Flight','Dive','Recovery'].includes(a.state)) beat('wingbeat',.25);
  switch (a.state) {
    case 'Idle': case 'Hover':
      if (done && sight) enter(swarm?'Move':'Flight',swarm?1:1.7);
      break;
    case 'Flight': case 'Move': {
      const r=swarm?.45:1.35;
      const next=mix(a.origin,{x:a.home.x*.65,y:swarm?2.3:4.2,z:a.home.z+2},t);
      if (game.map.clear(p,next,r)) Object.assign(p,next);
      if (done && sight) {
        a.lock={...hero,y:swarm?hero.y+1.2:.2};
        a.departure={...p};
        enter('Warning',swarm?.8:.65,widow?'warning':null);
      }
      break;
    }
    case 'Warning':
      if (swarm) a.morph=Math.min(1,a.age/.65);
      if (done) {
        a.landed=false;
        enter(swarm?'Attack':'Dive',swarm?Math.max(.6,distance(p,a.lock)/2.8):.8,widow?'attack':null);
      }
      break;
    case 'Dive': case 'Attack': {
      const next=mix(a.origin,a.lock,t);
      const radius=swarm?.35:1;
      const probe=q=>swarm?q:chest(q);
      const safe=game.map.clear(probe(p),probe(next),radius) && game.map.floor(next.x,next.z,radius)<=next.y;
      if (safe) Object.assign(p,next);
      if (!a.landed && distance(p,hero)<(swarm?.87:1.55) && p.y<hero.y+1.9 && p.y+1.1>hero.y && sight) {
        game.hurt(a);
        a.landed=true;
      }
      if (!safe || done) {
        if (swarm) enter('Reform',.65);
        else if (safe) enter('Land',.125,'contact');
        else enter('Recovery',1);
      }
      break;
    }
    case 'Land':
      p.y=.2*(1-t);
      if (done) enter('Scuttle',1.2,'land');
      break;
    case 'Scuttle':
      beat('scuttle',.25);
      game.map.move(p,dt*(p.x>0?-.95:.95),0,1.2);
      if (done) enter('Takeoff',.2,'takeoff');
      break;
    case 'Takeoff': if (done) enter('Recovery',1); break;
    case 'Recovery': case 'Reform':
      if (swarm) a.morph=1-t;
      // Retrace the clear approach before climbing home, even after a blocked lunge.
      const top=a.departure;
      const next=t<.7?mix(a.origin,top,t/.7):mix(top,a.home,(t-.7)/.3);
      const radius=swarm?.35:1;
      const probe=q=>swarm?q:chest(q);
      if (game.map.clear(probe(p),probe(next),radius)) Object.assign(p,next);
      if (done) {
        if (swarm) a.form=forms[(forms.indexOf(a.form)+1)%forms.length];
        enter(swarm?'Idle':'Hover',1);
      }
      break;
  }
}
