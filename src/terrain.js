import * as THREE from 'three'
import { instances, randomSource } from './scenery.js'
import { route } from './route.js'

const size = 2,
  nx = 252,
  nz = 752
const X = (i) => i * size - 184
const Z = (j) => 108 - j * size
const smooth = (x) => {
  const t = Math.min(1, Math.max(0, x))
  return t * t * (3 - 2 * t)
}

// Stamp the road into a continuous heightfield; use the nearest section even
// where switchbacks run parallel, so the ground never cuts through the tarmac.
function heightfield() {
  const n = nx * nz,
    field = new Float32Array(n),
    distances = new Float32Array(n).fill(1e9)
  const closest = new Int16Array(n)
  for (let s = -44; s <= route.length + 62; s += 2) {
    const p = route.sample(s)
    const row = Math.round((Z(0) - p.z) / size)
    for (let j = Math.max(0, row - 94); j < Math.min(nz, row + 95); j++) {
      const dz = (p.z - Z(j)) ** 2
      for (let i = 0; i < nx; i++) {
        const k = i + j * nx,
          d = dz + (X(i) - p.x) ** 2
        if (d < distances[k]) {
          closest[k] = s
          distances[k] = d
        }
      }
    }
  }
  const { sin, cos } = Math
  const rand = randomSource(33)
  for (let j = 0; j < nz; j++) {
    for (let i = 0; i < nx; i++) {
      const k = i + j * nx,
        x = X(i),
        z = Z(j)
      const d = (distances[k] = Math.sqrt(distances[k]))
      const p = route.sample(closest[k])
      const wave = sin(x * 0.061 + sin(z * 0.057)) * cos(z * 0.042) + 0.36 * cos(x * 0.21 + z * 0.12)
      const rough = 0.37 * cos(z * 0.31 + x * 0.18) + rand() * 0.46
      const highlands = x - 58 + sin(z * 0.029) * 25 + 18 * sin(z * 0.011)
      const base = -z * 0.047 + highlands * 0.16 + (wave + 0.16) * Math.min(10, d * 0.18) + rough * 2
      const slope = 0.52 + sin(z * 0.046) * 0.36 + sin(x * 0.21) * 0.13
      const up = (x - p.x) * Math.cos(p.heading) + (z - p.z) * Math.sin(p.heading) > 0
      const bank = up ? slope : -0.9
      const side = p.y - 0.36 + bank * Math.max(0, d - 7) + smooth((d - 7) / 5) * rough
      let h = THREE.MathUtils.lerp(side, base, smooth((d - 13) / 56))
      h += smooth((d - 20) / 16) * (0.98 - ((h + 256) % 2.5)) * 0.65
      // The starting ridge looks out across the lower valley.
      const opening = smooth((z + 315) / 148)
      const valley = -z * 0.017 - 5 - Math.min(56, d * 0.38) + wave * 5
      const ridge = Math.exp(-(((x - 84) / 36) ** 2 + ((z + 27) / 38) ** 2))
      const view = valley + ridge * (19 + Math.min(14, d * 0.26))
      const foothills = smooth((x - 138) / 69) * smooth((z + 435) / 235)
      field[k] = THREE.MathUtils.lerp(h, view, opening * smooth((d - 6) / 13)) - foothills * 91
    }
  }
  function interpolate(grid, x, z) {
    const a = (x - X(0)) / size,
      b = (Z(0) - z) / size
    const u = Math.floor(a),
      v = Math.floor(b)
    const k = u + v * nx
    return THREE.MathUtils.lerp(
      THREE.MathUtils.lerp(grid[k], grid[k + 1], a - u),
      THREE.MathUtils.lerp(grid[k + nx], grid[k + nx + 1], a - u),
      b - v,
    )
  }
  return { field, distances, height: (x, z) => interpolate(field, x, z), gap: (x, z) => interpolate(distances, x, z) }
}

