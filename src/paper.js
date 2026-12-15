import * as THREE from 'three'
import { random } from './world.js'

const grid = 4, tile = 256, inset = 4
const styles = ['paper','grass','bank','soil','rock','bark','rings','leaf','plank','brick','water','sand','shingles','slate']

export function makePaper() {
  const rand = random(43)
  const canvas = document.createElement('canvas')
  canvas.width = canvas.height = grid * tile
  const ctx = canvas.getContext('2d')
  const path = (fill,...points) => {
    ctx.beginPath()
    for (const [x,y] of points) ctx.lineTo(x,y)
    ctx.fillStyle = fill
    ctx.fill()
  }
  const rect = (fill,x,y,w,h) => {
    ctx.fillStyle = fill
    ctx.fillRect(x,y,w,h)
  }
  function rip(y,jitter=6) {
    const edge = []
    let h = y
    for (let x=0; x<=258; x+=3) {
      h = .78*h + .22*y + (rand()-.5)*jitter
      edge.push([x,h + rand()*2])
    }
    return edge
  }
  const band = (color,edge,offset=0) => path(color,[0,0],[256,0],...edge.map(([x,y])=>[x,y+offset]).reverse())
  const flecks = (inks,n,size,top=0,height=256) => {
    for (let i=0;i<n;i++) {
      const x=rand()*256, y=top+rand()*height, w=(rand()+.3)*size
      path(inks[i%inks.length],[x,y],[x+w,y-2],[x+w*.82,y+w*.34],[x+1,y+w*.4])
    }
  }
  const crease = () => {
    const y = 130+rand()*92
    path('#46350212',[0,0],[256,y],[0,256])
    path('#ffffff20',[0,0],[256,y],[256,0])
    path('#6540190c',[256,y],[100,256],[256,256])
    path('#fff9df5c',[0,0],[256,y],[256,y+2])
  }

  for (const [i,name] of styles.entries()) {
    ctx.save()
    ctx.translate(i%grid*tile,Math.floor(i/grid)*tile)
    ctx.beginPath();ctx.rect(0,0,256,256);ctx.clip()
    rect('#fffef8',0,0,256,256)
    if (name==='grass') {
      rect('#a4d457',0,0,256,256)
      flecks(['#658f2838','#ffffb752','#ffef9061','#4d912536'],42,8)
      for(let j=0;j<7;j++){
        const x=rand()*245,y=rand()*243
        path('#549d373d',[x,y],[x-6,y-9],[x+1,y-4],[x+4,y-11],[x+4,y])
      }
    }
    if (name==='bank'||name==='soil') {
      rect('#ba7948',0,0,256,256)
      for(const y of [238,181,151,89,37]){
        const edge=rip(y,4)
        band('#865335',edge,4)
        band('#e3b678',edge,2)
        band(y%2?'#bd804a':'#c78b52',edge)
      }
      flecks(['#643f2138','#fada9555','#94593170'],68,10)
      if (name==='bank') {
        const edge = rip(54,9)
        band('#693f2677',edge,12)
        band('#577934',edge,4)
        band('#82b943',edge)
        band('#a1ce51',rip(35))
        band('#d6e784',rip(8,2))
        flecks(['#4e813670','#def78888'],22,8,14,25)
      }
    }
    if (name==='rock'||name==='slate'||name==='sand') {
      rect(name==='rock'?'#c0c0bb':name==='slate'?'#808592':'#ffe091',0,0,256,256)
      crease()
      flecks(['#59482e25','#fffdd473','#fffde847'],38,12)
    }
    if (name==='bark') {
      rect('#99572f',0,0,256,256)
      for (let j=0;j<12;j++) {
        const x=j*23-7
        path(['#bd773f','#b6733f','#ac6637','#c68750'][j%4],[x,0],[x+20,0],[x+24,178],[x+17,256],[x-3,256],[x+4,111])
        for (let k=0;k<4;k++) {
          const y=rand()*240
          path('#75361355',[x+8,y],[x+12,y+3],[x+9,y+rand()*90])
        }
      }
    }
    if (name==='rings') {
      rect('#996236',0,0,256,256)
      for (let j=0;j<6;j++) {
        rect('#e6b877',18+j*19,18+j*19,220-j*38,220-j*38)
        rect('#c48750',34+j*19,34+j*19,188-j*38,188-j*38)
      }
    }
    if (name==='leaf') {
      crease()
      for(let j=0;j<40;j++) {
        const x=rand()*270-15, y=rand()*256, s=10+rand()*24
        path('#28560c25',[x,y],[x+s*.8,y-s*.22],[x+s,y-s],[x+s*.31,y-s*.75])
        path('#ffffbb35',[x,y],[x+s,y-s],[x+s*.31,y-s*.75])
      }
    }
    if (name==='plank'||name==='brick'||name==='shingles') {
      const brick = name==='brick', roof = name==='shingles'
      rect(brick?'#ffe4bf':roof?'#ad3a23':'#955b36',0,0,256,256)
      for (let j=0;j<4;j++) {
        const y=j*64+1
        if (brick||roof) {
          const w = brick ? 128 : 85
          for(let x=j%2?-w/2:0; x<256; x+=w) {
            rect(brick?'#d76a46':'#e94a2c',x+2,y,w-4,59)
            rect(rand()<.5?'#ffdb8536':'#76201a25',x+2,y,w-4,58)
            rect('#ffcd984d',x+2,y+56,w-4,4)
          }
        } else {
          rect(j%2?'#e6a663':'#eab371',0,y,256,58)
          rect('#ffe4a1',0,y+1,256,3)
          for (let k=0;k<6;k++){
            const a=rand()*260-30,b=y+rand()*52+2
            path('#a45a2844',[a,b],[a+55,b+1],[a+92,b-1],[a+48,b+4])
          }
        }
      }
    }
    if (name==='water') {
      rect('#43c2dd',0,0,256,256)
      crease()
      for(let j=0;j<6;j++) {
        const x=rand()*196, y=rand()*242
        path(j%2?'#ddffffa8':'#a6ffff5c',[x,y],[x+46,y-2],[x+41,y+3],[x-2,y+4])
      }
    }
    if (!['paper','water','soil','shingles'].includes(name)) {
      rect('#fffad74d',4,4,248,3);rect('#fffad73b',4,4,3,248)
      rect('#4c2f1730',249,4,4,248);rect('#4c2f172e',4,249,248,4)
    }
    ctx.restore()
  }
  const fibers = ctx.getImageData(0,0,canvas.width,canvas.height)
  const { data } = fibers
  for (let i=0; i<data.length; i+=4) {
    const grain = (rand()+rand()-1)*24
    for (let c=0;c<3;c++) data[i+c] += grain
  }
  ctx.putImageData(fibers,0,0)
  for(let i=0;i<34000;i++) {
    const x=rand()*canvas.width,y=rand()*canvas.height
    path(i%2?'#603e221a':'#fff9ea40',[x,y],[x+rand()*10-5,y+rand()*10-5],[x+.9,y+.2])
  }
  const texture = new THREE.CanvasTexture(canvas)
  texture.colorSpace=THREE.SRGBColorSpace
  texture.anisotropy=4
  // One fine layer carries the same stock through the sky, scenery and interface.
  const grain = document.createElement('canvas')
  grain.width = grain.height = 256
  const g = grain.getContext('2d')
  g.drawImage(canvas,0,0)
  const noise=g.getImageData(0,0,256,256)
  for(let i=0;i<noise.data.length;i+=4) {
    const a=rand()
    noise.data[i+3]=Math.min(100,(255-noise.data[i])*1.8+rand()*17)
    if (a<.5) noise.data[i]=noise.data[i+1]=noise.data[i+2]=36
  }
  g.putImageData(noise,0,0)
  document.body.style.setProperty('--grain','url('+grain.toDataURL()+')')
  return texture
}

