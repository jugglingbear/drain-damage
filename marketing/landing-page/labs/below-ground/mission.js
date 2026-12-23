import { Battle } from '../sewer-siege/battle.js';
import { bug, fly, valve } from '../sewer-siege/opponents.js';
import { Space, along, clamp, direction, distance, district, eye, mix, point } from './space.js';
import { advance, incoming } from './threats.js';

const bodies = {
  toilet:[.85,.82], spider:[.95,1.08], [bug]:[-.72,.87], [valve]:[.92,.76], [fly]:[0,.92],
};
const reach = 2.2;
export function center(a) {
  return {...a.pos,y:a.pos.y+bodies[a.kind][0]};
}

export class Mission extends Battle {
  constructor(rules,layout,emit) {
    super(rules,emit);
    this.rooms=Object.values(layout);
    this.map=new Space(this.rooms.flatMap(room=>Object.values(room.boxes)));
    this.aim=boost=>this.trace(boost);
    this.restart();
  }

  restart() {
    super.reset();
    this.lives=3;
    this.time=this.kills=this.valves=this.gate=this.stride=this.saving=0;
    this.supply=false;
    this.map.open=false;
    this.place(0);
    this.emit('reset');
    const [pump,junction,vault]=this.rooms.map(r=>r.anchors);
    for (const [zone,kind,where] of [
      [0,'toilet',pump.flushfiend],[1,valve,junction.sentry],[1,fly,junction.swarm],[1,bug,junction.cuddlebug],
      [2,'spider',vault.widow],[2,'toilet',vault.flushfiend],[2,fly,vault.swarm],
    ]) {
      const hp=this.rules.roster[kind].hp;
      const a={zone,kind,hp,max:hp,pos:point(where),home:point(where),age:0,clock:0,hurt:0,
        yaw:0,volley:0,form:'sword',morph:0,direction:1,awake:false};
      this.actors.push(a);
      this.emit('spawn',a);
      this.enter(a,'Idle',1);
    }
  }

  place(zone) {
    this.player=point([[0,0,4],[0,0,-12],[0,0,-34]][zone]);
    this.yaw=this.pitch=this.vertical=this.respawn=this.cooldown=this.switchTime=0;
    this.queuedSpecial=false;
    this.immunity=2;
    this.hp=6;
    this.grounded=true;
    for (const [id,w] of Object.entries(this.rules.weapons)) this.charges[id]=w.charges;
    this.web=this.power=null;
    this.shots=[];
  }

  get zone() { return district(this.player.z); }
  get target() { return this.valves===3?point([0,1.5,-61]):point(this.rooms[this.valves].wheel); }
  get waypoint() {
    const t=this.target, p=this.player;
    if (this.valves===3 || this.canUse) return t;
    // Point at the approaches, not through the solid wall beside the supply loop.
    if (this.valves===1 && p.x<8 && p.z<-14) {
      const z=p.z<-22?-27.8:-18.5;
      return {x:10,y:1.42,z};
    }
    if (p.x>8 && p.z<-17 && p.z>-29 && this.valves!==1) return {x:7,y:1.42,z:-27.8};
    if (p.z>t.z) {
      for (const z of [-10,-32]) if (t.z<z && p.z>z-4) return {x:0,y:1.42,z:z-4.5};
    } else {
      for (const z of [-32,-10]) if (t.z>z && p.z<z) return {x:0,y:1.42,z:z+.5};
    }
    return t;
  }
  get wet() {
    const {x,z}=this.player;
    return this.rooms[this.zone].water.some(([l,r,n,s])=>x>=l && x<=r && z>=n && z<=s);
  }
  get remaining() { return this.actors.filter(a=>a.zone===this.valves && a.hp).length; }
  get canUse() {
    if (this.valves===3 || this.saving || this.web || this.respawn) return false;
    const p=eye(this.player), goal=this.target;
    const offset=Math.atan2(p.x-goal.x,p.z-goal.z)-this.yaw;
    return distance(p,goal)<reach && Math.cos(offset)>.45 && this.map.clear(p,{...goal,z:goal.z+.18});
  }
  use() {
    if (this.over || !this.canUse || this.power?.age<0) return;
    if (this.remaining) return this.emit('notice','Clear this room first');
    this.saving=1.5;
    this.emit('sound','latch');
  }
  jump() {
    if (!this.grounded || this.over || this.respawn || this.web || this.power?.age<0) return;
    this.vertical=5.9;
    this.grounded=false;
  }
  hurt(a) {
    if (this.respawn || this.immunity || this.over) return;
    super.hurt(a);
    if (this.hp) return;
    this.lives--;
    this.over=this.lives===0;
    this.respawn=this.over?0:1.8;
    this.power=this.web=null;
    this.saving=0;
    this.emit('silence');
  }
  hit(a,damage) {
    // Rain covers the occupied room, never enemies waiting beyond its doorway.
    if (!a.hp || (this.raining && a.zone!==this.zone)) return;
    if (!a.awake) this.wake(a);
    this.source=a;
    super.hit(a,damage);
    this.source=null;
    if (!a.hp) this.kills++;
  }
  wake(a) {
    a.awake=true;
    this.enter(a,a.kind==='spider'?'Hover':'Idle',a.kind==='spider'?1.8:1,'arrival');
    if (a.kind==='spider') this.emit('notice','Overhead · Hallowed Widow');
  }
  trace(boost=false) {
    const p=eye(this.player), d=direction(this.yaw,this.pitch);
    let max=this.map.trace(p,d), actor, projectile;
    const result=this.scenery?.(p,d,max);
    if (result) max=result.distance;
    function nearer(q,r) {
      const x=q.x-p.x,y=q.y-p.y,z=q.z-p.z;
      const forward=x*d.x+y*d.y+z*d.z;
      const inner=r*r-(x*x+y*y+z*z-forward*forward);
      if (inner<0 || forward<0) return false;
      const dist=Math.max(.05,forward-Math.sqrt(inner));
      if (dist>=max) return false;
      max=dist;
      return true;
    }
    for (const a of this.actors) {
      if (a.hp && this.map.clear(p,center(a)) && nearer(center(a),bodies[a.kind][1]+(boost?.3:0))) actor=a;
    }
    for (const s of this.shots) if (!s.dead && nearer(s.pos,boost?.68:.38)) projectile=s;
    return {actor:projectile?null:actor,projectile,object:actor||projectile?null:result?.object,end:along(p,d,max),boost};
  }

