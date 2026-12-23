import * as THREE from './vendor/three.module.js';
import { OrbitControls } from './vendor/OrbitControls.js';
import { RoomEnvironment } from './vendor/RoomEnvironment.js';
import { GLTFLoader } from './vendor/loaders/GLTFLoader.js';
import * as CANNON from './vendor/cannon-es.js';

const $=id=>document.getElementById(id);
const container=$('view'), status=$('state'), toast=$('toast');
const buttons=['patrol','idle','jump','attack','fire','reset'].map($);
const scene=new THREE.Scene(); scene.background=new THREE.Color(0x101e25); scene.fog=new THREE.FogExp2(0x101e25,.033);
let renderer;
try { renderer=new THREE.WebGLRenderer({antialias:true,alpha:false,powerPreference:'high-performance'}); }
catch(e) { $('load-status').textContent='This browser could not start WebGL 2. Try an up-to-date Chrome or Safari.'; throw e; }
renderer.setPixelRatio(Math.min(devicePixelRatio,1.15));
renderer.shadowMap.enabled=true; renderer.shadowMap.type=THREE.PCFSoftShadowMap; renderer.outputColorSpace=THREE.SRGBColorSpace;
renderer.toneMapping=THREE.ACESFilmicToneMapping; renderer.toneMappingExposure=1.2;
container.appendChild(renderer.domElement);
const camera=new THREE.PerspectiveCamera(43,1,.1,80);
const orbit=new OrbitControls(camera,renderer.domElement); orbit.enableDamping=true; orbit.dampingFactor=.08;
orbit.enablePan=false; orbit.minDistance=6; orbit.maxDistance=25; orbit.minPolarAngle=.55; orbit.maxPolarAngle=1.48;
orbit.target.set(0,1.95,0);
const pmrem=new THREE.PMREMGenerator(renderer);
scene.environment=pmrem.fromScene(new RoomEnvironment(),.06).texture; scene.environmentIntensity=.7;
scene.add(new THREE.HemisphereLight(0xb6dfef,0x57402b,2.0));
const key=new THREE.DirectionalLight(0xffdfb2,2.9); key.position.set(3.7,9,6); key.castShadow=true; key.shadow.mapSize.set(768,768); key.shadow.camera.left=-10; key.shadow.camera.right=10; key.shadow.camera.top=10; key.shadow.camera.bottom=-10; key.shadow.bias=-.00045; key.shadow.normalBias=.015; scene.add(key);
const rim=new THREE.DirectionalLight(0x80cfff,2); rim.position.set(-5,5,-8); scene.add(rim);
const warm=new THREE.PointLight(0xff913f,28,13,2); warm.position.set(5,3,0); scene.add(warm);
const makeMat=(c,metal=.0,rough=.5)=>new THREE.MeshStandardMaterial({color:c,metalness:metal,roughness:rough});
const concrete=makeMat(0x27373a,.06,.83), metal=makeMat(0x526267,.8,.38), copper=makeMat(0x72543c,.78,.36), black=makeMat(0x121a1b,.4,.8);
const yellow=makeMat(0xc39a54,.14,.58), ceramic=makeMat(0xddd5b8,0,.45);
function body(geo,mat,x,y,z,cast=true){const m=new THREE.Mesh(geo,mat);m.position.set(x,y,z);m.castShadow=cast;m.receiveShadow=true;scene.add(m);return m;}
function box(w,h,d,mat,x,y,z,cast=true){return body(new THREE.BoxGeometry(w,h,d),mat,x,y,z,cast);}
function horizontalCylinder(r,h,mat,x,y,z,segments=48){return body(new THREE.CylinderGeometry(r,r,h,segments),mat,x,y,z);}
function floorMap(){
 const cvs=document.createElement('canvas');cvs.width=cvs.height=512;const c=cvs.getContext('2d');
 const data=c.createImageData(512,512);for(let y=0;y<512;y++)for(let x=0;x<512;x++){
 const i=(512*y+x)*4;const grout=x%128<3||y%128<3||x%128>125||y%128>125;
 const v=grout?30:55+8*Math.sin(x*.05)*Math.cos(y*.04)+Math.random()*22+((Math.floor(x/128)+Math.floor(y/128))%2)*5;
 data.data[i]=v*.88;data.data[i+1]=v;data.data[i+2]=v*1.05;data.data[i+3]=255;
 }c.putImageData(data,0,0);const tx=new THREE.CanvasTexture(cvs);tx.colorSpace=THREE.SRGBColorSpace;tx.wrapS=tx.wrapT=THREE.RepeatWrapping;tx.repeat.set(5,5);tx.anisotropy=Math.min(renderer.capabilities.getMaxAnisotropy(),4);return tx;
}
const floorMat=new THREE.MeshStandardMaterial({map:floorMap(),color:0xc8c9bf,roughness:.65,metalness:.14});
const floor=body(new THREE.PlaneGeometry(44,44),floorMat,0,-.025,0,false);floor.rotation.x=-Math.PI/2;
const platform=horizontalCylinder(6.5,.16,metal,0,-.10,0,80);platform.receiveShadow=true;
const stage=horizontalCylinder(6.36,.10,floorMat,0,-.05,0,80);stage.receiveShadow=true;
for(let i=0;i<36;i++){let a=i*2*Math.PI/36;const m=box(.14,.014,.25,i%3===0?yellow:black,6.25*Math.cos(a),.012,6.25*Math.sin(a),false);m.rotation.y=-a;}
const ring=body(new THREE.TorusGeometry(6.04,.027,8,100),metal,0,.018,0,false);ring.rotation.x=Math.PI/2;
// Central drain grill lies flat and lets the animation cast realistic moving shadows.
horizontalCylinder(.89,.03,black,0,.015,0); horizontalCylinder(.79,.03,metal,0,.03,0);
for(let i=-4;i<=4;i++){const x=i*.16,depth=2*Math.sqrt(.73*.73-x*x);box(.064,.02,depth,black,x,.054,0,false);}
for(let j=0;j<6;j++){let a=j*2*Math.PI/6;horizontalCylinder(.045,.028,black,.84*Math.cos(a),.047,.84*Math.sin(a),12);}
// An open industrial test chamber (not a wall that blocks the orbit camera).
function pipeBetween(a,b,r,mat=metal){const av=new THREE.Vector3(...a),bv=new THREE.Vector3(...b),d=bv.clone().sub(av);const m=body(new THREE.CylinderGeometry(r,r,d.length(),20),mat,...av.clone().add(bv).multiplyScalar(.5).toArray());m.quaternion.setFromUnitVectors(new THREE.Vector3(0,1,0),d.normalize());return m;}
function flange(x,y,z,r,axis='vertical'){let m=body(new THREE.CylinderGeometry(r,r,.15,24),metal,x,y,z);if(axis==='z')m.rotation.x=Math.PI/2;return m;}
const scenery=[];
for(const side of [-1,1]){
 const x=side*7.2;
 const pipe=pipeBetween([x,.1,-5.6],[x,5.5,-5.6],.24,copper);scenery.push(pipe);
 for(const y of [.3,1.8,3.7,5.3])scenery.push(flange(x,y,-5.6,.37));
 scenery.push(pipeBetween([x,5.5,-5.6],[side*3.5,5.5,-5.6],.24,copper));
 scenery.push(pipeBetween([x,1.0,-5.6],[side*4.0,1.0,-5.6],.18,metal));
 // pump housing and brass valve
 scenery.push(box(1.2,1.25,1.2,concrete,x,.625,-4.7),box(1.4,.12,1.4,metal,x,.11,-4.7));
 let valve=body(new THREE.TorusGeometry(.29,.045,10,32),yellow,x,1.4,-4.1);scenery.push(valve);for(let a=0;a<3;a++){
 let p=box(.035,.50,.04,metal,x,1.4,-4.1);p.rotation.z=a*Math.PI/3;scenery.push(p);
 }
 const lamp=box(.45,.2,.12,new THREE.MeshStandardMaterial({color:0x54e2cc,emissive:0x319c8c,emissiveIntensity:2}),x,2.5,-4.55);scenery.push(lamp);
}
for(let i=-3;i<=3;i++){const x=i*2.2;scenery.push(box(1.95,.12,.34,metal,x,.12,-8.0));}
const sceneDecor=new THREE.Group();scene.add(sceneDecor);for(const m of scenery){sceneDecor.attach(m);}
// Physics: Y-up gravity, rotating dynamic shards, real collisions with each other and floor.
const world=new CANNON.World({gravity:new CANNON.Vec3(0,-12.5,0),allowSleep:true});
world.broadphase=new CANNON.SAPBroadphase(world);world.solver.iterations=7;
const physMat=new CANNON.Material('ceramic');const floorPhys=new CANNON.Material('floor');
world.addContactMaterial(new CANNON.ContactMaterial(physMat,floorPhys,{friction:.43,restitution:.25}));
world.addContactMaterial(new CANNON.ContactMaterial(physMat,physMat,{friction:.35,restitution:.12}));
const ground=new CANNON.Body({mass:0,shape:new CANNON.Plane(),material:floorPhys});ground.quaternion.setFromEuler(-Math.PI/2,0,0);world.addBody(ground);
const actor=new THREE.Group();scene.add(actor);
let live=null,fragmentTemplate=null,mixer=null,actions={},active=null,mode='patrol',health=3,dead=false,patrolTime=0,transient=0,shot=null,particles=[],fragments=[],elapsed=0,ready=false;
const clock=new THREE.Clock();
const loader=new GLTFLoader();
const initialCam=()=>{const w=container.clientWidth||innerWidth,h=container.clientHeight||innerHeight;camera.aspect=w/h;camera.updateProjectionMatrix();renderer.setSize(w,h,false);};
function resize(){initialCam();}
window.addEventListener('resize',resize);initialCam();
camera.position.set(6,5.2,13.5);if(camera.aspect<.8)camera.position.set(4.8,5.5,16);
orbit.update();
function say(text,dur=1800){toast.textContent=text;toast.classList.add('show');clearTimeout(say.timer);say.timer=setTimeout(()=>toast.classList.remove('show'),dur);}
function refreshHUD(){
 $('health-label').textContent=health+' / 3';[...document.querySelectorAll('.health i')].forEach((x,i)=>x.classList.toggle('gone',i>=health));
 status.textContent=dead?'DESTROYED':mode.toUpperCase();
 $('stats').textContent=dead?fragments.length+' dynamic fragments · gravity & collisions':'7-bone rig · 5 animation clips';
 for (const id of ['patrol', 'idle']) {
   const selected = mode === id && !dead;
   $(id).classList.toggle('active', selected);
   $(id).setAttribute('aria-pressed', String(selected));
 }
 for(const id of ['patrol','idle','jump','attack','fire'])$(id).disabled=!ready||dead;
 $('reset').disabled=!ready;
}
function play(name,once=false){
 if(!actions[name])return;
 if(active===actions[name]&&!once)return;
 const next=actions[name];next.reset();next.setEffectiveTimeScale(1);next.setEffectiveWeight(1);
 next.setLoop(once?THREE.LoopOnce:THREE.LoopRepeat,once?1:Infinity);next.clampWhenFinished=once;
 next.fadeIn(.10).play();if(active&&active!==next)active.fadeOut(.10);
 active=next;
}
function setMode(m){if(dead||!ready)return;mode=m;transient=0;play(m==='patrol'?'Walk':'Idle');refreshHUD();}
function special(name,seconds){if(dead||!ready)return;transient=seconds;play(name,true);status.textContent=name.toUpperCase();}
$('patrol').onclick=()=>setMode('patrol');$('idle').onclick=()=>setMode('idle');$('jump').onclick=()=>special('Jump',1.0);$('attack').onclick=()=>special('Attack',.8);
let audioCtx = null;
const soundButton = $('sound');
let sound = soundButton.getAttribute('aria-pressed') === 'true';

