import * as THREE from 'three'
import { route } from './route.js'
import { buildRoad } from './road.js'
import { buildTerrain } from './terrain.js'
import { canvasMap } from './scenery.js'
import { createCar } from './car.js'

const quality = {
  low: { scale: 1, distance: 0.54, shadows: 0 },
  medium: { scale: 1.35, distance: 0.77, shadows: 1024 },
  high: { scale: 1.8, distance: 1, shadows: 2048 },
}
const clamp = THREE.MathUtils.clamp
const damp = THREE.MathUtils.damp

async function loadArt(renderer) {
  const loader = new THREE.TextureLoader()
  const textures = {}
  await Promise.all(
    ['asphalt', 'rock', 'ground', 'village', 'trees', 'panorama'].map(async (name) => {
      const map = await loader.loadAsync(import.meta.env.BASE_URL + name + '.webp')
      map.colorSpace = THREE.SRGBColorSpace
      map.wrapS = THREE.RepeatWrapping
      if (name !== 'panorama') map.wrapT = THREE.RepeatWrapping
      map.anisotropy = Math.min(name === 'asphalt' ? 8 : 2, renderer.capabilities.getMaxAnisotropy())
      textures[name] = map
    }),
  )
  return textures
}

function skyDome(map) {
  const sky = new THREE.Mesh(
    new THREE.SphereGeometry(590, 32, 16),
    new THREE.ShaderMaterial({
      side: THREE.BackSide,
      depthWrite: false,
      uniforms: { panorama: { value: map } },
      vertexShader: `
      varying vec3 ray;
      void main() {
        ray = position;
        gl_Position = projectionMatrix * modelViewMatrix * vec4(position,1.);
      }`,
      fragmentShader: `
      varying vec3 ray;
      uniform sampler2D panorama;
      void main() {
        float u = .5 + atan(ray.x,-ray.z)/6.2831853;
        float v = .327 + 1.12*ray.y/max(length(ray.xz),.001);
        gl_FragColor = texture2D(panorama,vec2(u,v));
        gl_FragColor.rgb = mix(gl_FragColor.rgb,vec3(.043,.234,.49),smoothstep(.83,1.04,v));
        #include <colorspace_fragment>
      }`,
    }),
  )
  sky.renderOrder = -1
  return sky
}

function reflections(panorama) {
  const texture = canvasMap(512, 256, (ctx, w, h) => {
    const gradient = ctx.createLinearGradient(0, 0, 0, h)
    for (const [t, color] of [
      [0, '#649de4'],
      [0.35, '#a1d8ff'],
      [0.46, '#ffffff'],
      [0.51, '#566457'],
      [0.62, '#66605d'],
      [1, '#372e29'],
    ])
      gradient.addColorStop(t, color)
    ctx.fillStyle = gradient
    ctx.fillRect(0, 0, w, h)
    ctx.drawImage(panorama.image, 0, 68, w, 90)
    ctx.fillStyle = '#fffbea'
    ctx.fillRect(44, 69, 120, 11)
    ctx.fillRect(354, 54, 87, 23)
  })
  texture.mapping = THREE.EquirectangularReflectionMapping
  return texture
}

function contactShadow() {
  const map = canvasMap(128, 256, (c, w, h) => {
    c.filter = 'blur(7px)'
    c.fillStyle = 'rgba(0,0,0,.88)'
    c.fillRect(15, 14, w - 30, h - 28)
  })
  const mesh = new THREE.Mesh(
    new THREE.PlaneGeometry(2.62, 5.47),
    new THREE.MeshBasicMaterial({ map, transparent: true, depthWrite: false }),
  )
  mesh.rotation.x = -Math.PI / 2
  mesh.position.y = 0.027
  return mesh
}

