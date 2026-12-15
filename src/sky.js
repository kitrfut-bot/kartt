import * as THREE from 'three'
import { random, spawn } from './world.js'

export function makeSky() {
  const rand = random(453)
  const canvas = document.createElement('canvas')
  const w=canvas.width=6144, h=canvas.height=1536
  const ctx=canvas.getContext('2d')
  const gradient = ctx.createLinearGradient(0,405,0,790)
  gradient.addColorStop(0,'#4bb9e3')
  gradient.addColorStop(.72,'#98e4ea')
  gradient.addColorStop(1,'#f7f0cc')
  ctx.fillStyle=gradient
  ctx.fillRect(0,0,w,h)
  ctx.translate(w/2,h/2)
  const poly=(color,...pts)=>{
    ctx.fillStyle=color
    ctx.beginPath()
    for (const [x,y] of pts) ctx.lineTo(x,y)
    ctx.fill()
  }
  function cutout(color,draw) {
    ctx.save()
    ctx.shadowColor=color
    ctx.shadowOffsetX=4
    ctx.shadowOffsetY=6
    ctx.shadowBlur=9
    draw()
    ctx.restore()
  }
  function sun(x,y) {
    ctx.save()
    ctx.translate(x,y)
    for(let i=0;i<12;i++){
      ctx.rotate(Math.PI/6)
      poly('#ffe274',[-4,-56],[0,-72-rand()*8],[5,-56])
    }
    cutout('#be96345c',()=>{
      ctx.fillStyle='#ffda4b'
      ctx.beginPath()
      ctx.arc(0,0,47,0,Math.PI*2)
      ctx.fill()
    })
    for(let i=0;i<12;i++) {
      ctx.rotate(Math.PI/6)
      poly(i%2?'#ffd34b':'#ffe672',[0,0],[0,-47],[23.5,-40.7])
    }
    ctx.restore()
  }
  sun(141,-246)
  function cloud(x,y,s) {
    ctx.save()
    ctx.translate(x,y);ctx.scale(s,s)
    const layer = (ink,offset)=>{
      ctx.fillStyle=ink
      ctx.beginPath()
      ctx.moveTo(-109,offset)
      ctx.bezierCurveTo(-146,-2+offset,-125,-41+offset,-93,-35+offset)
      ctx.bezierCurveTo(-88,-76+offset,-53,-80+offset,-36,-66+offset)
      ctx.bezierCurveTo(0,-124+offset,61,-83+offset,51,-49+offset)
      ctx.bezierCurveTo(79,-68+offset,105,-49+offset,105,-31+offset)
      ctx.bezierCurveTo(139,-36+offset,142,offset,118,offset)
      ctx.closePath();ctx.fill()
    }
    cutout('#387f9a54',()=>layer('#d3e8e7',5))
    layer('#fffef1',0)
    poly('#f2f1de',[-45,0],[34,-37],[105,0])
    ctx.restore()
  }
  for (const args of [[-329,-453,.82],[212,-539,1.05],[-635,-169,.85],[-390,-186,1.03],[-245,-128,.42],[-80,-275,.6],[365,-125,.8],[690,-221,1.1],[868,-105,.5]]) cloud(...args)
  for(let x=-2850;x<3020;x+=318) if(Math.abs(x)>940) cloud(x,-105-rand()*154,.4+rand()*.66)

  function peak(x,y,w,snow) {
    const foot=90, mid=x+w*.11
    poly('#9dc9d2',[x-w,foot],[x-w*.47,y*.5],[x,y],[x+w,foot])
    poly('#76aec4',[x,y],[mid,foot],[x+w,foot])
    poly('#8ebecd',[x,y],[x-w*.47,y*.5],[x-w*.26,foot])
    poly('#c5dfe0',[x,y],[x-w*.26,foot],[x-w*.04,y*.33])
    if(!snow) return
    const j=y*.53
    poly('#fffdf0',[x-w*.44,j],[x,y],[x+w*.29,j],[x+w*.15,j-10],[x+w*.07,j+12],[x-w*.05,j-9],[x-w*.19,j+3],[x-w*.2,j-15])
    poly('#dce9eb',[x,y],[x+w*.07,j+12],[x+w*.15,j-10],[x+w*.29,j])
    poly('#e2eeea',[x,y],[x-w*.44,j],[x-w*.2,j-15])
  }
  for(let x=-3210;x<3340;x+=152) if (Math.abs(x)>503) peak(x,-76-rand()*121,140+rand()*120,true)
  for(const args of [[-438,-165,223],[-300,-115,178],[279,-162,236],[467,-186,198],[-135,-103,150],[68,-136,234],[-43,-175,207]]) peak(...args,true)
  for(let layer=0;layer<2;layer++) {
    const points=[[-3200,200]]
    for(let x=-3200;x<=3300;x+=53) {
      const y=-42+layer*32+Math.sin(x*.018+layer*8)*27-rand()*37
      points.push([x,y])
    }
    cutout('#3578955e',()=>poly(layer?'#6bb0ac':'#83c5c4',...points,[3300,200]))
    for(let i=2;i<points.length;i++) {
      const [x,y]=points[i]
      poly(i%2?'#1e808d2e':'#f5ffd51a',points[i-1],[x,y],[x+50,130])
    }
  }
  for (const [x,y,s] of [[-213,-207,1],[-171,-237,.64],[-132,-211,.46],[470,-176,.7],[-810,-208,.74]]) {
    ctx.save();ctx.translate(x,y);ctx.scale(s,s)
    poly('#326576',[-18,-9],[-1,-4],[1,6])
    poly('#4c8391',[-6,-1],[19,-15],[1,6])
    ctx.restore()
  }
  const texture = new THREE.CanvasTexture(canvas)
  texture.colorSpace=THREE.SRGBColorSpace
  const geo = new THREE.PlaneGeometry(1,1,192,1)
  const pos = geo.attributes.position
  for(let i=0;i<pos.count;i++){
    const a=spawn.yaw+pos.getX(i)*Math.PI*2
    pos.setXYZ(i,Math.sin(a),pos.getY(i)*1.57,-Math.cos(a))
  }
  const sky = new THREE.Mesh(geo,new THREE.MeshBasicMaterial({map:texture,side:THREE.DoubleSide,depthWrite:false,fog:false}))
  sky.scale.setScalar(80)
  sky.renderOrder=-2
  return sky
}
