import { bug, fly, valve } from './opponents.js';
import * as T from 'three';
import { GLTFLoader } from '../flushfiend/vendor/loaders/GLTFLoader.js';
import { RoomEnvironment } from '../flushfiend/vendor/RoomEnvironment.js';

const V = T.Vector3;
const shared = '../flushfiend/';
const guns = {'plunger-gun':.66,'pressure-gun':.44,'hydro-jetter':.76};
const paths = {
  toilet:shared+'flushfiend-rigged.glb', shards:shared+'flushfiend-fractured.glb',
  plunger:shared+'plunger.glb', spider:'../hallowed-widow/widow.glb',
};
for (const key of ['room','main-break','bolt','web','sputtervalve','sputtervalve-ceiling',
                   'cuddlebug','gnatastrophe',...Object.keys(guns)]) paths[key] = 'models/'+key+'.glb';

function rig(model) {
  // A normal scene clone retains the original skin's bones. Rebind each actor to its own hierarchy.
  const root = model.scene.clone(), nodes = new Map(), copies = [];
  root.traverse(part => copies.push(part));
  let index = 0;
  model.scene.traverse(part => nodes.set(part,copies[index++]));
  const tones = new Map(), wear = [];
  for (const [original,part] of nodes) {
    if (/^Wear|^Eyes/.test(part.name)) wear.push(part);
    if (!part.isMesh) continue;
    if (part.isSkinnedMesh) {
      const skeleton = original.skeleton.clone();
      skeleton.bones = original.skeleton.bones.map(bone => nodes.get(bone));
      part.bind(skeleton,original.bindMatrix);
      part.frustumCulled = false;
    }
    const mat = original.material;
    if (!tones.has(mat)) tones.set(mat,mat.clone());
    part.material = tones.get(mat);
  }
  const mixer = new T.AnimationMixer(root);
  const clips = new Map(model.animations.map(c=>[c.name,mixer.clipAction(c)]));
  let current;
  return {
    root, mixer, wear, tones,
    play(name, duration) {
      const next = clips.get(name);
      if (!next) return;
      if (current && current !== next) current.fadeOut(.07);
      const loop = !duration;
      next.reset().setLoop(loop ? T.LoopRepeat : T.LoopOnce,Infinity);
      next.clampWhenFinished = !loop;
      next.setDuration(duration || next.getClip().duration);
      if (current && current !== next) next.fadeIn(.07);
      current = next.play();
    },
    dispose() {
      mixer.stopAllAction();
      mixer.uncacheRoot(root);
      root.traverse(part=>part.skeleton?.dispose());
      for (const mat of tones.values()) mat.dispose();
    },
  };
}