export async function createScene(canvas) {
  const renderer = new THREE.WebGLRenderer({
    canvas,
    antialias: devicePixelRatio < 2,
    powerPreference: 'high-performance',
    alpha: false,
  })
  const scene = new THREE.Scene()
  const camera = new THREE.PerspectiveCamera(52, 1, 0.08, 700)
  const textures = await loadArt(renderer)
  const sky = skyDome(textures.panorama)
  scene.add(sky)
  scene.environment = reflections(textures.panorama)
  scene.environmentIntensity = 0.82
  scene.fog = new THREE.FogExp2(0xb9cfd5, 0.0051)
  const sun = new THREE.DirectionalLight(0xffefcf, 3.04)
  sun.position.set(-36, 43, 20)
  sun.shadow.bias = -0.00026
  sun.shadow.normalBias = 0.021
  Object.assign(sun.shadow.camera, { left: -24, right: 24, bottom: -24, top: 24, near: 1, far: 130 })
  renderer.shadowMap.type = THREE.PCFSoftShadowMap
  scene.add(new THREE.HemisphereLight(0xe5f3ff, 0xe4c9ac, 1.29), sun, sun.target)
  buildTerrain(scene, textures)
  buildRoad(scene, textures)
  const batches = scene.children.filter((obj) => obj.isInstancedMesh)
  const slopes = scene.children.filter((obj) => obj.isLOD)
  const car = createCar()
  const rig = new THREE.Group()
  rig.add(car.group, contactShadow())
  scene.add(rig)
  let preset,
    width,
    height,
    scale,
    yaw,
    grade,
    fpsSeconds = 0,
    frames = 0
  const target = new THREE.Vector3()
  const desired = new THREE.Vector3()

  function resize() {
    width = canvas.clientWidth
    height = canvas.clientHeight
    const pixels = Math.min(devicePixelRatio, preset.scale, Math.sqrt(2850000 / (width * height)))
    renderer.setDrawingBufferSize(width, height, pixels * scale)
    camera.aspect = width / height
    camera.updateProjectionMatrix()
  }

  function graphics(name) {
    preset = quality[name]
    frames = fpsSeconds = 0
    scale = 1
    for (const lod of slopes) lod.levels[1].distance = 185 + 135 * preset.distance
    renderer.shadowMap.enabled = sun.castShadow = !!preset.shadows
    sun.shadow.mapSize.setScalar(preset.shadows)
    if (sun.shadow.map) {
      sun.shadow.map.dispose()
      sun.shadow.map = null
    }
    resize()
  }

  function menuCamera() {
    const aspect = width / height
    const portrait = aspect <= 1
    const rise = portrait ? 1.9 : 1.54
    camera.position.set(-4.65, rise, 7.03)
    camera.lookAt(0, 0.74, 0)
    const span = portrait ? Math.max(5.9, 8.9 * aspect) : clamp((9.7 * aspect) / 1.8, 9.45, 11.6)
    camera.fov = (2 * Math.atan(span / (17.15 * aspect)) * 180) / Math.PI
    const cx = portrait ? 0.52 : 0.656,
      cy = portrait ? 0.536 : 0.673
    camera.setViewOffset(width, height, width * (0.5 - cx), height * (0.5 - cy), width, height)
    yaw = undefined
  }

  function follow(v, p, dt, hood) {
    camera.clearViewOffset()
    const velocity = Math.abs(v.speed) / 50
    const snap = yaw === undefined
    const angle = v.yaw * 0.65 + p.heading * 0.35
    yaw = snap ? angle : damp(yaw, angle, 7, dt)
    grade = snap ? p.grade : damp(grade, p.grade, 9, dt)
    const back = hood ? -0.53 : 7.14 + velocity * 0.86
    const facing = hood ? v.yaw : yaw
    desired.set(p.x - Math.sin(facing) * back, p.y + (hood ? 1.23 : 2.96) - grade * back, p.z + Math.cos(facing) * back)
    camera.position.copy(desired)
    const look = route.sample(v.s + 10, v.offset)
    target.set(p.x + Math.sin(facing) * 10, p.y + grade * 10 + (hood ? 0.79 : -0.57), p.z - Math.cos(facing) * 10)
    if (!hood) {
      target.x = THREE.MathUtils.lerp(target.x, look.x, 0.36)
      target.z = THREE.MathUtils.lerp(target.z, look.z, 0.36)
    }
    camera.lookAt(target)
    camera.fov = (hood ? 65 : 54) + velocity * 9 + Math.max(0, 1 - width / height) * 26
    camera.updateProjectionMatrix()
  }

  function draw(vehicle, { menu, hood, brake, dt }) {
    const p = route.sample(vehicle.s, vehicle.offset)
    rig.position.set(p.x, p.y + 0.008, p.z)
    rig.rotation.set(Math.atan(p.grade), -vehicle.yaw, 0, 'YXZ')
    car.update({
      steer: vehicle.steer,
      wheelAngle: vehicle.wheelAngle,
      brake,
      roll: vehicle.roll,
      pitch: vehicle.pitch,
      bounce: vehicle.bounce,
    })
    if (menu) menuCamera()
    else follow(vehicle, p, dt, hood)
    sky.position.copy(camera.position)
    sun.target.position.copy(rig.position)
    sun.position.set(-36, 43, 20).add(rig.position)
    for (const mesh of batches) {
      const range = mesh.userData.range * preset.distance
      mesh.visible = mesh.boundingSphere.center.distanceToSquared(camera.position) < range * range
    }
    // Resizing clears the framebuffer, so always do it before rendering.
    if (!menu && dt > 0) {
      fpsSeconds += dt
      frames++
      if (fpsSeconds > 2) {
        const fps = frames / fpsSeconds
        const next = clamp(scale + (fps < 38 ? -0.12 : fps > 56 ? 0.04 : 0), 0.58, 1)
        if (next !== scale) {
          scale = next
          resize()
        }
        frames = fpsSeconds = 0
      }
    }
    renderer.render(scene, camera)
  }
  return { draw, resize, graphics }
}
