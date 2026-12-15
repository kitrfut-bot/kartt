export const blocks = {
  grass: ['Grass', '#96c855', '#aa7043'],
  log: ['Log', '#e6b97c', '#a66837'],
  stone: ['Stone', '#c0bfbd', '#979598'],
  leaves: ['Leaves', '#79bf55', '#5ba74e'],
  planks: ['Planks', '#efba72', '#cd874c'],
  brick: ['Brick', '#ef936a', '#c65f46'],
  sand: ['Sand', '#ffe393', '#e9bd74'],
  dirt: ['Earth', '#c7905e', '#ac754d'],
  water: ['Water', '#6adaee', '#3face2'],
  snow: ['Snow', '#fffef4', '#dee9ef'],
  slate: ['Slate', '#848b95', '#636777'],
  pink: ['Blossom', '#ffb7ad', '#ee8c9c'],
  red: ['Poppy', '#ff7960', '#de4538'],
  yellow: ['Sunflower', '#ffe374', '#f6b337'],
  blue: ['Bluebell', '#92bcff', '#608bde'],
  lilac: ['Lilac', '#d6b1ef', '#ac85ce'],
  mint: ['Mint', '#8ddfbb', '#46b4a3'],
  white: ['Ivory', '#fff6db', '#efdcb9'],
}

export const spawn = { x: .5, y: 3, z: .5, yaw: .44, pitch: .188 }
export const limit = 29
export const ceiling = 29

export function random(seed) {
  return () => {
    seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0
    return seed / 4294967296
  }
}

// Coordinates are packed for cheap terrain lookups during collision and meshing.
export const index = (x, y, z) => ((x + 32) * 64 + z + 32) * 32 + y
export const coords = key => [Math.floor(key / 2048) - 32, key % 32, (key >> 5 & 63) - 32]
export const inside = (x,y,z) => Math.abs(x) <= limit && Math.abs(z) <= limit && y >= 0 && y < ceiling

export class World {
  cells = new Map()
  edits = new Map()
  pines = []
  constructor(edits = []) {
    const rand = random(287)
    const treeSpots = []
    for (let x = -limit; x <= limit; x++) {
      for (let z = -limit; z <= limit; z++) {
        const u = .905 * x + .426 * z, d = .426 * x - .905 * z
        const stream = Math.abs(u - (2.45 * Math.cos((d - 1) * .368) + .72)) - 2.39 + Math.max(0, 3.45-d)*.94
        let h = 2, top = 'grass'
        if (stream < 0 && !(x===0 && z===-4)) top = 'water'
        else if (stream < .85 && d > 4) top = rand() < .65 ? 'sand' : 'grass'
        else {
          const roll = .62 * Math.sin(x*.48 + .3) + .58 * Math.cos(z*.48)
          h = 3 + Math.floor(Math.max(0, Math.min(5, stream * .38 - .45, (Math.hypot(u,d*.56)-3)*.51 + roll)))
          if (d > -4 && d < 9 && Math.abs(u) < 4.6) h = 3
        }
        if (x >= 11 && x <= 18 && z >= -17 && z <= -9 || d>5 && d<19 && u>3 && u<8 && stream>1) {
          h = 3
          top = 'grass'
        }
        if (top==='grass' && h===2 && d<10 && u>1) top='sand'
        const garden = x >= 6 && x <= 20 && z >= -18 && z <= -3
        for (let y=0; y<h; y++) this.put(x,y,z, y === h-1 ? top : y < h-2 ? 'stone' : 'dirt')
        if (top === 'grass' && !garden && stream > 1 && Math.hypot(x,z) > 7 && rand() < .083)
          treeSpots.push([x,h,z])
      }
    }
    const trees = []
    const tree = (x,z,size,kind) => {
      const y = this.surface(x,z)
      trees.push([x,z])
      if (kind === 'pine') {
        this.put(x,y,z,'log')
        this.pines.push({x,y,z,size})
        return
      }
      for (let k=0; k<size; k++) this.put(x,y+k,z,'log')
      for (let i=-1; i<=1; i++) for (let j=-1; j<=1; j++) {
        if (Math.abs(i*j) && rand() < .38) continue
        this.put(x+i,y+size,z+j,kind)
        if (!i && !j || !i*j && rand()<.7) this.put(x+i,y+size+1,z+j,kind)
        if ((i || j) && rand()<.5) this.put(x+i,y+size-1,z+j,kind)
      }
    }
    tree(-4,-7,3,'leaves')
    tree(-2,-10,4.6,'pine')
    tree(-1,-13,3.4,'pine')
    tree(10,-3,2,'leaves')
    tree(17,-18,3,'pine')
    tree(10,-17,4.4,'pine')
    for (const [x,,z] of treeSpots) {
      if (trees.some(([a,b]) => Math.hypot(a-x,b-z)<3.6) || Math.abs(x)>27 || Math.abs(z)>27) continue
      if (rand() < .72) tree(x,z,2.7+rand()*3.2,'pine')
      else tree(x,z,2+Math.floor(rand()*2),rand()<.12 ? 'pink' : 'leaves')
    }
    for (let x=9; x<=13; x++) for (let z=-12; z<=-8; z++) {
      if (x!==9 && x!==13 && z!==-12 && z!==-8) continue
      for (let y=3; y<=5; y++) {
        if (z===-8 && x===11 && y<5) continue
        this.put(x+3,y,z-4,(x===9 || x===13) && (z===-8 || z===-12) ? 'log' : 'planks')
      }
    }
    for (const [key,type] of edits) {
      const [x,y,z] = coords(key)
      if (!inside(x,y,z) || y===0 || (type!==null && !Object.hasOwn(blocks,type))) continue
      this.edit(x,y,z,type)
    }
  }