// Keep every tile-edge vertex so adjacent levels meet without cracks.
function coarseIndices(width, height) {
  const indices = []
  for (let z = 0; z < height - 1; z += 3) {
    for (let x = 0; x < width - 1; x += 3) {
      const right = Math.min(x + 3, width - 1),
        bottom = Math.min(z + 3, height - 1)
      const a = z * width + x,
        b = z * width + right,
        c = bottom * width + right,
        d = bottom * width + x
      if (x > 0 && z > 0 && right < width - 1 && bottom < height - 1) {
        indices.push(a, b, c, a, c, d)
        continue
      }
      const centre = a + width + 1
      for (const [from, to, step] of [
        [a, b, z === 0 ? 1 : b - a],
        [b, c, right === width - 1 ? width : c - b],
        [c, d, bottom === height - 1 ? -1 : d - c],
        [d, a, x === 0 ? -width : a - d],
      ]) {
        for (let i = from; i !== to; i += step) indices.push(i, i + step, centre)
      }
    }
  }
  return indices
}

function buildSlopes(scene, ground, map) {
  const material = new THREE.MeshLambertMaterial({ map, vertexColors: true })
  for (let col = 0; col < nx - 1; col += 63) {
    for (let row = 0; row < nz - 1; row += 63) {
      const points = [],
        uv = [],
        colors = [],
        indices = []
      const width = Math.min(64, nx - col)
      for (let j = row; j <= Math.min(row + 63, nz - 1); j++) {
        for (let i = col; i < col + width; i++) {
          const k = i + j * nx,
            h = ground.field[k],
            d = ground.distances[k]
          const x = X(i),
            z = Z(j),
            v = points.length / 3
          points.push(x, h, z)
          uv.push((x + h * 0.5) / 24, (z + h * 0.6) / 24)
          const tint = 0.62 + 0.18 * Math.sin(z * 0.15 + x * 0.22) + 0.24 * Math.cos(x * 0.11 - z * 0.08)
          const shade = THREE.MathUtils.lerp(0.42, tint, smooth((d - 6) / 7))
          colors.push(shade, shade, shade)
          if (j > row && i > col) indices.push(v - width - 1, v - width, v, v - width - 1, v, v - 1)
        }
      }
      const geo = new THREE.BufferGeometry()
      geo.setAttribute('position', new THREE.Float32BufferAttribute(points, 3))
      geo.setAttribute('uv', new THREE.Float32BufferAttribute(uv, 2))
      geo.setAttribute('color', new THREE.Float32BufferAttribute(colors, 3))
      geo.setIndex(indices)
      geo.computeVertexNormals()
      const far = new THREE.BufferGeometry()
      for (const [key, attribute] of Object.entries(geo.attributes)) far.setAttribute(key, attribute)
      far.setIndex(coarseIndices(width, points.length / 3 / width))
      const nearMesh = new THREE.Mesh(geo, material)
      const farMesh = new THREE.Mesh(far, material)
      nearMesh.receiveShadow = true
      const tile = new THREE.LOD()
      tile.position.set(X(col + 31), 0, Z(row + 31))
      nearMesh.position.copy(tile.position).negate()
      farMesh.position.copy(nearMesh.position)
      tile.addLevel(nearMesh, 0)
      tile.addLevel(farMesh, 300, 0.05)
      scene.add(tile)
    }
  }
}

