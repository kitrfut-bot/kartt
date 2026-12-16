import * as THREE from 'three'
import { instances, canvasMap } from './scenery.js'
import { route } from './route.js'

function ribbon(scene, first, last, profile, material, repeat = 10) {
  const positions = [],
    colors = [],
    uv = [],
    indices = []
  const n = profile.length
  for (let s = first; s <= last; s++) {
    profile.forEach(([offset, height, color, u], j) => {
      const p = route.sample(s, offset)
      const i = positions.length / 3
      positions.push(p.x, p.y + height, p.z)
      colors.push(...new THREE.Color(color).toArray())
      uv.push(u, s / repeat)
      if (s > first && j > 0) indices.push(i - n - 1, i - n, i, i - n - 1, i, i - 1)
    })
  }
  const geo = new THREE.BufferGeometry()
  geo.setAttribute('position', new THREE.Float32BufferAttribute(positions, 3))
  geo.setAttribute('color', new THREE.Float32BufferAttribute(colors, 3))
  geo.setAttribute('uv', new THREE.Float32BufferAttribute(uv, 2))
  geo.setIndex(indices)
  geo.computeVertexNormals()
  const mesh = new THREE.Mesh(geo, material)
  mesh.receiveShadow = true
  scene.add(mesh)
}

const asphalt = [
  [-7.6, -1.4, 0x565040, 0],
  [-6.9, -0.09, 0xc5b390, 0.08],
  [-5.1, 0, 0x978870, 0.23],
  [-4.8, 0, 0xa3a19c, 0.26],
  [-4.15, 0, 0x848381, 0.32],
  [-3.8, 0, 0xa3a1a0, 0.35],
  [-3, 0, 0x908f91, 0.43],
  [-2, 0, 0xa4a2a0, 0.52],
  [-1.2, 0, 0x908f91, 0.6],
  [-0.35, 0, 0xa6a3a2, 0.69],
  [0, 0, 0x999695, 0.72],
]

function chevron() {
  return canvasMap(256, 288, (c, w, h) => {
    c.fillStyle = '#242426'
    c.fillRect(0, 0, w, h)
    c.fillStyle = '#ffbf0c'
    c.fillRect(6, 6, w - 12, h - 12)
    c.fillStyle = '#171a1d'
    c.beginPath()
    c.moveTo(23, 6)
    for (const [x, y] of [
      [124, 6],
      [236, 144],
      [124, 282],
      [23, 282],
      [139, 144],
    ])
      c.lineTo(x, y)
    c.fill()
  })
}

function banner(number, finish) {
  return canvasMap(1024, 128, (c, w, h) => {
    c.fillStyle = '#171c20'
    c.fillRect(0, 0, w, h)
    c.fillStyle = '#ffcc14'
    c.fillRect(0, 119, w, 9)
    c.textAlign = 'center'
    c.fillStyle = 'white'
    c.font = 'italic 900 95px "Barlow", sans-serif'
    c.fillText(finish ? 'FINISH' : 'CHECKPOINT  0' + number, 512, 91)
    for (let i = 0; i < 4; i++) {
      for (let j = 0; j < 4; j++) {
        if ((i + j) % 2) continue
        c.fillStyle = finish ? '#fff' : '#ffcc14'
        for (const x of [0, 904]) c.fillRect(x + i * 30, j * 30, 30, 30)
      }
    }
  })
}