function setSound(enabled) {
  sound = enabled;
  soundButton.textContent = sound ? '🔊' : '🔇';
  soundButton.setAttribute('aria-pressed', String(sound));
}

function unlockAudio() {
  if (!sound || audioCtx?.state === 'running') return;
  try {
    audioCtx ||= new (window.AudioContext || window.webkitAudioContext)();
    audioCtx.resume().catch(() => {
      if (audioCtx.state !== 'running') setSound(false);
    });
  } catch {
    setSound(false);
  }
}

// Touch activation arrives on release. Capture it before the canvas fires its first shot.
for (const type of ['pointerdown', 'pointerup', 'touchend', 'keydown', 'click']) {
  window.addEventListener(type, event => {
    if (event.target !== soundButton && (type !== 'pointerdown' || event.pointerType === 'mouse')) unlockAudio();
  }, {capture: true, passive: true});
}
soundButton.onclick = () => {
  setSound(!sound);
  if (sound) unlockAudio();
};
function sfx(kind){if(!sound||!audioCtx)return;const c=audioCtx,t=c.currentTime;
 if(kind==='shoot'){
  const osc=c.createOscillator(),gain=c.createGain();osc.type='triangle';osc.frequency.setValueAtTime(250,t);osc.frequency.exponentialRampToValueAtTime(90,t+.15);gain.gain.setValueAtTime(.09,t);gain.gain.exponentialRampToValueAtTime(.001,t+.17);osc.connect(gain).connect(c.destination);osc.start(t);osc.stop(t+.18);
 }else{
 const duration=kind==='shatter'?.55:.13,b=c.createBuffer(1,Math.floor(c.sampleRate*duration),c.sampleRate),a=b.getChannelData(0);for(let i=0;i<a.length;i++)a[i]=(Math.random()*2-1)*Math.pow(1-i/a.length,3)*(kind==='shatter'?(1+.4*Math.sin(i*.045)):1);
 const src=c.createBufferSource(),fil=c.createBiquadFilter(),g=c.createGain();src.buffer=b;fil.type='highpass';fil.frequency.value=kind==='shatter'?1100:270;g.gain.value=.15;src.connect(fil).connect(g).connect(c.destination);src.start(t);
 }}
