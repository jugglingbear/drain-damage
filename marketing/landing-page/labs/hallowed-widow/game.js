import * as T from 'three';
import { OrbitControls } from '../flushfiend/vendor/OrbitControls.js';
import { RoomEnvironment } from '../flushfiend/vendor/RoomEnvironment.js';
import { GLTFLoader } from '../flushfiend/vendor/loaders/GLTFLoader.js';
import { Cycle, phases, maxHP } from './cycle.js';

const $ = id => document.getElementById(id);
const view = $('view');
const cues = ['arrival','wingbeat','warning','attack','contact','land','scuttle','takeoff','hit','death','fire'];
const voices = new Set();
const buffers = {};
let sound = true, audio;

function unlock(event) {
  if (!audio || (!sound && event.target !== $('sound'))) return;
  if (audio.state !== 'running') audio.resume();
}
for (const event of ['pointerdown','pointerup','keydown','click']) window.addEventListener(event, unlock, true);

function play(name) {
  if (!sound || !buffers[name] || audio.state !== 'running') return;
  const voice = audio.createBufferSource();
  voice.buffer = buffers[name];
  const gain = audio.createGain();
  const db = name === 'fire' ? 0 : ['wingbeat','scuttle'].includes(name) ? -4 : -3;
  gain.gain.value = 10 ** (db / 20);
  voice.connect(gain).connect(audio.destination);
  voice.onended = () => voices.delete(voice);
  voices.add(voice);
  voice.start();
}

function quiet() {
  for (const voice of voices) voice.stop();
  voices.clear();
}
$('sound').onclick = () => {
  sound = !sound;
  if (!sound) quiet();
  $('sound').textContent = sound ? 'Sound on' : 'Sound off';
  $('sound').setAttribute('aria-pressed', String(sound));
};

async function prepareAudio() {
  try {
    audio = new AudioContext();
    await Promise.all(cues.map(async name => {
      const response = await fetch('./audio/' + name + '.wav');
      buffers[name] = await audio.decodeAudioData(await response.arrayBuffer());
    }));
  } catch {
    sound = false;
    $('sound').disabled = true;
    $('sound').setAttribute('aria-pressed', 'false');
    $('sound').textContent = 'No audio';
  }
}