// All static cutouts and block faces share a single atlas and geometry batch.
const tint = new THREE.Color()
export class Batch {
  positions=[]
  uvs=[]
  colors=[]
  indices=[]

  face(points,color=0xffffff,style='paper',shade=1,uv) {
    const i=styles.indexOf(style)
    const start=this.positions.length/3
    tint.set(color).multiplyScalar(shade)
    for (const [j,point] of points.entries()) {
      this.positions.push(...point)
      const u=uv ? uv[j][0] : (j===0 || j===3 ? 0 : 1)
      const v=uv ? uv[j][1] : (j<2 ? 0 : 1)
      this.uvs.push((i%grid*tile + inset + u*(tile-2*inset))/(grid*tile),
        1-(Math.floor(i/grid)*tile+inset+(1-v)*(tile-2*inset))/(grid*tile))
      this.colors.push(tint.r,tint.g,tint.b)
      if(j>=2) this.indices.push(start,start+j-1,start+j)
    }
  }

  box(x,y,z,w,h,d,color,style='paper') {
    const l=x-w/2, r=x+w/2, b=y-h/2, t=y+h/2, near=z+d/2, far=z-d/2
    for(const [dx,side] of [[l,r],[r,l]]) {
      const [a,c] = dx===l ? [near,far] : [far,near]
      this.face([[dx,b,a],[side,b,a],[side,t,a],[dx,t,a]],color,style)
      this.face([[dx,b,c],[dx,b,a],[dx,t,a],[dx,t,c]],color,style)
    }
    this.face([[l,t,near],[r,t,near],[r,t,far],[l,t,far]],color,style)
    this.face([[l,b,far],[r,b,far],[r,b,near],[l,b,near]],color,style)
  }

  geometry() {
    const geo=new THREE.BufferGeometry()
    geo.setAttribute('position',new THREE.Float32BufferAttribute(this.positions,3))
    geo.setAttribute('uv',new THREE.Float32BufferAttribute(this.uvs,2))
    geo.setAttribute('color',new THREE.Float32BufferAttribute(this.colors,3))
    geo.setIndex(this.indices)
    geo.computeVertexNormals()
    return geo
  }
}
