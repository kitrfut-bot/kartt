import { Batch } from './paper.js'
import { index } from './world.js'

export function cabin(world) {
  const b=new Batch()
  const timber='#864426', trim='#fff6d8'
  const intact=(x,y,z)=>!world.edits.has(index(x+3,y,z-4))
  if (intact(11,5,-8)) {
    for (const z of [-7,-12]) {
      b.face([[9,6,z],[14,6,z],[11.5,8.4,z]],'#ffdc99')
      b.box(11.5,6,z,5.08,.18,.18,timber)
      b.box(11.5,7.1,z,.15,2.2,.14,timber)
      b.box(11.5,6.98,z,.97,.94,.16,trim)
      b.box(11.5,6.98,z,.75,.75,.2,'#4c4541')
      b.box(11.5,6.98,z,.072,.76,.23,trim)
      b.box(11.5,6.98,z,.76,.072,.23,trim)
    }
    for(const side of [-1,1]) {
      const x=11.5+side*3.06
      for (let k=0;k<2;k++) {
        const y=5.75+k*.19
        const t=y+2.72
        for(let j=0;j<3;j++) {
          const z=-12.6+j*2.07
          b.face([[x,y,z],[x,y,z+2.08],[11.5,t,z+2.08],[11.5,t,z]],k?'#ffefdc':'#913921',k?'shingles':'paper')
        }
        if (!k) continue
        for (const z of [-6.38,-12.6]) {
          b.face([[x,y,z],[x,y-.21,z],[11.5,t-.21,z],[11.5,t,z]],trim)
        }
        b.box(x,y-.1,-9.49,.12,.22,6.26,'#bc3b24')
      }
    }
    b.box(11.5,8.6,-9.5,.25,.16,6.26,'#be3d21')
    b.box(12.83,7.96,-11.15,.78,2.6,.81,'#ffead8','brick')
    b.box(12.83,9.26,-11.15,1,.29,1,'#714739')
  }
  const windowAt=(x,z,side)=>{
    const panel=(h,w,d,depth,top,color)=>b.box(x-(side?depth:0),top,z+(side?0:depth),side?d:w,h,side?w:d,color)
    panel(1.38,1.32,.12,.02,4.59,timber)
    panel(1.19,1.16,.12,.08,4.59,'#fff3d4')
    panel(1.02,.97,.12,.09,4.59,'#6f999a')
    panel(.98,.08,.1,.12,4.59,'#ffecc8')
    panel(.08,1,.1,.12,4.59,'#ffecc8')
    panel(.14,1.55,.25,.12,3.91,timber)
  }
  if(intact(9,4,-10)) windowAt(9,-9.5,true)
  for (const x of [10,12]) if(intact(x,4,-8)) windowAt(x+.5,-7,false)
  for (const x of [11,12]) b.box(x,4,-6.96,.14,2,.12,timber)
  b.box(11.5,5,-6.96,1.2,.12,.19,timber)
  for (const x of [8,9,10,13,14,15]) {
    if(!intact(x,2,-6)) continue
    b.box(x+.4,3.46,-5.53,.15,.93,.14,'#a16532')
    b.box(x+.4,3.93,-5.53,.18,.1,.18,'#ffcf86')
    if(x!==10 && x!==15) for(const y of [3.31,3.7]) b.box(x+.89,y,-5.5,1,.14,.11,'#d99853')
  }
  return b.geometry().translate(3,0,-4)
}
