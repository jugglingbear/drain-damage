import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';
import { Mission, center } from '../marketing/landing-page/labs/below-ground/mission.js';
import { distance, eye } from '../marketing/landing-page/labs/below-ground/space.js';

const layout=JSON.parse(readFileSync('marketing/landing-page/labs/below-ground/layout.json'));
const rules=JSON.parse(execFileSync('python3',['-c',
  'from tools.sewer_siege import inventory; import json,pathlib; print(json.dumps(inventory(pathlib.Path("."))[0]))']));
function fixture(hz=60) {
  const events=[];
  const g=new Mission(rules,layout,(type,data)=>events.push([type,data]));
  function run(seconds,buttons={}) {
    for(let i=0;i<Math.round(seconds*hz);i++) g.step(1/hz,buttons);
  }
  function aim(q) {
    const p=eye(g.player);
    g.yaw=Math.atan2(p.x-q.x,p.z-q.z);
    g.pitch=Math.atan2(q.y-p.y,distance(p,q));
  }
  function walk(x,z) {
    for(let i=0;i<12*hz && !g.over && distance(g.player,{x,z})>.08;i++){
      aim({x,z,y:1.65});
      g.step(1/hz,{forward:1});
    }
    assert.ok(distance(g.player,{x,z})<.1,JSON.stringify({x,z,feet:g.player}));
  }
  function clear() {
    for(let i=0;i<15*hz && g.remaining;i++){
      const a=g.actors.find(a=>a.zone===g.zone && a.hp && g.map.clear(eye(g.player),center(a)));
      if(a)aim(center(a));
      g.step(1/hz,{fire:true});
    }
    assert.equal(g.remaining,0);
  }
  function use(n) {
    aim(g.target);
    assert.ok(g.canUse);
    g.use();
    run(1);
    assert.equal(g.valves,n-1);
    run(.6);
    assert.equal(g.valves,n);
  }
  return {g,run,walk,aim,clear,use,events};
}

test('Full route with both guns and all three physical wheels at 30/60/120 Hz',()=>{
  for (const hz of [30,60,120]) for (const gun of ['sean','tony']) {
    const {g,walk,clear,use,run,aim}=fixture(hz);
    g.equip(gun);
    clear();
    walk(-4,-7.3); use(1);
    walk(0,-8); walk(0,-15);
    clear();
    walk(0,-18); walk(10.5,-18); walk(10.5,-26.3); use(2);
    walk(10.5,-26.9); walk(7,-27.8); walk(0,-27.8);
    walk(0,-37);
    clear();
    walk(0,-54); walk(5,-55.2); use(3);
    assert.equal(g.map.open,false);
    walk(0,-55.2);
    run(1);
    aim(g.target); run(2.2,{forward:1});
    assert.equal(g.won,true);
    assert.equal(g.kills,7);
    assert.equal(g.lives,3);
  }
});

test('Solids block movement and rays, crates support landing, closed gate blocks exit',()=>{
  const {g,run,walk}=fixture();
  g.player={x:-3,y:0,z:0};
  run(.35,{forward:1});
  assert.ok(g.player.z>-.6);
  g.jump();
  run(.43,{forward:1});
  run(.5);
  assert.equal(g.player.y,.73);
  assert.equal(g.grounded,true);
  walk(-3,-3);
  run(.5);
  assert.equal(g.player.y,0);
  g.player={x:0,y:0,z:-56};
  run(2,{forward:1});
  assert.ok(g.player.z>-58 && !g.won);
  assert.ok(!g.map.clear({x:3,y:1,z:-2},{x:3,y:1,z:-6}));
  assert.ok(!g.map.clear({x:6,y:1,z:-22},{x:10,y:1,z:-22}));
  assert.ok(g.map.clear({x:6,y:1,z:-18},{x:10,y:1,z:-18}));
  assert.ok(!g.canUse);
});

test('Life loss retains repairs and gives a safe charged restart, final defeat resets cleanly',()=>{
  const {g,run,walk,use,clear}=fixture();
  clear();walk(-4,-7.3);use(1);
  for (let i=2;i>=0;i--) {
    g.immunity=0;g.hp=1;g.special();g.hurt();
    assert.equal(g.lives,i);
    run(2);
    if (i) {
      assert.equal(g.hp,6);
      assert.equal(g.player.z,-12);
      assert.equal(g.valves,1);
      assert.deepEqual(g.charges,{sean:2,tony:2});
    }
  }
  assert.ok(g.over && !g.won);
  g.restart();
  assert.equal(g.actors.length,7);
  assert.equal(g.valves,0);
  assert.equal(g.lives,3);
  assert.equal(g.score,0);
});

test('A switch-time special primes once. Rain stays in the room and the jet follows aim',()=>{
  for (const id of ['tony','sean']) {
    const {g,aim,run}=fixture();
    g.equip('tony');g.equip(id);
    aim(center(g.actors[0]));
    g.special();g.special();
    run(.35);
    assert.equal(g.charges[id],1);
    run(4.5);
    assert.equal(g.kills,1);
    run(7);
    assert.equal(g.power,null);
    assert.ok(g.actors.every(a=>!a.zone||a.hp===a.max));
  }
});

test('A sidestep evades the first committed attack of each species, standing still takes contact',()=>{
  for (const hz of [30,60,120]) {
    for (const kind of ['sputtervalve','devil-spider','spider','sewer-fly-swarm','toilet']) {
      for (const dodge of [false,true]) {
        const {g}=fixture(hz);
        const a=g.actors.find(a=>a.kind===kind);
        g.actors=[a];
        g.player={x:0,y:0,z:[2,-17,-38][a.zone]};
        g.immunity=0;
        let attack=false, shot;
        for (let i=0;i<12*hz;i++) {
          g.step(1/hz,{right:attack && dodge ? 1:0});
          if (['Charge','Aim','Warning','Attack'].includes(a.state)) attack=true;
          shot??=g.shots[0];
          if (g.web || g.hp<6 || (shot && !g.shots.includes(shot))) break;
          if (attack && ['Land','Reform','Idle'].includes(a.state) && !g.shots.length) break;
        }
        assert.ok(attack,kind);
        assert.equal(g.hp<6 || !!g.web,!dodge,kind+' at '+hz);
        if (g.web) {
          for(let j=0;j<6;j++)g.trigger();
          assert.equal(g.web,null);
        }
      }
    }
  }
});

test('A real shot cannot pass a pier, a gate or an intact service wall',()=>{
  const {g,aim,run}=fixture();
  const a=g.actors.find(a=>a.kind==='toilet');
  g.actors=[a];
  g.player={x:7,y:0,z:-22};
  a.pos={x:11,y:0,z:-22};
  aim(center(a));
  g.fire();
  assert.equal(a.hp,a.max);
  g.player={x:0,y:0,z:-56};
  a.pos={x:0,y:0,z:-61};
  aim(center(a));
  run(.4,true);
  assert.equal(a.hp,a.max);
  g.player={x:5,y:0,z:-43};
  a.pos={x:5,y:0,z:-47};
  aim(center(a));
  run(.4,true);
  assert.equal(a.hp,a.max);
});
