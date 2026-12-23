import { advanceOpponent, advanceShots, bug, fly, mount, struggle, valve } from './opponents.js';

// Lab units are metres. The stationary camera replaces the moving hero with a fixed attack target.
export const waves = [
  [[0,'toilet',-.35],[2.4,'toilet',.45]],
  [[0,'spider',.55],[2.8,'toilet',-.55]],
  [[0,'toilet',.6],[1.1,'toilet',-.48],[2.1,'spider',.35],[5,'toilet',-.15]],
  [[0,valve,-.59],[1.3,valve,.52,'ceiling'],[2.5,'toilet',.1]],
  [[0,fly,-.4,'sword'],[1.9,fly,.5,'arrow'],[4,fly,-.5,'spear'],[6,fly,.45,'spiked_mace']],
  [[0,bug,-.4],[1.5,'toilet',.54],[3.5,valve,.68]],
  [[0,valve,.45,'ceiling'],[1,'spider',-.57],[2.8,fly,.45,'arrow'],[4.4,'toilet',-.3]],
  [[0,bug,.5],[1,valve,-.55],[2,'toilet',.35],[3.8,fly,-.32,'spiked_mace'],[5,'spider',.47]],
];
const clamp = (n, max) => Math.max(-max, Math.min(max, n));
export class Battle {
  constructor(rules, emit, aim, aspect) {
    this.rules = rules;
    this.emit = emit;
    this.aim = aim;
    this.aspect = aspect;
    this.reset();
  }

  reset() {
    this.wave = this.score = this.cooldown = this.immunity = this.switchTime = 0;
    this.hp = 6;
    this.over = this.won = false;
    this.hero = 'sean';
    this.queuedSpecial = false;
    this.power = null;
    this.charges = Object.fromEntries(Object.entries(this.rules.weapons).map(([id,w]) => [id,w.charges]));
    this.actors = [];
    this.web = null;
    this.shots = [];
    this.enterWave();
  }

  enterWave() {
    this.clock = -.8;
    this.next = 0;
    this.breakTime = 0;
    this.emit('notice', 'Wave ' + (this.wave + 1) + ' / ' + waves.length);
  }

  equip(id) {
    if (this.over || this.power || this.hero === id || !this.rules.weapons[id]) return;
    this.queuedSpecial = false;
    this.hero = id;
    this.switchTime = .29;
  }

  special() {
    if (this.power || this.over || this.queuedSpecial) return;
    if (this.web) return this.emit('notice','Webbed! Tap Tear × '+this.web.left);
    const weapon = this.rules.weapons[this.hero];
    if (!this.charges[this.hero]) {
      this.emit('notice',weapon.special+' · No charges left');
      return this.emit('sound','hud-empty');
    }
    if (this.switchTime) {
      this.queuedSpecial = true;
      return;
    }
    this.charges[this.hero]--;
    this.power = {id:this.hero, age:-weapon.intro.duration, tick:0};
    this.emit('notice','Priming '+weapon.special);
    this.emit('intro',this.hero);
  }

  advancePower(dt) {
    const p = this.power;
    const w = this.rules.weapons[p.id];
    const previous = p.age;
    p.age += dt;
    if (w.duration-p.age < 1e-8) p.age = w.duration;
    if (previous < 0 && p.age >= 0) {
      this.emit('notice',p.id==='tony'?'Jet active · Aim to spray':'Rain active · Keep firing');
    }
    for (const event of w.intro.events) {
      const at = event.time - w.intro.duration;
      if (previous < at && p.age >= at) this.emit('sound',event.cue);
    }
    for (const event of w.sound.events) {
      if (previous < event.time && p.age >= event.time) this.emit('sound', event.cue);
    }
    this.emit('sustain', p);
    while ((p.tick + 1) * w.tick <= p.age + 1e-8) {
      p.tick++;
      if (p.id === 'sean') {
        for (const actor of this.actors) this.hit(actor,w.power);
      } else this.fire(true);
    }
    if (p.age >= w.duration) {
      this.power = null;
      this.emit('endPower');
    }
    return previous < 0;
  }

  enter(a, state, duration, cue) {
    a.state = state;
    a.age = 0;
    a.duration = duration;
    a.beat = 0;
    a.origin = {...a.pos};
    if (cue) this.emit('sound',a.kind + '-' + cue);
    this.emit('pose', a);
  }

  spawn([,kind,lane,variant]) {
    const hp = this.rules.roster[kind].hp;
    const a = {kind, lane, hp, max:hp, age:0, clock:0, pos:{x:lane*4.7,y:0,z:-9}, hurt:0};
    a.ceiling = variant==='ceiling';
    this.actors.push(a);
    this.emit('spawn', a);
    mount(this,a,variant);
    if (kind === 'toilet') this.enter(a,'Walk',2,'arrival');
    if (kind === 'spider') {
      a.pos.y = 2.25;
      this.enter(a,'Flight',1.7,'arrival');
    }
  }

  hit(a, damage) {
    if (!a.hp) return;
    a.hp = Math.max(0,a.hp-damage);
    a.hurt = .12;
    this.emit('sound',a.kind + (a.hp ? '-hit' : '-death'));
    if (a.hp) return;
    this.score += Math.ceil(a.max / 10) * 10;
    if (this.web?.owner===a) this.web = null;
    if (a.kind===bug) this.shots = this.shots.filter(s=>s.owner!==a);
    a.deathDuration = a.kind===bug ? .83 : a.kind===valve ? .79 : a.kind===fly ? .64 : 1.4;
    const falls = a.pos.y > .01 && a.kind!==fly && a.kind!==valve;
    this.enter(a, falls ? 'Fall' : 'Death', a.deathDuration);
    this.emit('kill', a);
  }

