// Opening trial on a clear floor, with a stationary target at the centre of the chamber.
export const maxHP = 101.25;
const altitude = 1.42;
const unit = .008; // world units per game pixel
const range = 400 * unit;
const stride = 65 * 1.2 * unit;
const reach = range + stride;
const nearFloor = 30 * unit;

// Clip, seconds, next phase, entry sound. Only the model moves, never the camera rig.
export const phases = {
  Idle: ['Idle', Infinity],
  Hover: ['Hover', Infinity],
  Flight: ['Flight', 1.6, 'Hover'],
  Pursuit: ['Flight', stride / (300 * unit), 'Warning'],
  Warning: ['Warning', .65, 'Dive', 'warning'],
  Dive: ['Dive', .8, 'Landing', 'attack'],
  Landing: ['Land', nearFloor / (240 * unit), 'Scuttle', 'contact'],
  Scuttle: ['Scuttle', 1.2, 'Takeoff', 'land'],
  Takeoff: ['Takeoff', .2, 'Rise', 'takeoff'],
  Rise: ['Recovery', 1, 'Upper pause'],
  'Upper pause': ['Hover', 1, 'Pursuit'],
  Hurt: ['Hurt', .3, 'Idle', 'hit'],
  Falling: ['Hurt', Infinity],
  Death: ['Death', 1, 'Remains'],
  Remains: ['Remains', Infinity],
};

export class Cycle {
  constructor(enter, sound, deathDuration) {
    this.enter = enter;
    this.sound = sound;
    this.deathDuration = deathDuration;
    this.reset();
  }

  reset() {
    this.hp = maxHP;
    this.select('Auto');
    this.sound('arrival');
  }

  select(move) {
    if (!this.hp) return;
    if (move === 'Death') {
      this.damage(this.hp);
      return;
    }
    this.hold = 0;
    this.auto = move === 'Auto';
    this.direction = 1;
    this.start(this.auto ? 'Upper pause' : move);
  }

  start(name) {
    this.name = name;
    this.age = 0;
    this.beat = 0;
    this.duration = name === 'Death' ? this.deathDuration : phases[name][1];
    this.position();
    this.enter(name, phases[name][0], this.duration);
    if (phases[name][3]) this.sound(phases[name][3]);
  }

  position() {
    const t = this.age / this.duration;
    let x = 0, y = 0;
    switch (this.name) {
      case 'Hover': x = this.hold; y = altitude; break;
      case 'Flight': x = (t - .5) * 1.6 * 300 * unit; y = altitude; break;
      case 'Pursuit': x = -reach + stride * t; y = altitude; break;
      case 'Warning': x = -range; y = altitude; break;
      case 'Dive': x = -range * (1 - t); y = altitude + (nearFloor - altitude) * t; break;
      case 'Landing': y = nearFloor * (1 - t); break;
      case 'Scuttle': x = stride * t; break;
      case 'Takeoff': x = stride; break;
      case 'Rise': x = stride + range * t; y = altitude * t; break;
      case 'Upper pause': x = reach; y = altitude; break;
      case 'Falling':
        this.y = Math.max(0, this.drop - .5 * 600 * unit * this.age ** 2);
        return;
      case 'Death': case 'Remains': this.y = 0; return;
    }
    this.x = this.direction * x;
    this.y = y;
  }

  damage(amount = 18) {
    if (!this.hp) return;
    this.hp = Math.max(0, this.hp - amount);
    if (this.hp) {
      this.sound('hit');
      return;
    }
    this.sound('death');
    this.drop = this.y;
    if (this.drop) {
      this.start('Falling');
      this.duration = Math.sqrt(2 * this.drop / (600 * unit));
    } else this.start('Death');
  }

  step(dt) {
    while (dt > 0) {
      const elapsed = Math.min(dt, this.duration - this.age);
      this.age += elapsed;
      dt -= elapsed;
      this.position();
      if (this.age >= this.beat && ['Scuttle','Flight','Pursuit','Dive','Rise'].includes(this.name)) {
        this.sound(this.name === 'Scuttle' ? 'scuttle' : 'wingbeat');
        this.beat += .25;
      }
      if (this.age < this.duration) break;
      let next = phases[this.name][2];
      if (this.name === 'Falling') next = 'Death';
      if (this.name === 'Upper pause') {
        this.direction *= -1;
        if (!this.auto) next = 'Hover';
      }
      if (next === 'Hover') this.hold = this.direction * this.x;
      this.start(next);
    }
  }
}
