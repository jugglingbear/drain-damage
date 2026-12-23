import assert from 'node:assert/strict';
import { test } from 'node:test';
import { Cycle, maxHP, phases } from '../marketing/landing-page/labs/hallowed-widow/cycle.js';

function fixture() {
  const events = [], sounds = [];
  const cycle = new Cycle(name => events.push(name), cue => sounds.push(cue), 1.4);
  return {cycle, events, sounds};
}

test('Automatic pursuit locks the target, dives, lands, climbs and reverses', () => {
  const {cycle, events, sounds} = fixture();
  cycle.step(1.26);
  const target = cycle.x;
  cycle.step(.6499);
  assert.equal(cycle.name, 'Warning');
  assert.equal(cycle.x, target);
  cycle.step(.8002);
  assert.equal(cycle.name, 'Landing');
  assert.equal(Math.abs(cycle.x), 0);
  cycle.step(.125);
  assert.equal(cycle.y, 0);
  cycle.step(1.2 + .2 + 1 + 1 + .26);
  assert.deepEqual(events, ['Upper pause','Pursuit','Warning','Dive','Landing','Scuttle',
    'Takeoff','Rise','Upper pause','Pursuit','Warning']);
  assert.equal(cycle.x, -target);
  for (const cue of ['arrival','warning','attack','contact','land','scuttle','takeoff','wingbeat']) {
    assert.ok(sounds.includes(cue), cue);
  }
});

test('Six shots, one kill, gravity before grounded death, permanent remains and reset', () => {
  for (const name of Object.keys(phases).filter(n => !['Falling','Death','Remains'].includes(n))) {
    const {cycle, sounds} = fixture();
    cycle.select(name);
    cycle.step(.05);
    const x = cycle.x;
    for (let i = 0; i < 5; i++) cycle.damage();
    assert.equal(cycle.hp, 11.25);
    cycle.damage();
    cycle.damage();
    assert.equal(cycle.hp, 0);
    assert.equal(sounds.filter(c => c === 'death').length, 1);
    if (cycle.y > 0) assert.equal(cycle.name, 'Falling');
    cycle.step(1);
    assert.equal(cycle.name, 'Death');
    assert.equal(cycle.y, 0);
    cycle.select('Auto');
    cycle.step(30);
    assert.equal(cycle.name, 'Remains');
    assert.equal(cycle.x, x);
    cycle.reset();
    assert.equal(cycle.hp, maxHP);
    assert.ok(cycle.auto);
  }
});