export function buildTerrain(scene, textures) {
  const ground = heightfield()
  buildSlopes(scene, ground, textures.ground)
  const { height, gap } = ground
  const rand = randomSource(7322)
  const rockMat = new THREE.MeshLambertMaterial({ map: textures.rock, flatShading: true })
  const rocks = instances(scene, new THREE.DodecahedronGeometry(1, 0), rockMat, { range: 170 })
  const houseMat = new THREE.MeshLambertMaterial({ map: textures.village })
  const villas = instances(scene, new THREE.BoxGeometry(), houseMat, { range: 390 })
  const towers = instances(scene, new THREE.CylinderGeometry(0.43, 0.55, 1, 8), houseMat, { range: 390 })
  const roofs = instances(scene, new THREE.BoxGeometry(), new THREE.MeshLambertMaterial(), { range: 390 })
  const treeBatch = []
  function plant(x, z, h, kind) {
    const y = height(x, z) - 0.16 * h,
      w = h * [1.28, 1.58, 0.69, 1.6][kind]
    const tint = 0.5 + rand() * 0.57
    const c = new THREE.Color(tint, tint * 0.99, tint * 0.95)
    const a = rand() * Math.PI
    for (let i = 0; i < 2; i++) {
      treeBatch.push([x, y + h * 0.5, z, w, h, 1, a + (i * Math.PI) / 2, c, kind])
    }
  }
  function village(x, z, count) {
    const sites = []
    for (let i = 0; i < count; i++) {
      const u = x + rand() * 58 - 29,
        v = z + rand() * 44 - 22
      if (gap(u, v) < 15 || sites.some(([a, b]) => Math.hypot(a - u, b - v) < 6.4)) continue
      sites.push([u, v])
      const w = 5 + rand() * 3.8,
        h = 5 + rand() * 7,
        angle = rand() * 0.55
      const y = height(u, v) + h * 0.63
      const color = [0xfff1df, 0xe6d7bd, 0xf3dec2, 0xffe8cf][i % 4]
      if (i % 5 === 0) {
        towers.add(u, y - h * 0.45, v, w * 1.05, h * 1.7, w * 1.05, angle, color)
        towers.add(u, y + h * 0.44, v, w * 0.95, 0.65, w * 0.95, angle, 0xffffff)
      } else {
        villas.add(u, y - h * 0.69, v, w, h * 1.38, w * 0.9, angle, color)
        roofs.add(u, y + 0.21, v, w * 1.04, 0.44, w * 0.94, angle, 0xffeace)
        if (i % 3 === 0) villas.add(u, y + 1.25, v, w * 0.65, 2.55, w * 0.6, angle, color)
      }
    }
  }
  for (const [x, z, n] of [
    [79, -34, 23],
    [132, -149, 21],
    [-62, -135, 36],
    [141, -320, 28],
    [67, -490, 13],
    [98, -614, 30],
    [-30, -738, 23],
    [198, -895, 23],
    [121, -1095, 37],
    [5, -1180, 25],
  ])
    village(x, z, n)
  for (let i = 0; i < 7500; i++) {
    const x = -114 + rand() * 335,
      z = 44 - rand() * 1360
    const d = gap(x, z)
    if (d < 10 || (z > -90 && x < 35 && x > -36 && d < 18)) continue
    const tall = rand() < 0.58
    plant(x, z, tall ? 3 + rand() * 6 : 1.8 + rand() * 4, tall ? (rand() < 0.55 ? 0 : 2) : 1)
    if (rand() < 0.14 && d > 18) {
      const radius = 3 + rand() * 6
      rocks.add(x, height(x, z) - 1, z, radius, radius * (0.54 + rand()), radius * 0.81, rand() * 4, 0xffefce)
    }
  }
  for (let s = -24; s < route.length + 25; s += 0.84) {
    for (const side of [-1, 1]) {
      const p = route.sample(s, side * (7.4 + rand() * 2.3))
      const h = height(p.x, p.z)
      if (rand() < 0.67) {
        const size = 0.35 + rand() * 1.35
        rocks.add(p.x, h, p.z, size, size * (0.42 + rand() * 0.8), size * 0.88, rand() * 5, 0xe8d9bd)
      }
      if (rand() < 0.74) plant(p.x, p.z, 0.6 + rand() * 1.85, rand() < 0.5 ? 3 : 1)
      if (side > 0 && rand() < 0.46 && (s < -14 || s > 70)) {
        const q = route.sample(s, 10.9 + rand() * 3.5)
        const size = 2.3 + rand() * 2.95
        rocks.add(q.x, height(q.x, q.z) - 1, q.z, size * 0.93, size * 1.1, size, rand() * 6, 0xffe2bb)
      }
    }
  }
  // Pack species by column of the atlas. Static UVs keep depth and color passes aligned.
  for (let kind = 0; kind < 4; kind++) {
    const geo = new THREE.PlaneGeometry()
    const uv = geo.attributes.uv
    for (let i = 0; i < uv.count; i++) uv.setX(i, (uv.getX(i) * 0.996 + 0.002 + kind) / 4)
    const batch = instances(
      scene,
      geo,
      new THREE.MeshBasicMaterial({
        map: textures.trees,
        alphaTest: 0.41,
        side: THREE.DoubleSide,
      }),
      { range: kind === 3 ? 85 : 280, cell: 140 },
    )
    for (const row of treeBatch) if (row[8] === kind) batch.add(...row.slice(0, 8))
    batch.finish()
  }
  for (const batch of [rocks, villas, towers, roofs]) batch.finish()
}
