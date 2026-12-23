// Axis-aligned wall and prop extents in metres. Y is the foot plane, north is -Z.
export const rooms = ['Pump house','Maintenance junction','Water main'];
export const district = z=>z>-12?0:z>-34?1:2;
export const clamp = (n,min,max)=>Math.max(min,Math.min(max,n));
export const distance = (a,b)=>Math.hypot(a.x-b.x,a.z-b.z);
export const point = ([x,y,z])=>({x,y,z});
export const mix = (a,b,t)=>({x:a.x+(b.x-a.x)*t,y:a.y+(b.y-a.y)*t,z:a.z+(b.z-a.z)*t});
export const eye = p=>({...p,y:p.y+1.65});
export function direction(yaw,pitch) {
  return {x:-Math.sin(yaw)*Math.cos(pitch),y:Math.sin(pitch),z:-Math.cos(yaw)*Math.cos(pitch)};
}
export function along(p,d,t) {
  return {x:p.x+d.x*t,y:p.y+d.y*t,z:p.z+d.z*t};
}

const walls = [
  [-20,20,6,10],[-20,-7,-10,6],[7,20,-10,6],
  [-20,-2,-14,-10],[2,20,-14,-10],
  [-20,-8,-32,-14],[8,20,-17,-14],[8,20,-32,-29],[8,9,-26,-20],[13,20,-29,-17],
  [-20,-2,-36,-32],[2,20,-36,-32],
  [-20,-10,-58,-36],[10,20,-58,-36],
  [-20,-2,-62,-58],[2,20,-62,-58],[-20,20,-65,-62],
].map(box=>[...box,15]);
const gate = [-2,2,-58.25,-57.75,10];

function inside(x,z,[l,r,n,s],radius) {
  return x>l-radius && x<r+radius && z>n-radius && z<s+radius;
}

// Slab test shared by cover, aimed fire and committed enemy paths.
function entry(p,d,[l,r,n,s,h,bottom=0],radius,max) {
  let near=0, far=max;
  for (const [a,v,lo,hi] of [[p.x,d.x,l,r],[p.z,d.z,n,s],[p.y,d.y,bottom,h]]) {
    if (Math.abs(v)<1e-8) {
      if (a<lo-radius || a>hi+radius) return max;
    } else {
      const first=(lo-radius-a)/v, last=(hi+radius-a)/v;
      near=Math.max(near,Math.min(first,last));
      far=Math.min(far,Math.max(first,last));
      if (near>far) return max;
    }
  }
  return near;
}

export class Space {
  constructor(boxes) {
    this.boxes=[...walls,...boxes];
    // Arch lintels and the vaulted roof stop sight lines without becoming walkable floors.
    this.overhead=[[-7,7,-10,6,16,5],[-8,8,-32,-14,16,6],[8,13,-29,-17,16,4.5],
      [-10,10,-58,-36,16,10],...[-10,-32,-58].map(z=>[-2,2,z-4,z,16,3.95])];
    this.open=false;
  }
  trace(p,d,max=42,radius=0) {
    if (!this.open) max=entry(p,d,gate,radius,max);
    for (const box of this.boxes) max=entry(p,d,box,radius,max);
    for (const b of this.overhead) max=entry(p,d,b,radius,max);
    if (d.y<0) max=Math.min(max,-p.y/d.y);
    return max;
  }
  clear(p,q,radius=0) {
    return this.trace(p,{x:q.x-p.x,y:q.y-p.y,z:q.z-p.z},1,radius)>.999;
  }
  floor(x,z,radius=.34) {
    let height=!this.open && inside(x,z,gate,radius)?gate[4]:0;
    for (const b of this.boxes) if (inside(x,z,b,radius)) height=Math.max(height,b[4]);
    return height;
  }
  move(p,dx,dz,radius=.34) {
    if (this.floor(p.x+dx,p.z,radius)<=p.y+.001) p.x+=dx;
    if (this.floor(p.x,p.z+dz,radius)<=p.y+.001) p.z+=dz;
  }
}
