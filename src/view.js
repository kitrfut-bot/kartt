import * as THREE from 'three'
import {makePaper} from './paper.js'
import {Terrain} from './terrain.js'
import {cabin} from './cabin.js'
import {makeSky} from './sky.js'
import {createFox} from './fox.js'
import {blocks} from './world.js'

export function createView(canvas,world,player) {
  const renderer = new THREE.WebGLRenderer({canvas,antialias:true,alpha:false})
  const scene = new THREE.Scene()
  const sky=makeSky()
  const camera=new THREE.PerspectiveCamera(61,1,.035,125)
  const direction=new THREE.Vector3()
  const map=makePaper()
  const stock=new THREE.MeshLambertMaterial({vertexColors:true,map,side:THREE.DoubleSide})
  const terrain=new Terrain(scene,stock,world)
  const house=new THREE.Mesh(cabin(world),stock)
  house.receiveShadow=house.castShadow=true
  const fox=createFox()
  const foxPaper=map.clone()
  foxPaper.repeat.set(.22,.22)
  foxPaper.offset.set(.015,.76)
  foxPaper.wrapS=foxPaper.wrapT=THREE.RepeatWrapping
  fox.children[0].material.map=foxPaper
  fox.position.set(.45,3,-3.62)
  fox.rotation.y=.45
  scene.add(fox,sky,house)
  scene.background=new THREE.Color('#4bb9e3')
  scene.fog=new THREE.Fog('#b7ddd6',14,38)
  const sun=new THREE.DirectionalLight('#fff1d4',2.4)
  sun.position.set(-11,19,8)
  sun.castShadow=true
  sun.shadow.mapSize.set(2048,2048)
  Object.assign(sun.shadow.camera,{left:-25,right:25,top:25,bottom:-25,near:.1,far:60})
  sun.shadow.normalBias=.028
  sun.shadow.bias=-.00018
  renderer.shadowMap.enabled=true
  renderer.shadowMap.type=THREE.PCFShadowMap
  renderer.shadowMap.autoUpdate=false
  renderer.shadowMap.needsUpdate=true
  scene.add(sun,new THREE.HemisphereLight('#fffaff','#ffecdf',1.83))

  const selection=new THREE.LineSegments(new THREE.EdgesGeometry(new THREE.BoxGeometry(1.015,1.015,1.015)),
    new THREE.LineBasicMaterial({color:'#fffce4',transparent:true,opacity:.96}))
  scene.add(selection)
  const scraps=[]
  const scrapGeo=new THREE.PlaneGeometry(.115,.087)
  function edit([x,y,z],type) {
    terrain.refresh(x,z)
    if (x>=11 && x<=18 && z>=-16 && z<=-10) {
      house.geometry.dispose()
      house.geometry=cabin(world)
    }
    renderer.shadowMap.needsUpdate=true
    for(let i=0; i<12;i++) {
      const piece=new THREE.Mesh(scrapGeo,new THREE.MeshBasicMaterial({side:THREE.DoubleSide,color:blocks[type][i%2+1]}))
      piece.position.set(x+Math.random(),y+.95,z+Math.random())
      piece.userData.velocity=new THREE.Vector3(Math.random()*3-1.5,Math.random()*3,Math.random()*3-1.5)
      piece.userData.age=0
      scene.add(piece)
      scraps.push(piece)
    }
  }
  let pixelRatio, lastDraw=0, lastMotion=0, slowFrames=0
  function resize(){
    const aspect=innerWidth/innerHeight
    camera.aspect=aspect
    camera.fov=THREE.MathUtils.radToDeg(2*Math.atan(Math.max(.695,Math.min(1.24,.81/aspect))))
    camera.updateProjectionMatrix()
    pixelRatio=Math.min(devicePixelRatio,1.75)
    renderer.setPixelRatio(pixelRatio)
    renderer.setSize(innerWidth,innerHeight,false)
    renderer.render(scene,camera)
  }
  function aim() {
    camera.position.set(player.x,player.y+1.6,player.z)
    camera.rotation.set(-player.pitch,-player.yaw,0,'YXZ')
    sky.position.copy(camera.position)
    const target=world.target(camera.position.toArray(),camera.getWorldDirection(direction).toArray())
    selection.visible=!!target
    if (target) {
      const [x,y,z]=target.cell
      selection.position.set(x+.5,y+.5,z+.5)
    }
    return target
  }
  const ray=new THREE.Raycaster()
  let hop=0
  function pick(x,y) {
    aim()
    ray.setFromCamera({x:x/innerWidth*2-1,y:1-y/innerHeight*2},camera)
    const target=world.target(camera.position.toArray(),ray.ray.direction.toArray())
    const hitFox=ray.intersectObject(fox)[0]
    if(hitFox && (!target || hitFox.distance < camera.position.distanceTo(direction.set(...target.cell)))) {
      hop=.54
      return 'fox'
    }
    return target
  }
  const lastPosition=new THREE.Vector3()
  const lastRotation=new THREE.Quaternion()
  function render(dt,time,now){
    aim()
    const moving=!camera.position.equals(lastPosition) || !camera.quaternion.equals(lastRotation)
    if(moving) lastMotion=now
    lastPosition.copy(camera.position)
    lastRotation.copy(camera.quaternion)
    if(dt>.06) slowFrames=Math.min(6,slowFrames+1)
    // Drop resolution only in motion on devices that miss the frame budget.
    const limited=slowFrames>=4
    const active=moving || now-lastMotion<220 || scraps.length || hop>0
    const ratio=limited && active ? Math.min(pixelRatio,560/innerWidth,600/innerHeight) : pixelRatio
    if(renderer.getPixelRatio()!==ratio) renderer.setPixelRatio(ratio)
    else if(!active && now-lastDraw<(limited?1600:50)) return
    lastDraw=now
    hop=Math.max(0,hop-dt)
    fox.position.y=world.surface(0,-4)+.62*Math.sin(Math.PI*hop/.54)
    fox.userData.animate(time)
    for(let i=scraps.length-1;i>=0;i--) {
      const part=scraps[i], state=part.userData
      state.age+=dt
      part.rotation.x+=dt*7
      part.rotation.y+=dt*11
      part.position.addScaledVector(state.velocity,dt)
      state.velocity.y-=dt*10
      part.scale.setScalar(Math.max(0,1-2*state.age))
      if(state.age>.5) {
        scene.remove(part)
        part.material.dispose()
        scraps.splice(i,1)
      }
    }
    renderer.render(scene,camera)
  }
  aim()
  resize()
  addEventListener('resize',resize)
  return {render,edit,aim,pick}
}
