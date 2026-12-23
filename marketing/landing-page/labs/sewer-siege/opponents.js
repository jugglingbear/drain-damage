// First Call projectiles commit to the fixed camera on release. Interception replaces sidestepping.
const target = {x:0,y:1.65,z:6};
export const fly = 'sewer-fly-swarm';
export const bug = 'devil-spider';
export const valve = 'sputtervalve';
export const forms = ['sword','arrow','spear','spiked_mace'];

export function mount(game,a,variant) {
  if (a.kind===valve) {
    a.ceiling = variant==='ceiling';
    a.pos.y = a.ceiling ? 6.5 : 0;
    a.pos.z = a.ceiling ? -6.4 : -5;
    a.volley = 0;
    game.enter(a,'Idle',.8,'arrival');
  } else if (a.kind===bug) {
    a.pos.y = 6.5;
    a.pos.z = -5.1;
    a.direction = Math.sign(a.lane);
    game.enter(a,'Crawl',.5,'arrival');
  } else if (a.kind===fly) {
    a.pos.y = 2.45;
    a.pos.z = -4.5;
    a.form = variant || 'sword';
    a.morph = 0;
    game.enter(a,'Move',1);
  }
}

function launch(game,a) {
  const web = a.kind===bug;
  const pos = {...a.pos};
  pos.z += web ? .93 : .897;
  pos.y += web ? -.65 : a.ceiling ? -1.464 : .704;
  const shot = {owner:a,web,pos,origin:{...pos},age:0};
  game.emit('launch',shot);
  const o = shot.origin;
  shot.duration = Math.hypot(o.x,o.y-target.y,o.z-target.z)/(web?4.8:4.4);
  game.shots.push(shot);
}

export function advanceShots(game,dt) {
  for (const s of game.shots) {
    if (s.dead) continue;
    s.age += dt;
    const t = Math.min(1,s.age/s.duration);
    for (const key of ['x','y','z']) s.pos[key] = s.origin[key]*(1-t)+target[key]*t;
    if (t<1) continue;
    s.dead = true;
    if (!s.web) {
      game.emit('sound','sputtervalve-impact');
      game.hurt(s.owner);
    } else if (s.owner.hp && !game.web && !game.immunity) {
      game.web = {owner:s.owner, left:6};
      game.emit('sound','devil-spider-attach');
      game.emit('sound','devil-spider-capture');
      game.enter(s.owner,'Haul',2.8,'haul');
    }
  }
  game.shots = game.shots.filter(s=>!s.dead);
}

export function struggle(game) {
  if (!game.web) return;
  const a = game.web.owner;
  game.web.left--;
  game.emit('sound',game.web.left%2 ? 'devil-spider-struggle':'devil-spider-tear');
  if (!game.web.left) {
    game.web = null;
    game.immunity = 1;
    game.enter(a,'Idle',1.5,'escape');
  }
}

export function advanceOpponent(game,a,dt) {
  const done = a.age>=a.duration;
  if (a.kind===valve) {
    if (a.state==='Idle' && done) game.enter(a,'Charge',.55,'charge');
    else if (a.state==='Charge' && done) {
      // Reproducible 1–3 shot bursts on the two mounts, without synchronizing volleys.
      a.left = 1 + (game.wave + Number(a.ceiling) + a.volley++ * 2)%3;
      game.enter(a,'Fire',.18,'fire');
      launch(game,a);
    } else if (a.state==='Fire' && done) {
      if (--a.left) {
        game.enter(a,'Fire',.18,'fire');
        launch(game,a);
      } else game.enter(a,'Vent',.72,'vent');
    } else if (a.state==='Vent' && done) game.enter(a,'Idle',2.2-.72-.18);
  } else if (a.kind===bug) {
    switch (a.state) {
      case 'Crawl':
        if (!a.beat) {
          game.emit('sound','devil-spider-crawl');
          a.beat = 1;
        }
        a.pos.x += dt*a.direction*.7;
        if (done) game.enter(a,'Aim',.7,'aim');
        break;
      case 'Aim':
        if (done) {
          game.enter(a,'Launch',.34,'launch');
          launch(game,a);
        }
        break;
      case 'Launch': if (done) game.enter(a,'Idle',1.16); break;
      case 'Idle':
        if (done) {
          a.direction *= -1;
          game.enter(a,'Crawl',.5,'rustle');
        }
        break;
      case 'Haul':
        if (a.age>=2 && !a.beat) {
          a.beat = 1;
          game.emit('sound','devil-spider-hunger');
        }
        if (done) {
          game.web = null;
          game.hurt(a);
          game.enter(a,'Idle',1.5);
        }
        break;
    }
  } else if (a.kind===fly) {
    const t = Math.min(1,a.age/a.duration);
    if (a.state==='Attack') {
      a.pos.x = a.origin.x*(1-t);
      a.pos.y = a.origin.y*(1-t)+1.65*t;
      a.pos.z = a.origin.z*(1-t)+3.45*t;
      if (done) {
        game.hurt(a);
        game.enter(a,'Reform',.65);
      }
    } else if (a.state==='Reform') {
      a.morph = 1-t;
      a.pos.z = 3.45-1.4*t;
      if (done) {
        a.form = forms[(forms.indexOf(a.form)+1)%forms.length];
        game.enter(a,'Move',1.6);
      }
    } else {
      a.pos.x += dt*Math.cos(a.clock*2)*1.4;
      a.pos.y += dt*Math.sin(a.clock*3)*.55;
      if (a.state==='Move') {
        a.pos.z -= dt*.7;
        if (done) game.enter(a,'Warning',.8);
      } else {
        a.morph = Math.min(1,a.age/.65);
        if (done) game.enter(a,'Attack',Math.hypot(a.pos.x,a.pos.y-1.65,a.pos.z-3.45)/2.8);
      }
    }
  }
}
