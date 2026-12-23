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