export function buildRoad(scene, textures) {
  const surface = new THREE.MeshLambertMaterial({ map: textures.asphalt, vertexColors: true })
  const paint = new THREE.MeshLambertMaterial({
    vertexColors: true,
    polygonOffset: true,
    polygonOffsetFactor: -1,
    polygonOffsetUnits: -2,
  })
  const metal = new THREE.MeshLambertMaterial({ vertexColors: true, side: THREE.DoubleSide })
  const boxes = instances(scene, new THREE.BoxGeometry(), new THREE.MeshLambertMaterial(), { range: 230 })
  const gates = instances(scene, new THREE.BoxGeometry(), new THREE.MeshLambertMaterial(), { range: 980 })
  const signs = instances(
    scene,
    new THREE.PlaneGeometry(),
    new THREE.MeshBasicMaterial({ map: chevron(), side: THREE.DoubleSide }),
    { range: 260 },
  )
  const road = asphalt.concat(
    asphalt
      .slice(0, -1)
      .reverse()
      .map(([x, y, c, u]) => [-x, y, c, 1.44 - u]),
  )
  for (let first = -42; first < route.length + 55; first += 120) {
    const last = Math.min(first + 120, route.length + 55)
    ribbon(scene, first, last, road, surface)
    for (const side of [-1, 1]) {
      for (const [offset, width, color] of [
        [0.158, 0.132, 0xffbc27],
        [4.18, 0.165, 0xfef9e8],
      ]) {
        ribbon(
          scene,
          first,
          last,
          [-0.5, 0.5].map((k) => [side * offset + width * k, 0.012, color, 0]),
          paint,
        )
      }
      const rail = [
        [0, 0.4, 0x494a48],
        [-0.085, 0.46, 0x959596],
        [-0.09, 0.5, 0xeeeeef],
        [0, 0.58, 0x80817f],
        [-0.085, 0.64, 0xa1a2a0],
        [-0.085, 0.7, 0xf7f8f8],
        [0.02, 0.74, 0xdbdddd],
      ]
      ribbon(
        scene,
        first,
        last,
        rail.map(([x, y, c]) => [side * (5.32 + x), y, c, 0]),
        metal,
      )
    }
  }
  function place(s, offset, height, w, h, d, color, yaw = 0, batch = boxes) {
    const p = route.sample(s, offset)
    batch.add(p.x, p.y + height, p.z, w, h, d, p.heading + yaw, color)
  }
  for (let s = -39; s <= route.length + 49; s += 3) {
    for (const side of [-1, 1]) {
      place(s, side * 5.44, 0.31, 0.135, 0.85, 0.145, 0x727676)
      if (s % 12 === 0) {
        place(s, side * 5.34, 0.835, 0.15, 0.24, 0.11, 0x343436)
        place(s, side * 5.34, 0.856, 0.12, 0.138, 0.13, side < 0 ? 0xffbc17 : 0xff5822)
      }
    }
    if (s % 9 === 0) place(s, 0, 0.018, 0.105, 0.026, 0.145, 0xfbe18e)
    if (s % 12 || Math.abs(route.sample(s).curvature) < 0.013) continue
    const side = -Math.sign(route.sample(s).curvature)
    place(s, side * 5.68, 1.04, 0.08, 2.25, 0.08, 0x7a7770)
    place(s, side * 5.68, 1.7, 0.89, 1, 1, 0xffffff, -side * 0.35 + (side > 0 ? Math.PI : 0), signs)
  }
  for (const s of [3, route.length]) {
    for (let i = 0; i < 24; i++) {
      for (let j = 0; j < 2; j++) {
        place(s + j * 0.36, (i - 11.5) * 0.35, 0.013, 0.35, 0.012, 0.36, (i + j) % 2 ? 0xf2eee2 : 0x2e3033)
      }
    }
  }
  route.gates.forEach((s, index) => {
    const p = route.sample(s)
    const sign = new THREE.Mesh(
      new THREE.PlaneGeometry(10.55, 1.32),
      new THREE.MeshBasicMaterial({ map: banner(index + 1, s === route.length) }),
    )
    sign.position.set(p.x, p.y + 5.75, p.z)
    sign.rotation.y = -p.heading
    scene.add(sign)
    place(s + 0.12, 0, 5.75, 10.65, 1.39, 0.22, 0x1b2022, 0, gates)
    place(s, 0, 0.017, 10.4, 0.014, 0.22, 0xffc400)
    for (const side of [-1, 1]) {
      place(s, 5.15 * side, 2.58, 0.36, 5.16, 0.44, 0x21272b, 0, gates)
      for (let j = 0; j < 6; j++) place(s, 5.15 * side, 0.73 * j + 0.82, 0.38, 0.44, 0.46, 0xffcd14, 0, gates)
    }
  })
  gates.finish()
  boxes.finish()
  signs.finish()
}