async function run() {
  const renderer = new T.WebGLRenderer({ antialias: true });
  renderer.setPixelRatio(Math.min(devicePixelRatio, 1.5));
  renderer.shadowMap.enabled = true;
  renderer.shadowMap.type = T.PCFSoftShadowMap;
  renderer.toneMapping = T.ACESFilmicToneMapping;
  const canvas = renderer.domElement;
  view.append(canvas);
  const scene = new T.Scene();
  scene.background = new T.Color(0x10222b);
  scene.fog = new T.FogExp2(0x10222b, .031);
  const environment = new T.PMREMGenerator(renderer);
  scene.environment = environment.fromScene(new RoomEnvironment(), .06).texture;
  environment.dispose();
  scene.environmentIntensity = .65;
  scene.add(new T.HemisphereLight(0xc2efff, 0x8d674c, 1.6));
  const key = new T.DirectionalLight(0xffe0b0, 2.5);
  key.position.set(4, 9, 6);
  key.castShadow = true;
  key.shadow.mapSize.set(1024, 1024);
  Object.assign(key.shadow.camera, {left:-10, right:10, top:10, bottom:-10});
  key.shadow.normalBias = .015;
  const rim = new T.DirectionalLight(0x7fdfff, 2.2);
  rim.position.set(-4, 6, -5);
  scene.add(key, rim);
  const floor = new T.Mesh(new T.CircleGeometry(48, 96),
    new T.MeshStandardMaterial({color:0x23363c, roughness:.85}));
  floor.rotation.x = -Math.PI / 2;
  floor.receiveShadow = true;
  scene.add(floor, new T.GridHelper(40, 40, 0x507073, 0x31484f));
  const mark = new T.Mesh(new T.RingGeometry(.6, .65, 64), new T.MeshBasicMaterial({color:0xffb34d}));
  mark.rotation.x = -Math.PI / 2;
  mark.position.y = .01;
  scene.add(mark);

  const camera = new T.PerspectiveCamera(40, 1, .1, 100);
  const orbit = new OrbitControls(camera, canvas);
  orbit.enablePan = false;
  orbit.minPolarAngle = .32;
  orbit.maxPolarAngle = 1.49;
  orbit.minDistance = 4;
  orbit.maxDistance = 30;
  function resetView() {
    const distance = Math.max(12.5, 12.9 / camera.aspect);
    camera.position.copy(orbit.target).add(new T.Vector3(0, .24, 1).multiplyScalar(distance));
    orbit.update();
  }
  function resize() {
    renderer.setSize(view.clientWidth, view.clientHeight, false);
    camera.aspect = view.clientWidth / view.clientHeight;
    camera.updateProjectionMatrix();
    resetView();
  }
  resize();
  new ResizeObserver(resize).observe(view);
  $('camera').onclick = resetView;

  const loader = new GLTFLoader();
  const [model, weapon] = await Promise.all([
    loader.loadAsync('./widow.glb'), loader.loadAsync('../flushfiend/plunger.glb'), prepareAudio(),
  ]);
  const actor = model.scene;
  scene.add(actor);
  const mixer = new T.AnimationMixer(actor);
  const actions = Object.fromEntries(model.animations.map(clip => [clip.name, mixer.clipAction(clip)]));
  for (const [clip] of Object.values(phases)) if (!actions[clip]) throw new Error('Missing ' + clip);
  const wear = new Map();
  const materials = new Map();
  actor.traverse(part => {
    const group = /^Wear([1-4])/.exec(part.name);
    if (group) wear.set(part, [.75,.5,.25,.1][Number(group[1]) - 1]);
    if (part.name.startsWith('Eyes')) wear.set(part, 0);
    if (!part.isMesh) return;
    part.castShadow = true;
    for (const mat of [part.material].flat()) if (mat.emissive) materials.set(mat, mat.emissive.clone());
  });
  const plunger = new T.Group();
  weapon.scene.position.y = -.26;
  plunger.add(weapon.scene);
  const axis = new T.Vector3(0, 1, 0);
  let shot, action, hurt = 0;

  function animateClip(clip, duration) {
    const next = actions[clip];
    if (next === action && next.loop === T.LoopRepeat) return;
    if (action && action !== next) action.fadeOut(.065);
    const loop = ['Idle','Hover','Flight','Scuttle','Remains'].includes(clip);
    next.reset().setLoop(loop ? T.LoopRepeat : T.LoopOnce, Infinity);
    next.clampWhenFinished = true;
    next.setDuration(loop ? next.getClip().duration : duration);
    if (action && action !== next) next.fadeIn(.065);
    action = next.play();
  }

  function enter(name, clip, duration) {
    $('state').textContent = name;
    mark.visible = ['Warning','Dive','Landing'].includes(name);
    if (!hurt) animateClip(clip, duration);
    if (name === 'Scuttle') actions.Scuttle.setEffectiveTimeScale(.008 * 65 / .948);
  }

  const cycle = new Cycle(enter, play, actions.Death.getClip().duration);
  function refresh() {
    $('hp').textContent = cycle.hp + ' HP';
    document.querySelector('progress').value = cycle.hp;
    $('fire').disabled = !cycle.hp;
    for (const button of $('moves').children) {
      button.disabled = !cycle.hp;
      if (button.textContent === 'Auto') button.setAttribute('aria-pressed', String(cycle.auto));
    }
    for (const [part, threshold] of wear) part.visible = cycle.hp / maxHP > threshold;
    for (const mat of materials.keys()) {
      if (mat.name === 'Ruby') mat.emissiveIntensity = cycle.hp / maxHP <= .1 ? .2 : 1;
    }
    $('message').textContent = cycle.hp ? '' : 'Halo broken · Respawn to try again';
  }

  function clearHit() {
    hurt = 0;
    for (const [mat, color] of materials) mat.emissive.copy(color);
  }
  function select(move) {
    clearHit();
    quiet();
    scene.remove(plunger);
    shot = null;
    if (move === 'Respawn') cycle.reset();
    else cycle.select(move);
    refresh();
  }
  for (const name of ['Auto', ...Object.keys(phases).filter(n => !['Falling','Remains'].includes(n))]) {
    const button = document.createElement('button');
    button.textContent = name;
    button.onclick = () => select(name);
    $('moves').append(button);
  }
  $('reset').onclick = () => select('Respawn');

  function surface(ray) {
    return ray.intersectObject(actor).find(hit => {
      for (let part = hit.object; part; part = part.parent) if (!part.visible) return false;
      return true;
    });
  }
  function shoot(point) {
    if (shot || !cycle.hp) return;
    play('fire');
    const center = actor.position.clone().add(new T.Vector3(0, 1.7, 0));
    const aim = center.clone().sub(camera.position).normalize();
    const target = point ?? surface(new T.Raycaster(camera.position, aim))?.point ?? center;
    const distance = camera.position.distanceTo(orbit.target) * .64;
    const width = distance * Math.tan(camera.fov * Math.PI / 360) * Math.min(1, camera.aspect);
    const from = camera.localToWorld(new T.Vector3(.56 * width, -.32 * width, -distance));
    shot = {from, offset:target.clone().sub(actor.position), age:0};
    plunger.scale.setScalar(Math.min(1.5, width * .68));
    scene.add(plunger);
  }

  function advanceShot(dt) {
    if (!shot) return;
    shot.age += dt;
    const t = Math.min(1, shot.age / .46);
    const target = actor.position.clone().add(shot.offset);
    plunger.position.lerpVectors(shot.from, target, t);
    plunger.position.y += t * (1 - t);
    const direction = target.sub(shot.from);
    direction.y += 1 - 2 * t;
    plunger.quaternion.setFromUnitVectors(axis, direction.normalize());
    if (t < 1) return;
    scene.remove(plunger);
    shot = null;
    clearHit();
    cycle.damage();
    if (cycle.hp) {
      hurt = .22;
      animateClip('Hurt', hurt);
      for (const mat of materials.keys()) mat.emissive.setHex(0x841508);
    }
    refresh();
  }

  $('fire').onclick = () => shoot();
  const pointers = new Set();
  let tap;
  canvas.addEventListener('pointerdown', event => {
    pointers.add(event.pointerId);
    tap = pointers.size === 1 && event.button === 0 ? event : null;
  });
  canvas.addEventListener('pointercancel', event => { pointers.delete(event.pointerId); tap = null; });
  canvas.addEventListener('pointerup', event => {
    pointers.delete(event.pointerId);
    if (!tap || Math.hypot(tap.clientX - event.clientX, tap.clientY - event.clientY) > 9) return;
    tap = null;
    const rect = canvas.getBoundingClientRect();
    const ray = new T.Raycaster();
    ray.setFromCamera(new T.Vector2((event.clientX - rect.left) / rect.width * 2 - 1,
      1 - (event.clientY - rect.top) / rect.height * 2), camera);
    const hit = surface(ray);
    if (hit) shoot(hit.point);
  });
  view.addEventListener('keydown', event => {
    const s = new T.Spherical().setFromVector3(camera.position.clone().sub(orbit.target));
    switch (event.key) {
      case ' ': event.preventDefault(); shoot(); return;
      case 'ArrowLeft': s.theta -= .15; break;
      case 'ArrowRight': s.theta += .15; break;
      case 'ArrowUp': s.phi -= .1; break;
      case 'ArrowDown': s.phi += .1; break;
      case '+': case '=': s.radius *= .9; break;
      case '-': s.radius *= 1.1; break;
      default: return;
    }
    event.preventDefault();
    camera.position.setFromSpherical(s).add(orbit.target);
    orbit.update();
  });

  let previous, facing = 0, framing = 2.58;
  function animate(now) {
    const dt = previous ? Math.min(.1, (now - previous) / 1000) : 0;
    previous = now;
    cycle.step(dt);
    if (hurt && (hurt -= dt) <= 0) {
      clearHit();
      enter(cycle.name, phases[cycle.name][0], cycle.duration);
      if (action.loop === T.LoopOnce) action.time = cycle.age * action.timeScale;
    }
    actor.position.set(cycle.x, cycle.y, 0);
    if (cycle.hp) {
      facing = ['Idle','Hover','Hurt'].includes(cycle.name) ? 0 : cycle.direction * 1.15;
      if (cycle.name === 'Upper pause') facing *= Math.cos(Math.PI * cycle.age);
    }
    actor.rotation.y = facing;
    mixer.update(dt);
    advanceShot(dt);
    const collapsed = ['Death','Remains'].includes(cycle.name);
    framing = T.MathUtils.damp(framing, collapsed ? 1.32 : 2.58, 5, dt);
    const focus = new T.Vector3(cycle.x * .8, framing + cycle.y * .64, 0);
    camera.position.sub(orbit.target).add(focus);
    orbit.target.copy(focus);
    orbit.update();
    renderer.render(scene, camera);
    requestAnimationFrame(animate);
  }
  refresh();
  document.querySelector('fieldset').disabled = false;
  requestAnimationFrame(animate);
}

run().catch(error => {
  console.error(error);
  $('state').textContent = 'Unavailable';
  $('message').textContent = 'Check your connection and reload in a WebGL 2 browser.';
});
