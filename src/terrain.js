import * as THREE from 'three'
import { Batch } from './paper.js'
import { blocks, limit, index, random } from './world.js'

const faces = [
  [[0,1,0],[[0,1,1],[1,1,1],[1,1,0],[0,1,0]]],
  [[0,0,1],[[0,0,1],[1,0,1],[1,1,1],[0,1,1]]],
  [[-1,0,0],[[0,0,0],[0,0,1],[0,1,1],[0,1,0]]],
  [[0,0,-1],[[1,0,0],[0,0,0],[0,1,0],[1,1,0]]],
  [[1,0,0],[[1,0,1],[1,0,0],[1,1,0],[1,1,1]]],
  [[0,-1,0],[[0,0,0],[1,0,0],[1,0,1],[0,0,1]]],
]
const surfaces = {
  grass:['grass','bank','soil'], stone:['rock'], log:['rings','bark','rings'], dirt:['soil'],
  planks:['plank'], water:['water'], sand:['sand'], leaves:['leaf'], pink:['leaf'], slate:['slate'], brick:['brick'],
}

function grass(batch,x,y,z,rand) {
  const h=.1+.17*rand()
  for(let i=-1; i<=1; i++) {
    const a=i*1.5+rand(), dx=Math.cos(a)*.085, dz=Math.sin(a)*.085
    const bottom=[x,y-.02,z], tip=[x+dx*2,y+h*(1-Math.abs(i)*.32),z+dz*2]
    batch.face([[x+dz*.75,y,z-dx*.75],bottom,tip],'#87c139')
    batch.face([bottom,[x-dz*.75,y,z+dx*.75],tip],i?'#589739':'#a8d633')
  }
}

function flower(batch,x,y,z,rand) {
  const h=.28+rand()*.23, r=.09+h*.14
  batch.box(x,y+h/2,z,.032,h,.036,'#5b9c38')
  const c=rand()
  const petal=c<.42?'#fffcdb':c<.75?'#ff5341':'#ffd62f'
  const base=[x,y+h,z]
  for(let j=0;j<6;j++) {
    const a=j*Math.PI/3, u=Math.cos(a)*r,v=Math.sin(a)*r
    const q=[x+u,y+h+v*.77+.053,z-v*.64+.055]
    batch.face([base,[q[0]-u*.26-v*.46,q[1]-v*.21+u*.35,q[2]-u*.28+v*.18],q],petal)
    batch.face([base,q,[q[0]-u*.26+v*.46,q[1]-v*.21-u*.35,q[2]+u*.28+v*.18]],petal,'paper',.83)
  }
  batch.box(x,y+h+.024,z+.03,.104,.1,.09,c>.75?'#bd5c20':'#ffb614')
  for(const i of [-1,1]) {
    batch.face([[x,y+h*.2,z],[x+i*.16,y+h*.56,z],[x+i*.1,y+h*.19,z+.064]],'#66a72f')
  }
}

function pine(batch,{x,y,z,size}) {
  x+=.5;z+=.5
  batch.box(x,y+size*.29,z,.4,size*.58,.4,'#784325')
  const rand=random(index(x,y,z))
  for(let i=0; i<3; i++) {
    const floor=y+size*(.19+.196*i)
    const tip=[x,floor+size*(.49-i*.034),z]
    const r=size*(.319-i*.062)
    const hue=['#237856','#37975e','#58b962'][i]
    const turn=rand()*.8
    const pt=j=>{
      const a=j*Math.PI/6+turn, l=j%2===0?r:r*.61
      return [x+l*Math.cos(a),floor+(j%2===0?0:r*.18),z+l*Math.sin(a)]
    }
    for(let j=0; j<12; j++) {
      const a=pt(j), b=pt(j+1)
      batch.face([a,b,tip],hue,'paper',j%2===0?.82:1.2)
      batch.face([a,b,[x,floor+.2,z]],'#205741')
    }
  }
}

function boat(batch,x,y,z) {
  const p=(u,v,w)=>[x+u*.93-w*.37,y+v,z+w*.93+u*.37]
  const left=p(-.69,.34,0), right=p(.69,.34,0)
  for(const side of [-1,1]) {
    const bow=p(-.4,0,side*.15), stern=p(.4,0,side*.15)
    const lip=p(0,.22,side*.32), peak=p(0,.68,0)
    batch.face([left,bow,lip],'#fffdf1')
    batch.face([lip,stern,right],'#f2e7cf')
    batch.face([bow,stern,lip],'#ffefd2')
    batch.face([left,lip,p(0,.11,0)],'#caaf8b')
    batch.face([right,lip,p(0,.11,0)],'#dfc5a1')
    batch.face([p(-.4,.16,0),p(0,.1,side*.18),peak],'#ff7352')
    batch.face([p(.4,.16,0),p(0,.1,side*.18),peak],'#de432f')
  }
}