  walk(dt,{forward=0,right=0}) {
    const p=this.player;
    const run=(this.web?0:this.wet?2.35:3.1)*dt/Math.max(1,Math.hypot(forward,right));
    const dx=run*(right*Math.cos(this.yaw)-forward*Math.sin(this.yaw));
    const dz=-run*(right*Math.sin(this.yaw)+forward*Math.cos(this.yaw));
    const before={...p};
    this.map.move(p,dx,dz,.46);
    for (const a of this.actors) {
      if (!a.hp || a.kind===fly || a.pos.y>p.y+1.8 || a.pos.y+1.7<p.y) continue;
      if (distance(p,a.pos)<1.08 && distance(p,a.pos)<distance(before,a.pos)) Object.assign(p,before);
    }
    const ground=this.map.floor(p.x,p.z,.46);
    this.vertical-=16*dt;
    p.y=Math.max(ground,p.y+this.vertical*dt);
    if (p.y===ground) {
      if (!this.grounded || (this.stride+=distance(p,before))>1.4) {
        this.stride=0;
        this.emit('step',this.wet);
      }
      this.vertical=0;
    }
    this.grounded=p.y===ground;
    if (!this.supply && distance(p,point(this.rooms[1].anchors.supply))<1.2 && this.hp<6) {
      this.hp=6;
      this.supply=true;
      this.emit('notice','First aid · Health restored');
      this.emit('sound','latch');
    }
  }

  step(dt,input={}) {
    if (this.over) return;
    this.time+=dt;
    if (this.respawn) {
      this.respawn=Math.max(0,this.respawn-dt);
      if (!this.respawn) this.place(Math.min(this.valves,2));
      return;
    }
    this.cooldown=Math.max(0,this.cooldown-dt);
    this.switchTime=Math.max(0,this.switchTime-dt);
    if (this.power) {
      this.raining=this.power.id==='sean';
      const priming=this.advancePower(dt);
      this.raining=false;
      if (priming) return;
    }
    this.immunity=Math.max(0,this.immunity-dt);
    this.walk(dt,input);
    if (input.fire && !this.queuedSpecial) this.fire();
    for (const a of this.actors) {
      this.source=a;
      if (!a.hp) {
        super.stepActor(a,dt);
        const floor=this.map.floor(a.pos.x,a.pos.z,0);
        if (a.pos.y<floor && floor<5) {
          a.pos.y=floor;
          if (a.state==='Fall') this.enter(a,'Death',a.deathDuration);
        }
      } else advance(this,a,dt);
    }
    this.source=null;
    incoming(this,dt);
    this.actors=this.actors.filter(a=>a.state!=='Remains'||a.age<5);
    if (this.web || this.over || this.respawn) this.queuedSpecial=false;
    if (this.queuedSpecial && !this.switchTime) { this.queuedSpecial=false; this.special(); }
    if (this.saving) {
      this.saving=Math.max(0,this.saving-dt);
      if (!this.saving) {
        this.valves++;
        this.emit('sound','flow');
        this.emit('notice',['','Intake isolated · Follow the main','Bypass open · Head for the vault','Main sealed · Exit opening'][this.valves]);
        if (this.valves===3) this.emit('sound','gate');
      }
    }
    if (this.valves===3) this.gate=clamp(this.gate+dt*.6,0,1);
    this.map.open=this.gate>.56;
    if (this.map.open && this.player.z<-60.8) this.over=this.won=true;
  }
}