export async function chamber(view, pointer, play, rules) {
  const renderer = new T.WebGLRenderer({antialias:true, powerPreference:'high-performance'});
  renderer.toneMapping = T.ACESFilmicToneMapping;
  view.prepend(renderer.domElement);
  const scene = new T.Scene(), camera = new T.PerspectiveCamera(62,1,.04,60);
  scene.background = new T.Color(0x14272b);
  scene.fog = new T.FogExp2(0x14272b,.029);
  camera.position.set(0,1.65,6);
  scene.add(camera);
  const env = new T.PMREMGenerator(renderer);
  scene.environment = env.fromScene(new RoomEnvironment(),.035).texture;
  scene.environmentIntensity = .46;
  env.dispose();
  scene.add(new T.HemisphereLight(0xa5eafa,0x866752,1.2));
  const key = new T.DirectionalLight(0xffe5b9,1.55);
  key.position.set(-3,7,3);
  scene.add(key);
  const rim = new T.DirectionalLight(0x71c8ff,1.6);
  rim.position.set(3,5,-6);
  scene.add(rim);
  let density = Math.min(devicePixelRatio,1.35);
  function resize() {
    camera.aspect = view.clientWidth/view.clientHeight;
    camera.fov = T.MathUtils.clamp(74/camera.aspect,60,78);
    camera.updateProjectionMatrix();
    renderer.setPixelRatio(density);
    renderer.setSize(view.clientWidth,view.clientHeight,false);
  }
  resize();
  new ResizeObserver(resize).observe(view);
  const loader = new GLTFLoader();
  const assets = Object.fromEntries(await Promise.all(Object.entries(paths).map(async ([key,path]) =>
    [key,await loader.loadAsync(path)])));
  const room = assets.room.scene, pipe = assets['main-break'].scene;
  scene.add(room,pipe);
  pipe.visible = false;
  const lamps = [], props = [];
  for (const side of ['L','R']) {
    for (let i=0;i<3;i++) {
      const lamp = room.getObjectByName('Lamp'+side+i);
      lamps.push(lamp);
      if (i===1) {
        const light = new T.PointLight(side==='L'?0xffab50:0x77e2ff,48,14);
        light.position.set(side==='L'?1:-1,-1.5,0);
        lamp.add(light);
      }
    }
    for (const name of ['Valve','Break']) props.push(room.getObjectByName(name+side));
  }
  const arms = {};
  for (const id in guns) {
    const gun = rig(assets[id]);
    arms[id] = gun;
    camera.add(gun.root);
  }
  const actors = new Map();
  const shadowMap = new T.MeshBasicMaterial({color:0x001010,transparent:true,opacity:.55,depthWrite:false});
  const disc = new T.CircleGeometry(1,32);
  function spawn(a) {
    const name = a.ceiling?'sputtervalve-ceiling':a.kind===bug?'cuddlebug':a.kind===fly?'gnatastrophe':a.kind;
    const model = rig(assets[name]);
    if (a.kind===fly) {
      // Sample the articulated wing rig once, then instance its moving parts across the 32 anchors.
      model.swarm = [];
      model.source = model.root;
      model.root = new T.Group();
      model.source.traverse(part=>{
        if (!part.isMesh) return;
        const mesh = new T.InstancedMesh(part.geometry,part.material,rules.formations.cloud.length);
        mesh.frustumCulled = false;
        part.material.transparent = true;
        model.root.add(mesh);
        model.swarm.push({part,mesh});
      });
    }
    const shadow = new T.Mesh(disc,shadowMap);
    shadow.rotation.x = -Math.PI/2;
    model.shadow = shadow;
    model.root.scale.setScalar(a.kind==='spider'?.47:a.kind==='toilet'?.59:1);
    model.parts = [];
    scene.add(model.root,shadow);
    actors.set(a,model);
  }
  function pose(a) {
    const model = actors.get(a);
    if (a.kind===fly && a.state==='Warning') model.facing = a.pos.x > 0 ? Math.PI : 0;
    if (a.kind==='toilet' && a.state==='Death') {
      model.root.visible = false;
      const batch = assets.shards.scene.clone();
      batch.scale.copy(model.root.scale);
      batch.position.copy(a.pos);
      scene.add(batch);
      model.batch = batch;
      for (const part of batch.children) {
        const velocity = part.position.clone().setY(1+Math.random()).multiplyScalar(2);
        model.parts.push({part,velocity});
      }
    }
    const clip = a.state==='Fall'?'Hurt':a.state==='Reform'?'Move':a.state;
    const loop = ['Idle','Walk','Flight','Scuttle','Hover','Remains','Crawl','Haul','Move','Attack'].includes(clip);
    model.play(clip,loop && a.kind!=='toilet'?0:a.duration);
  }
  function remove(model) {
    scene.remove(model.root,model.shadow);
    if (model.batch) scene.remove(model.batch);
    if (model.flames) { scene.remove(model.flames); model.flames.dispose(); }
    model.swarm?.forEach(({mesh})=>mesh.dispose());
    model.dispose();
  }
  function updateFlies(a,model) {
    const dead = !a.hp, fade = dead ? Math.min(1,a.age/.64) : 0;
    if (a.state==='Remains') { model.root.visible = false; return; }
    model.source.updateMatrixWorld(true);
    const anchors = rules.formations;
    const shape = anchors[a.form];
    const t = a.morph, width = .024*(1+.5*t);
    for (let i=0;i<shape.length;i++) {
      const phase = 2.399963*i;
      const angle = phase + (i%7+6)*a.clock;
      const x = anchors.cloud[i][0]*(1-t)+shape[i][0]*t - 64;
      const y = anchors.cloud[i][1]*(1-t)+shape[i][1]*t - 64;
      dummy.position.set((x+Math.cos(angle))*width + Math.cos(phase)*fade,
        -(y+Math.sin(angle))*width + Math.sin(phase)*fade - fade*fade*.8,
        .24*Math.sin(phase)*(1-t)+.03*Math.sin(angle));
      dummy.rotation.set(0,Math.sin(angle)*.3,0);
      dummy.scale.setScalar(.58+.22*t);
      dummy.updateMatrix();
      for (const {part,mesh} of model.swarm) {
        mesh.setMatrixAt(i,tmp.multiplyMatrices(dummy.matrix,part.matrixWorld));
      }
    }
    for (const {mesh} of model.swarm) {
      mesh.instanceMatrix.needsUpdate = true;
      mesh.material.opacity = 1-fade;
    }
  }
  const tmp = new T.Matrix4();
  function updateActors(battle,dt) {
    for (const [a,model] of actors) {
      if (!battle.actors.includes(a)) {
        remove(model);
        actors.delete(a);
        continue;
      }
      const {root,shadow} = model;
      root.position.copy(a.pos);
      if (a.kind===bug) root.rotation.z = a.state==='Fall'?Math.PI*Math.min(1,a.pos.y/6.5):a.hp?Math.PI:0;
      if (a.kind===fly) {
        root.rotation.z = model.facing || 0;
        shadow.visible = false;
      }
      if (a.kind===valve && a.ceiling) shadow.visible = false;
      if (a.hp && a.kind!==fly) root.rotation.y = Math.atan2(-a.pos.x,6-a.pos.z);
      if (a.state==='Takeoff') root.rotation.y = Math.PI*a.age/a.duration;
      if (a.state==='Recovery') root.rotation.y = Math.PI;
      if (a.state==='Hover') root.rotation.y = Math.PI*(1-a.age);
      shadow.position.set(a.pos.x,.018,a.pos.z);
      shadow.scale.set(.77,.61,1).multiplyScalar(a.hp ? 1/(1+a.pos.y*.3) : .78);
      for (const [src,mat] of model.tones) {
        mat.emissive.copy(src.emissive);
        if (a.kind===fly && a.morph>0) mat.emissive.setRGB(.36*a.morph,.14*a.morph,.01);
        if (a.hurt>0) mat.emissive.setHex(0xb02609);
      }
      for (const part of model.wear) {
        const threshold = [.75,.5,.25,.1][Number(part.name[4])-1] || 0;
        part.visible = a.kind==='spider' ? a.hp/a.max > threshold : a.hp/a.max <= threshold;
      }
      model.mixer.update(dt);
      if (model.swarm) updateFlies(a,model);
      if (a.kind===bug && !a.hp) burn(a,model);
      for (const {part,velocity} of model.parts) {
        if (velocity.lengthSq()===0) continue;
        velocity.y -= 15*dt;
        part.position.addScaledVector(velocity,dt);
        part.rotation.x += velocity.z*dt;
        part.rotation.z += velocity.x*dt;
        if (part.position.y < .13) {
          part.position.y = .13;
          velocity.multiplyScalar(.45);
          velocity.y *= -1;
          if (velocity.y < .7) velocity.setScalar(0);
        }
      }
    }
  }
  const ray = new T.Raycaster();
  const ringGeometry = new T.RingGeometry(.96,1,36);
  const rippleMaterial = new T.MeshBasicMaterial({color:0xacfaff,transparent:true,opacity:.55});
  const ripples = [], droplets = [], trails = [];
  const spray = new T.InstancedMesh(new T.SphereGeometry(1,5,4),
    new T.MeshBasicMaterial({color:0x9beeff}),400);
  spray.count = 0;
  spray.frustumCulled = false;
  scene.add(spray);
  const water = new T.MeshBasicMaterial({color:0x70dfff,transparent:true,opacity:.8});
  const foam = new T.MeshBasicMaterial({color:0xeaffff});
  const tube = new T.CylinderGeometry(1,1,1,10);
  tube.rotateX(Math.PI / 2);
  function stream() {
    const group = new T.Group();
    const flow = new T.Mesh(tube,water), core = new T.Mesh(tube,foam);
    core.scale.set(.48,.48,1.001);
    group.add(flow,core);
    scene.add(group);
    return group;
  }
  // Offset narrow strands along the stream so its core stays connected and the edges break into spray.
  function torrent() {
    const flow = new T.Group();
    const column = new T.CylinderGeometry(1,.24,1,16,24,true);
    column.rotateX(Math.PI/2);
    flow.add(new T.Mesh(column,water));
    for (let i=0;i<7;i++) {
      const strand = new T.Mesh(column,i%2 ? water : foam);
      strand.scale.set(.14,.14,1);
      flow.add(strand);
    }
    scene.add(flow);
    return flow;
  }
  const jet = torrent(), geyser = torrent();
  jet.visible = geyser.visible = false;
  function pulse(stream) {
    stream.children.forEach((s,i)=>{
      if (!i) return;
      const turn = 6.28*i/7+clock*4;
      const r = .14+.08*Math.sin(clock*13+i);
      s.position.set(Math.sin(turn)*r,Math.cos(turn)*r,0);
      s.rotation.x = -.013*Math.cos(turn);
      s.rotation.y = .013*Math.sin(turn);
    });
  }
  function connect(node,from,to,radius) {
    node.position.lerpVectors(from,to,.5);
    node.lookAt(to);
    node.scale.set(radius,radius,from.distanceTo(to));
  }
  const dummy = new T.Object3D();
  function splash(at,n,speed=3) {
    for (let i=0;i<n && droplets.length<300;i++) {
      droplets.push({point:at.clone(),v:new V(Math.random()-.5,Math.random(),Math.random()-.5).multiplyScalar(speed),age:0});
    }
  }
  function ripple(at) {
    if (ripples.length>=22) return;
    const ring = new T.Mesh(ringGeometry,rippleMaterial);
    ring.rotation.x = -Math.PI/2;
    ring.position.copy(at);
    ring.position.y = .016;
    scene.add(ring);
    ripples.push(ring);
  }
  const rain = new T.InstancedMesh(tube,water,340);
  rain.visible = false;
  rain.frustumCulled = false;
  scene.add(rain);
  const drops = Array.from({length:340},()=>new V(Math.random()*14-7,Math.random()*6.5,Math.random()*15-10));
  let clock = 0, gunId, recoil = 0, currentPower;
  const coal = new T.ConeGeometry(1,1,6);
  const heat = new T.MeshBasicMaterial({toneMapped:false});
  function burn(a,model) {
    // Keep the flame front on the viewer side as the ceiling spider rolls onto its feet.
    const falling = a.state==='Fall';
    const intensity = falling ? Math.min(1,a.age*6) : a.state==='Death' ? Math.max(0,1-a.age*3) : 0;
    if (!model.flames) {
      const flames = model.flames = new T.InstancedMesh(coal,heat,48);
      flames.frustumCulled = false;
      for (let i=0;i<flames.count;i++) flames.setColorAt(i,new T.Color([0xff5010,0xffb519,0xffed78][i%3]));
      scene.add(flames);
    }
    const flames = model.flames;
    flames.visible = intensity>0;
    if (!flames.visible) return;
    flames.position.copy(a.pos);
    flames.position.z += 1.16;
    flames.position.y += .58*Math.cos(Math.PI*a.pos.y/6.5);
    for (let i=0;i<flames.count;i++) {
      const t = (a.age*2.9+i*.618)%1;
      const r = (.035+.12*(1-t))*intensity;
      dummy.position.set(.85*Math.sin(i*43+t*.4),t*t*1.6,.25*Math.cos(i*17));
      dummy.rotation.set(0,0,.35*Math.sin(i+t*5));
      dummy.scale.set(r,r*(3+i%4),r);
      dummy.updateMatrix();
      flames.setMatrixAt(i,dummy.matrix);
    }
    dummy.rotation.set(0,0,0);
    flames.instanceMatrix.needsUpdate = true;
  }
  const incoming = new Map();
  const silk = new T.Mesh(tube,new T.MeshBasicMaterial({color:0xffefce,transparent:true,opacity:.72}));
  scene.add(silk);
  function launch(s) {
    const model = actors.get(s.owner);
    const origin = new V();
    if (s.web) model.root.localToWorld(origin.set(0,.65,.93));
    else model.root.getObjectByName('Muzzle').localToWorld(origin.set(0,0,.567));
    Object.assign(s.origin,origin);
    const mesh = assets[s.web?'web':'bolt'].scene.clone();
    mesh.position.copy(origin);
    mesh.lookAt(camera.position);
    incoming.set(s,mesh);
    scene.add(mesh);
  }
  function projectiles(battle,dt) {
    for (const [s,mesh] of incoming) {
      if (!battle.shots.includes(s)) {
        scene.remove(mesh);
        incoming.delete(s);
      } else {
        mesh.position.copy(s.pos);
        mesh.rotateZ(dt*5);
        mesh.scale.setScalar(Math.min(1.5,(1-s.age/s.duration)*8));
      }
    }
    silk.visible = !!battle.web;
    if (battle.web) {
      const source = actors.get(battle.web.owner).root.localToWorld(new V(0,.65,.93));
      connect(silk,source,camera.localToWorld(new V(.05,-.14,-.4)),.023);
    }
  }
  function aim(boost=false) {
    aimCamera();
    ray.setFromCamera(pointer,camera);
    const end = ray.ray.at(18,new V());
    let distance = 18, actor, object;
    const scenery = ray.intersectObject(room).find(h=>h.object.visible);
    if (scenery) {
      end.copy(scenery.point);
      distance = scenery.distance;
      object = [...lamps,...props].find(p=>p===scenery.object || p.children.includes(scenery.object));
    }
    for (const [a,model] of actors) {
      if (!a.hp) continue;
      const y = a.kind===fly?0:a.kind===bug?-.72:a.ceiling?-1.08:.93;
      const center = model.root.position.clone().add(new V(0,y,0));
      const radius = (a.kind==='spider'?1.04:.82) + (boost?.3:0);
      const point = ray.ray.intersectSphere(new T.Sphere(center,radius),new V());
      if (!point || point.distanceTo(camera.position)>=distance) continue;
      distance = point.distanceTo(camera.position);
      actor = a;
      object = null;
      end.copy(point);
    }
    let projectile;
    for (const [shot,mesh] of incoming) {
      if (shot.dead) continue;
      const point = ray.ray.intersectSphere(new T.Sphere(mesh.position,boost?.68:.38),new V());
      if (!point || point.distanceTo(camera.position)>=distance) continue;
      distance = point.distanceTo(camera.position);
      projectile = shot;
      actor = object = null;
      end.copy(point);
    }
    return {actor,object,projectile,end,boost};
  }
  function muzzle() {
    return arms[gunId].root.localToWorld(new V(0,.105,-guns[gunId]));
  }
  function shoot({actor,object,end,boost}) {
    if (object && lamps.includes(object)) {
      object.userData.swing = 1;
      splash(end,6);
    }
    if (object && props.includes(object) && !object.userData.broken) {
      object.userData.broken = true;
      if (object.name.startsWith('Break')) object.visible = false;
      else object.rotation.z += Math.PI/2;
      play(object.visible?'sean-break':'toilet-death');
      splash(end,30,5);
    }
    if (end.y < .2) ripple(end);
    if (boost) {
      splash(end,18,5);
      return;
    }
    recoil = .16;
    arms[gunId].play('Fire',.22);
    const from = muzzle();
    const isWater = gunId==='pressure-gun';
    const mesh = isWater ? stream() : assets.plunger.scene.clone();
    scene.add(mesh);
    trails.push({mesh,from,end,isWater,t:0});
  }
  function effects(dt,power) {
    if (!dt) return;
    for (const lamp of lamps) {
      const hit = lamp.userData.swing || 0;
      lamp.userData.swing = Math.max(0,hit-dt*.3);
      lamp.rotation.z = .038*Math.sin(1.8*clock+lamp.position.z) + .45*hit*Math.sin(16*(1-hit));
    }
    if (Math.floor(clock*2)!==Math.floor((clock-dt)*2)) {
      ripple(room.getObjectByName('Puddle'+(Math.floor(clock*2)%2)).position);
    }
    for (const valve of props) if (valve.userData.broken && valve.visible) {
      const origin = valve.position.clone();
      origin.x -= Math.sign(origin.x)*.4;
      splash(origin,2);
    }
    for (let i=trails.length-1;i>=0;i--) {
      const shot = trails[i];
      shot.t = Math.min(1,shot.t+dt/.14);
      const {from,end,t,mesh,isWater} = shot;
      const pos = new V().lerpVectors(from,end,t);
      if (isWater) connect(mesh,new V().lerpVectors(from,end,Math.max(0,t-.24)),pos,.054);
      else {
        mesh.position.copy(pos);
        mesh.quaternion.setFromUnitVectors(new V(0,1,0),end.clone().sub(from).normalize());
        mesh.scale.setScalar(.54);
      }
      if (t===1) {
        scene.remove(mesh);
        trails.splice(i,1);
        if (isWater) splash(end,8);
      }
    }
    const main = power?.id==='sean';
    const age = power?.age;
    if (currentPower !== power && main) {
      pipe.position.set(-Math.min(1.28,1.95*camera.aspect),0,1.3);
    }
    currentPower = power;
    pipe.visible = main && age>-.98;
    rain.visible = main && age>=0;
    geyser.visible = main && age>-.2;
    jet.visible = power?.id==='tony' && age>=0;
    if (pipe.visible) {
      pipe.scale.y = Math.min(1,(age+.98)*1.65,Math.max(.04,(7.5-age)*2));
      const start = pipe.position.clone().setY(1.6*pipe.scale.y);
      const top = start.clone().setY(6.3);
      connect(geyser,start,top,.32+.05*Math.sin(33*clock));
      if (geyser.visible) {
        pulse(geyser);
        splash(top,5,6);
        splash(start.clone().setY(1.74),4,4);
      }
    }
    if (rain.visible) {
      drops.forEach((d,i)=>{
        d.y -= dt*10;
        if (d.y<=0) {
          if (!(i%23)) ripple(d);
          if (!(i%5)) splash(d,2,1.2);
          d.y = 6.5;
        }
        dummy.position.copy(d);
        dummy.rotation.x = Math.PI/2;
        dummy.scale.set(.009,.009,.37);
        dummy.updateMatrix();
        rain.setMatrixAt(i,dummy.matrix);
      });
      rain.instanceMatrix.needsUpdate = true;
    }
    if (jet.visible) {
      const end = aim(true).end;
      const tip = muzzle();
      connect(jet,tip,end,.18+.025*Math.cos(clock*48));
      pulse(jet);
      splash(tip.lerp(end,Math.random()),4,1);
      splash(end,5,5);
    }
    for (let i=ripples.length-1;i>=0;i--) {
      const ring = ripples[i];
      ring.scale.x = (ring.userData.r||0)+dt*.9;
      ring.userData.r = ring.scale.x;
      ring.scale.y = ring.scale.x*.8;
      if (ring.scale.x>.82) {
        scene.remove(ring);
        ripples.splice(i,1);
      }
    }
    for (let i=droplets.length-1;i>=0;i--) {
      const d = droplets[i];
      d.age += dt;
      d.v.y -= 12*dt;
      d.point.addScaledVector(d.v,dt);
      if (d.point.y<0 || d.age>.85) droplets.splice(i,1);
    }
    droplets.forEach((d,i)=>{
      dummy.position.copy(d.point);
      dummy.scale.set(.026,.055,.026);
      dummy.rotation.x = 0;
      dummy.updateMatrix();
      spray.setMatrixAt(i,dummy.matrix);
    });
    spray.count = droplets.length;
    spray.instanceMatrix.needsUpdate = true;
  }
  function aimCamera() {
    const turn = Math.max(.12,1.09-Math.atan(camera.aspect*Math.tan(camera.fov*Math.PI/360)));
    camera.rotation.order = 'YXZ';
    camera.rotation.y = -turn*pointer.x**3;
    camera.rotation.x = .10*pointer.y;
    camera.updateMatrixWorld();
  }
  function render(battle,dt) {
    clock += dt;
    const p = battle.power;
    aimCamera();
    const desired = battle.hero==='sean'?'plunger-gun':p?'hydro-jetter':'pressure-gun';
    if (!gunId || battle.switchTime<=.145) gunId = desired;
    for (const id in arms) arms[id].root.visible = id===gunId;
    const arm = arms[gunId];
    const scale = Math.min(.88,.5+camera.aspect*.34);
    const slope = Math.tan(camera.fov*Math.PI/360);
    const drop = Math.sin(Math.PI*battle.switchTime/.29)*.5;
    recoil = Math.max(0,recoil-dt);
    arm.root.scale.setScalar(scale);
    arm.root.position.set(Math.min(.32,.28*camera.aspect),-.54*slope-drop,-.43+recoil*.33);
    arm.root.rotation.set(pointer.y*slope*.57+recoil*.45,.28-pointer.x*.45,-drop*.75);
    arm.mixer.update(dt);
    const worldDt = p?.age<0 ? 0 : dt;
    updateActors(battle,worldDt);
    projectiles(battle,worldDt);
    effects(dt,p);
    renderer.render(scene,camera);
  }
  function reset() {
    for (const model of actors.values()) remove(model);
    for (const mesh of incoming.values()) scene.remove(mesh);
    incoming.clear();
    actors.clear();
    for (const prop of [...props,...lamps]) {
      prop.visible = true;
      prop.userData = {};
      prop.rotation.z = 0;
    }
    for (const s of trails) scene.remove(s.mesh);
    for (const s of ripples) scene.remove(s);
    trails.length = ripples.length = droplets.length = 0;
    recoil = clock = 0;
  }
  return {render,reset,spawn,pose,launch,shoot,aim,canvas:renderer.domElement,aspect:()=>camera.aspect,
    reduce() { if (density>.68) { density *= .82; resize(); } }};
}