  get(x,y,z) { return inside(x,y,z) ? this.cells.get(index(x,y,z)) : undefined }
  put(x,y,z,type) {
    const key = index(x,y,z)
    if (type) this.cells.set(key,type)
    else this.cells.delete(key)
  }
  edit(x,y,z,type) {
    this.put(x,y,z,type)
    this.edits.set(index(x,y,z),type)
  }
  surface(x,z) {
    for (let y=ceiling-1;y>=0;y--) if (this.get(x,y,z)) return y+1
    return 0
  }

  // Visit crossed cells in ray order; the previous cell is the placement face.
  target(origin, direction) {
    const cell = origin.map(Math.floor)
    const step = direction.map(Math.sign)
    const delta = direction.map(d => d ? Math.abs(1/d) : Infinity)
    const next = origin.map((v,i) => step[i] ? Math.abs((cell[i]+(step[i]>0?1:0)-v)/direction[i]) : Infinity)
    let previous
    while (Math.min(...next) < 16) {
      const axis = next.indexOf(Math.min(...next))
      previous = [...cell]
      cell[axis] += step[axis]
      next[axis] += delta[axis]
      const type = this.get(...cell)
      if (type) return { cell, previous, type }
    }
    return null
  }
}

const radius = .25
export class Player {
  constructor(world) {
    this.world = world
    this.reset()
  }
  reset(portrait = false) {
    Object.assign(this,spawn,{vy:0,grounded:true})
    if (portrait) { this.x-=.76; this.z+=1.48 }
    while (this.collides(this.x,this.y,this.z)) this.y++
  }
  collides(x,y,z,testCell) {
    if (Math.abs(x-.5)>limit+.2 || Math.abs(z-.5)>limit+.2) return true
    for (let i=Math.floor(x-radius); i<=x+radius; i++)
      for (let j=Math.floor(z-radius); j<=z+radius; j++)
        for (let k=Math.floor(y); k<y+1.78; k++) {
          if (testCell ? index(i,k,j)===index(...testCell) : this.world.get(i,k,j)) return true
        }
    return false
  }
  jump() {
    if (!this.grounded) return false
    this.grounded = false
    this.vy = 7.6
    return true
  }
  update(dt,forward,sideways) {
    const scale = dt * 4.2 / Math.max(1,Math.hypot(forward,sideways))
    const cos = Math.cos(this.yaw), sin = Math.sin(this.yaw)
    const dx = (sin*forward+cos*sideways)*scale, dz = (-cos*forward+sin*sideways)*scale
    if (!this.collides(this.x+dx,this.y,this.z)) this.x+=dx
    if (!this.collides(this.x,this.y,this.z+dz)) this.z+=dz
    this.vy -= dt*21
    const nextY = this.y+this.vy*dt
    this.grounded = false
    if (this.collides(this.x,nextY,this.z)) {
      if (this.vy < 0) {
        this.grounded = true
        this.y = Math.floor(nextY)+1
      }
      this.vy = 0
    } else this.y=nextY
  }
}