// One shot at a time. Reuse the loaded model with its cup rim at the point of impact.
const plunger = new THREE.Group();
const cupAxis = new THREE.Vector3(0, 1, 0);
const flightSeconds = .46;

let pointer=null;
renderer.domElement.addEventListener('pointerdown',e=>{pointer={x:e.clientX,y:e.clientY,id:e.pointerId};});
renderer.domElement.addEventListener('pointerup',e=>{if(!pointer||pointer.id!==e.pointerId)return;const dist=Math.hypot(e.clientX-pointer.x,e.clientY-pointer.y);pointer=null;if(dist>10||!ready||dead)return;
 const rect=renderer.domElement.getBoundingClientRect();const mouse=new THREE.Vector2((e.clientX-rect.left)/rect.width*2-1,-(e.clientY-rect.top)/rect.height*2+1);
 const ray=new THREE.Raycaster();ray.setFromCamera(mouse,camera);const hits=ray.intersectObject(actor,true);if(hits.length) shoot(hits[0].point);});
renderer.domElement.addEventListener('pointercancel',()=>{pointer=null;});
$('fire').onclick = () => shoot();
function shoot(target) {
  if (!ready || dead || shot) return;
  sfx('shoot');
  // Pointer shots already supply a surface point. Aim button and keyboard shots
  // at the visible ceramic instead of carrying the cup into the body.
  if (!target) {
    const center = actor.position.clone().add(new THREE.Vector3(0, 2, 0));
    const ray = new THREE.Raycaster(camera.position, center.clone().sub(camera.position).normalize());
    target = ray.intersectObject(actor, true)[0]?.point ?? center;
  }
  // Place the cup inside the frustum, leaving room for the grip on narrow phones.
  const depth = -camera.worldToLocal(target.clone()).z;
  const portrait = Math.min(1, camera.aspect);
  const distance = depth * (.93 - .24 * portrait);
  const halfHeight = distance * Math.tan(THREE.MathUtils.degToRad(camera.fov / 2));
  const from = camera.localToWorld(new THREE.Vector3(.52 * portrait * halfHeight, -.12 * halfHeight, -distance));
  plunger.scale.setScalar(Math.min(1.65, halfHeight * portrait * .76));
  scene.add(plunger);
  shot = {
    from, offset: target.clone().sub(actor.position), age: 0,
    arc: new THREE.Vector3(0, halfHeight * .09, 0).applyQuaternion(camera.quaternion),
  };
}

