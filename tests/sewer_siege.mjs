import assert from 'node:assert/strict';
import { execFileSync } from 'node:child_process';
import { test } from 'node:test';
import { Battle, waves } from '../marketing/landing-page/labs/sewer-siege/battle.js';

const rules = JSON.parse(execFileSync('python3',['-c',
  'from tools.sewer_siege import inventory; import json,pathlib; print(json.dumps(inventory(pathlib.Path("."))[0]))']));
function fixture() {
  const events = [];
  const game = new Battle(rules,(type,data)=>events.push([type,data]),
    ()=>({actor:game.actors.find(a=>a.hp)}),()=>1);
  const run = (seconds,fire=false)=>{
    for(let n=0;n<Math.round(seconds*60);n++) game.step(1/60,fire);
  };
  return {game,run,events};
}

test('Both guns clear the finite encounter list, unattended defeat and restart',()=>{
  for (const id of ['sean','tony']) {
    const {game,run} = fixture();
    run(90);
    assert.ok(game.over && !game.won);
    game.reset();
    assert.equal(game.hp,6);
    assert.equal(game.score,0);
    game.equip(id);
    run(180,true);
    assert.ok(game.won && game.over);
    assert.equal(game.wave+1,waves.length);
    assert.equal(game.score,waves.flat().reduce((sum,[,kind])=>sum+10*Math.ceil(rules.roster[kind].hp/10),0));
  }
});

test('Independent two-charge budgets, priming freeze, active tick clock and reset',()=>{
  for (const [id,count] of [['sean',7],['tony',75]]) {
    const {game,run,events}=fixture();
    game.equip(id);
    run(.5);
    let ticks=0;
    game.aim=()=>{ticks++;return {};};
    for(let i=0;i<2;i++) {
      const previous=game.clock;
      game.special();
      run(3);
      assert.equal(game.clock,previous);
      const power=game.power;
      run(8);
      assert.equal(power.tick,count);
      assert.equal(game.power,null);
    }
    if(id==='tony') assert.equal(ticks,150);
    assert.equal(game.charges[id],0);
    game.special();
    assert.deepEqual(events.at(-1),['sound','hud-empty']);
    game.reset();
    assert.deepEqual(game.charges,{sean:2,tony:2});
  }
});

test('Priming locks normal fire, rain restores it and Overdrive keeps it locked',()=>{
  for (const id of ['sean','tony']) {
    const {game,run,events}=fixture();
    game.equip(id);
    run(1);
    game.special();
    game.fire();
    assert.ok(game.suppressFire);
    run(3.5);
    game.fire();
    assert.equal(events.filter(([type,cue])=>type==='sound' && cue===id).length,id==='sean'?1:0);
  }
});

test('Campaign roster, mount heights and shared health match the five active regulars',()=>{
  assert.deepEqual(Object.values(rules.roster).map(a=>[a.name,a.hp]),[
    ['Flushfiend',24],['The Hallowed Widow',101.25],['Sputtervalve',36],['Cuddlebug',135],['Gnatastrophe',24],
  ]);
  const entries = waves.flat();
  assert.deepEqual(new Set(entries.map(a=>a[1])),new Set(Object.keys(rules.roster)));
  for (const [kind,spec] of Object.entries(rules.roster)) {
    for (const hero of ['tony','sean']) {
      const {game}=fixture();
      game.spawn([0,kind,.2]);
      const a=game.actors[0];
      game.equip(hero);
      game.switchTime=0;
      const count=Math.ceil(spec.hp/rules.weapons[hero].damage);
      for(let i=0;i<count;i++) {
        assert.ok(a.hp>0);
        game.cooldown=0;
        game.fire();
      }
      assert.equal(a.hp,0);
      assert.ok(game.score>0);
    }
  }
});

test('Web can be intercepted or torn with six presses. A held trigger cannot auto-escape',()=>{
  for (const response of ['intercept','tear','hold','kill']) {
    const {game,run}=fixture();
    game.clock=-100;
    game.spawn([0,'devil-spider',.45]);
    const bug=game.actors[0];
    run(1.3);
    assert.equal(game.shots.length,1);
    if (response==='intercept') {
      game.aim=()=>({projectile:game.shots[0]});
      game.fire();
      run(2.5);
      assert.equal(game.web,null);
      continue;
    }
    run(2.4);
    assert.equal(game.web.left,6);
    if (response==='tear') {
      for(let n=0;n<5;n++) game.trigger();
      assert.equal(game.web.left,1);
      game.trigger();
    } else if (response==='kill') game.hit(bug,135);
    else run(2.9,true);
    assert.equal(game.web,null);
    assert.equal(game.hp,response==='hold'?5:6);
  }
});

test('All four moving forms use 32 canonical anchors and scatter after defeat',()=>{
  const forms=waves.flat().filter(a=>a[1]==='sewer-fly-swarm').map(a=>a[3]);
  for(const name of ['sword','spear','arrow','spiked_mace']){
    assert.ok(forms.includes(name));
    assert.equal(rules.formations[name].length,32);
    const {game,run}=fixture();
    game.clock=-100;
    game.spawn([0,'sewer-fly-swarm',.25,name]);
    const swarm=game.actors[0];
    run(1.75);
    assert.equal(swarm.morph,1);
    assert.equal(swarm.state,'Warning');
    run(.15);
    assert.equal(swarm.state,'Attack');
    run(3.4);
    assert.equal(game.hp,5);
    game.hit(swarm,24);
    run(.7);
    assert.equal(swarm.state,'Remains');
  }
});

test('Both Sputtervalves launch warned bursts from the correct surface',()=>{
  for(const mode of ['floor','ceiling']){
    const {game,run}=fixture();
    game.clock=-100;
    game.spawn([0,'sputtervalve',.5,mode]);
    run(1.25);
    assert.equal(game.actors[0].state,'Charge');
    assert.equal(game.shots.length,0);
    run(.55);
    assert.equal(game.shots.length,mode==='floor'?1:2);
    assert.equal(game.shots[0].origin.y,mode==='floor'?.704:6.5-1.464);
    run(3);
    assert.equal(game.hp,5);
  }
});