  get suppressFire() {
    return !!this.power && (this.power.id === 'tony' || this.power.age < 0);
  }

  trigger() {
    if (this.web) struggle(this);
    else this.fire();
  }

  fire(jet = false) {
    if (this.web && !jet) return;
    if (this.over || (!jet && (this.cooldown || this.switchTime || this.suppressFire))) return;
    const weapon = this.rules.weapons[this.hero];
    if (!jet) {
      this.cooldown = weapon.interval;
      this.emit('sound',this.hero);
    }
    const result = this.aim(jet);
    this.emit('shot',result);
    if (result.projectile) {
      result.projectile.dead = true;
      this.emit('sound',result.projectile.web ? 'devil-spider-tear':'sputtervalve-impact');
    }
    if (result.actor) this.hit(result.actor,jet ? weapon.power : weapon.damage);
  }

  hurt(a) {
    if (this.immunity || this.over) return;
    this.immunity = 1;
    this.hp--;
    this.emit('hurt', a);
    if (this.hp === 0) { this.over = true; this.queuedSpecial = false; }
  }

  stepActor(a,dt) {
    a.age += dt;
    a.clock += dt;
    a.hurt = Math.max(0,a.hurt-dt);
    const p = a.pos, o = a.origin;
    const t = Math.min(1,a.age / a.duration);
    const beat = (name, period) => {
      if (a.age < a.beat) return;
      this.emit('sound',a.kind + '-' + name);
      a.beat += period;
    };
    if (!a.hp) {
      if (a.state === 'Fall') {
        p.y = Math.max(0, o.y - 6*a.age*a.age);
        if (!p.y) this.enter(a,'Death',a.deathDuration);
      } else if (a.state === 'Death' && t === 1) this.enter(a,'Remains',1.7);
      return;
    }
    if (a.kind === 'toilet') {
      switch (a.state) {
        case 'Walk':
          beat('step',.38);
          p.z += dt * 2.3;
          if (p.z >= 2.65) this.enter(a,'Attack',.8);
          else if (t === 1) this.enter(a,'Jump',1,'hop');
          break;
        case 'Jump':
          p.y = 4 * t * (1-t);
          p.z += dt * 2.3;
          if (t === 1) this.enter(a,'Walk',3,'land');
          break;
        case 'Attack':
          p.z = o.z + .55 * Math.sin(Math.PI*t);
          if (t === 1) {
            this.hurt(a);
            this.enter(a,'Idle',1.15);
          }
          break;
        case 'Idle': if (t === 1) this.enter(a,'Attack',.8); break;
      }
    } else if (a.kind === 'spider') {
      if (['Flight','Dive','Recovery'].includes(a.state)) beat('wingbeat',.25);
      switch (a.state) {
        case 'Flight':
          p.z = o.z + 3 * t;
          if (t === 1) this.enter(a,'Warning',.65,'warning');
          break;
        case 'Warning': if (t === 1) this.enter(a,'Dive',.8,'attack'); break;
        case 'Dive':
          p.z = o.z + (2-o.z)*t;
          p.y = o.y * (1-t) + .2*t;
          p.x = o.x*(1-t);
          if (t === 1) {
            this.hurt(a);
            this.enter(a,'Land',.125,'contact');
          }
          break;
        case 'Land':
          p.y = .2*(1-t);
          if (t === 1) this.enter(a,'Scuttle',1.2,'land');
          break;
        case 'Scuttle':
          beat('scuttle',.25);
          p.x = -.95*Math.sign(a.lane)*t;
          if (t === 1) this.enter(a,'Takeoff',.2,'takeoff');
          break;
        case 'Takeoff': if (t === 1) this.enter(a,'Recovery',1); break;
        case 'Recovery':
          p.x = o.x - a.lane * 2 * t;
          p.z = o.z - 11*t;
          p.y = 2.25*t;
          if (t === 1) {
            a.lane *= -1;
            this.enter(a,'Hover',1);
          }
          break;
        case 'Hover': if (t === 1) this.enter(a,'Flight',1.7); break;
      }
    } else advanceOpponent(this,a,dt);
    // Keep the full attack lane within a narrow phone's view as the monster closes.
    p.x = clamp(p.x, Math.min(5, (6-p.z) * this.aspect() * .4));
  }

  step(dt, held) {
    if (this.over) return;
    this.switchTime = Math.max(0,this.switchTime-dt);
    this.cooldown = Math.max(0,this.cooldown-dt);
    if (this.power && this.advancePower(dt)) return;
    this.immunity = Math.max(0,this.immunity-dt);
    this.clock += dt;
    const plan = waves[this.wave];
    if (this.next < plan.length && this.clock >= plan[this.next][0]) this.spawn(plan[this.next++]);
    if (held && !this.queuedSpecial) this.fire();
    for (const a of this.actors) this.stepActor(a,dt);
    advanceShots(this,dt);
    // Honour one press at the end of this switch, after resolving capture and lethal hits.
    if (this.web || this.over) this.queuedSpecial = false;
    if (this.queuedSpecial && !this.switchTime) {
      this.queuedSpecial = false;
      this.special();
    }
    this.actors = this.actors.filter(a => a.state !== 'Remains' || a.age < a.duration);
    if (!this.over && this.next === plan.length && !this.actors.some(a=>a.hp) && !this.power && !this.shots.length) {
      if (!this.breakTime) this.emit('notice','Wave clear');
      this.breakTime += dt;
      if (this.breakTime >= 2.25) {
        if (this.wave + 1 === waves.length) this.won = this.over = true;
        else { this.wave++; this.enterWave(); }
      }
    }
  }
}