function advanceShot(dt) {
  if (!shot) return;
  shot.age += dt;
  const t = Math.min(1, shot.age / flightSeconds);
  // Keep the originally selected impact offset as the patrolling rig moves.
  const target = actor.position.clone().add(shot.offset);
  plunger.position.lerpVectors(shot.from, target, t).addScaledVector(shot.arc, 4 * t * (1 - t));
  const direction = target.sub(shot.from).addScaledVector(shot.arc, 4 - 8 * t).normalize();
  plunger.quaternion.setFromUnitVectors(cupAxis, direction);
  if (t === 1) {
    scene.remove(plunger);
    shot = null;
    impact(plunger.position.clone());
  }
}

const puffGeom=new THREE.IcosahedronGeometry(.075,0), dustMat=new THREE.MeshBasicMaterial({color:0xdde5d8,transparent:true,opacity:.9});
function burst(p,count,large=false){
 for(let i=0;i<count;i++){let mat=dustMat.clone();if(large&&i%3===0)mat.color.set(0x7fbac8);
 const m=new THREE.Mesh(puffGeom,mat);m.position.copy(p);m.scale.setScalar(.4+Math.random()*1.4);scene.add(m);
 particles.push({m,v:new THREE.Vector3((Math.random()-.5)*5,Math.random()*4+1,(Math.random()-.5)*5),life:large?1.15:.55,max:large?1.15:.55});}
}
function impact(p){if(dead)return;health-=1;burst(p,health?14:45,!health);
 if(health){sfx('hit');special('Hit',.54);say('CRACK · '+health+' hit'+(health===1?'':'s')+' remaining');}
 else{destroy(p);say('KA-CRUNCH! · Ceramic catastrophic failure',3000);}refreshHUD();}