function decoration(batch,x,y,z,type,rand) {
  if (type==='grass' && (x!==0||z!==-4)) {
    if(x===2 && z===-2 || x===1 && z===-3 || x===6 && z===-4) {
      flower(batch,x+.46,y,z+.42,rand)
      flower(batch,x+.78,y,z+.72,rand)
      grass(batch,x+.26,y,z+.55,rand)
      return
    }
    const p=rand()
    if (p<.51) {
      const n=1+Math.floor(rand()*3)
      for(let i=0;i<n;i++) grass(batch,x+.15+rand()*.7,y,z+.15+rand()*.7,rand)
    } else if (p<.62 || (x===-1 && z===-3) || (x===2 && z===-3)) {
      flower(batch,x+.2+rand()*.6,y,z+.2+rand()*.6,rand)
      if (rand()<.53) flower(batch,x+.15+rand()*.7,y,z+.15+rand()*.7,rand)
    }
  } else if (type==='water') {
    if(x===3 && z===-4) boat(batch,x+.63,y,z+.44)
    for(let i=0; i<2; i++) {
      const u=x+.1+rand()*.52,v=z+.16+rand()*.62,l=rand()*.32+.046
      batch.face([[u,y+.005,v],[u+l,y+.005,v],[u+l-.031,y+.005,v-.024],[u+.026,y+.005,v-.024]],i?'#b4f8ff':'#94e4ed')
    }
  }
}

function voxel(batch,world,x,y,z,type) {
  const rand=random(index(x,y,z)*3489)
  const style=surfaces[type]
  const shade=type==='leaves' || type==='pink' ? .76+rand()*.52 : .91+rand()*.16
  for (const [[dx,dy,dz],points] of faces) {
    const neighbor=world.get(x+dx,y+dy,z+dz)
    if (neighbor || (y===0 && dy===-1)) continue
    let texture=style?.[1-dy]||style?.[0]||'paper'
    let color = style && texture!=='leaf' ? '#ffffff' : blocks[type][dy===1?1:2]
    if(type==='leaves') color=['#80c741','#66b944','#a3cf39','#4fab4d'][Math.floor(rand()*4)]
    batch.face(points.map(([a,b,c])=>[x+a,y+b,z+c]),color,texture,shade)
    if (dy===1 && !world.edits.has(index(x,y,z)) && Math.hypot(x,z)<21) {
      decoration(batch,x,y+1,z,type,rand)
    }
  }
}

// Keep edits local: only the touched columns and their exposed neighbors change.
export class Terrain {
  chunks=new Map()
  constructor(scene,material,world) {
    this.scene=scene
    this.material=material
    this.world=world
    for(let x=-32;x<limit;x+=8) for(let z=-32;z<limit;z+=8) this.build(x,z)
  }
  build(left,far) {
    const batch=new Batch()
    for(let x=left;x<left+8;x++) for(let z=far;z<far+8;z++) {
      for(let y=this.world.surface(x,z)-1; y>=0;y--) {
        const type=this.world.get(x,y,z)
        if(type) voxel(batch,this.world,x,y,z,type)
      }
    }
    for(const p of this.world.pines) {
      if (p.x>=left && p.x<left+8 && p.z>=far && p.z<far+8 && !this.world.edits.has(index(p.x,p.y,p.z))) pine(batch,p)
    }
    const key=left*100+far
    let mesh=this.chunks.get(key)
    if (!mesh) {
      mesh=new THREE.Mesh(batch.geometry(),this.material)
      mesh.castShadow=mesh.receiveShadow=true
      this.scene.add(mesh)
      this.chunks.set(key,mesh)
    } else {
      mesh.geometry.dispose()
      mesh.geometry=batch.geometry()
    }
  }
  refresh(x,z) {
    const left=Math.floor(x/8)*8, far=Math.floor(z/8)*8
    this.build(left,far)
    if (x===left) this.build(left-8,far)
    if (x===left+7) this.build(left+8,far)
    if (z===far) this.build(left,far-8)
    if (z===far+7) this.build(left,far+8)
  }
}