function destroy(impactPoint){
 dead=true;sfx('shatter'); if(active)active.stop();live.visible=false;
 const template=fragmentTemplate.clone(true);template.position.copy(actor.position);template.quaternion.copy(actor.quaternion);scene.add(template);template.updateMatrixWorld(true);
 const shards=[...template.children];
 const origin=actor.position.clone().add(new THREE.Vector3(0,1.9,0));
 const impulse=origin.clone().sub(impactPoint).setY(.2).normalize();
 for(const node of shards){
  const local=new THREE.Box3().setFromObject(node);const size=local.getSize(new THREE.Vector3());
  const center=node.getWorldPosition(new THREE.Vector3()),quat=node.getWorldQuaternion(new THREE.Quaternion());
  // Align collider to the fragment's actual mesh; box approximation with tighter extents.
  const inv=node.matrixWorld.clone().invert();const localB=new THREE.Box3();
  node.traverse(o=>{if(o.isMesh){o.geometry.computeBoundingBox();const b=o.geometry.boundingBox.clone().applyMatrix4(inv.clone().multiply(o.matrixWorld));localB.union(b);}});
  const ext=localB.getSize(new THREE.Vector3()).multiplyScalar(.43);ext.set(Math.max(.035,ext.x),Math.max(.035,ext.y),Math.max(.035,ext.z));
  const shape=new CANNON.Box(new CANNON.Vec3(ext.x,ext.y,ext.z));
  const offset=localB.getCenter(new THREE.Vector3());
  const mass=Math.min(2.1,Math.max(.07,size.x*size.y*size.z*1.5));
  const rb=new CANNON.Body({mass,material:physMat,linearDamping:.26,angularDamping:.21,sleepSpeedLimit:.17,sleepTimeLimit:.6});
  rb.addShape(shape,new CANNON.Vec3(offset.x,offset.y,offset.z));rb.position.set(center.x,Math.max(center.y,.04),center.z);rb.quaternion.set(quat.x,quat.y,quat.z,quat.w);
  let v=center.clone().sub(origin).setY(.16).normalize().multiplyScalar(2.8+Math.random()*2.1).addScaledVector(impulse,1.4);
  rb.velocity.set(v.x,2.5+Math.random()*3.2,v.z);rb.angularVelocity.set((Math.random()-.5)*9,(Math.random()-.5)*9,(Math.random()-.5)*9);
  world.addBody(rb);scene.attach(node);node.traverse(o=>{if(o.isMesh){o.castShadow=true;o.receiveShadow=true;}});
  fragments.push({node,rb});
 }
 scene.remove(template);
}
function reset(){
 for(const f of fragments){world.removeBody(f.rb);scene.remove(f.node);}fragments=[];
 scene.remove(plunger);shot=null;for(const p of particles){scene.remove(p.m);p.m.material.dispose();}particles=[];
 dead=false;health=3;actor.position.set(0,0,0);actor.rotation.set(0,0,0);live.visible=true;mixer.stopAllAction();active=null;patrolTime=0;setMode('patrol');say('Flushfiend reassembled');refreshHUD();
}
$('reset').onclick=reset;
window.addEventListener('keydown',e=>{if(!ready)return;if(e.code==='Space' && !(e.target instanceof HTMLButtonElement)){e.preventDefault();shoot();}if(e.key.toLowerCase()==='r')reset();if(e.key.toLowerCase()==='j')special('Jump',1);});
Promise.all([
  loader.loadAsync('./flushfiend-rigged.glb'),
  loader.loadAsync('./flushfiend-fractured.glb'),
  loader.loadAsync('./plunger.glb'),
]).then(([g, f, projectile]) => {
 projectile.scene.position.y = -.26;
 plunger.add(projectile.scene);
 live=g.scene;actor.add(live);live.traverse(o=>{if(o.isMesh){o.castShadow=true;o.receiveShadow=true;o.frustumCulled=false;}});
 fragmentTemplate=f.scene;mixer=new THREE.AnimationMixer(live);for(const clip of g.animations)actions[clip.name]=mixer.clipAction(clip);
 ready=true;$('loading').classList.add('hidden');setMode('patrol');say('Tap the Flushfiend to fire',2600);refreshHUD();
}).catch(e=>{$('load-status').textContent='Could not load the test chamber. Reload the page to retry.';console.error(e);});
let fpsClock=0,fpsCount=0,lowFPS=0;
let lastDraw=0;
function animate(now=0){
 requestAnimationFrame(animate);if(now-lastDraw<30)return;lastDraw=now;const dt=Math.min(clock.getDelta(),.067);elapsed+=dt;
 if(ready&&!dead){
  if(transient>0){transient-=dt;if(transient<=0){play(mode==='patrol'?'Walk':'Idle');refreshHUD();}}
  else if(mode==='patrol'){
   // Loop patrol. Position advances only with the walking clip; selected other actions hold position.
   patrolTime+=dt*.55;const r=2.1;const desired=new THREE.Vector3(r*Math.sin(patrolTime),0,r*(Math.cos(patrolTime)-1)*.68);
   const delta=desired.clone().sub(actor.position);actor.position.lerp(desired,Math.min(dt*8,1));
   if(delta.lengthSq()>.00001){const y=Math.atan2(delta.x,delta.z);const q=new THREE.Quaternion().setFromAxisAngle(new THREE.Vector3(0,1,0),y);actor.quaternion.slerp(q,Math.min(dt*6,1));}
  }
  mixer.update(dt);
 }
 advanceShot(dt);
 if(fragments.length){world.step(1/60,dt,4);for(const f of fragments){f.node.position.copy(f.rb.position);f.node.quaternion.copy(f.rb.quaternion);}}
 for(let i=particles.length-1;i>=0;i--){let p=particles[i];p.life-=dt;if(p.life<=0){scene.remove(p.m);p.m.material.dispose();particles.splice(i,1);continue;}p.v.y-=8*dt;p.m.position.addScaledVector(p.v,dt);p.m.material.opacity=Math.min(1,p.life/p.max);}
 // Follow the action while preserving orbit gestures, keeping the character in the phone's viewport.
 const look=new THREE.Vector3(dead?0:actor.position.x,1.85,dead?0:actor.position.z);
 const delta=look.sub(orbit.target).multiplyScalar(Math.min(dt*2.8,1));orbit.target.add(delta);camera.position.add(delta);orbit.update();
 // Hide distant pipe backdrop if orbiting behind it; no wall obstructs the model.
 sceneDecor.visible=camera.position.z>-6.0;
 renderer.render(scene,camera);
 fpsClock+=dt;fpsCount++;if(fpsClock>2){const fps=fpsCount/fpsClock;if(fps<25)lowFPS++;else lowFPS=0;if(lowFPS>=2&&renderer.getPixelRatio()>0.8){renderer.setPixelRatio(Math.max(.8,renderer.getPixelRatio()*.8));initialCam();lowFPS=0;}fpsClock=0;fpsCount=0;}
}
animate();
