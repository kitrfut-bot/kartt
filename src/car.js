import * as THREE from 'three'

const { lerp, smoothstep, clamp } = THREE.MathUtils
const tau = Math.PI * 2
const range = (n, from = 0, to = 1) => Array.from({ length: n + 1 }, (_, i) => lerp(from, to, i / n))
const mix = (a, b, t) => a.map((v, i) => lerp(v, b[i], t))
const shift = ([x, y, z], dx, dy, dz) => [x + dx, y + dy, z + dz]

// Interpolate the loft stations without rounding off the wheel-arch shoulders.
function section(stations, z) {
  let i = 1
  while (i < stations.length - 1 && stations[i][0] < z) i++
  const a = stations[Math.max(i - 2, 0)]
  const b = stations[i - 1], c = stations[i]
  const d = stations[Math.min(i + 1, stations.length - 1)]
  const span = c[0] - b[0]
  const t = clamp((z - b[0]) / span, 0, 1)
  return b.slice(1).map((v, j) => {
    const k = j + 1
    const m = (c[k] - a[k]) / (c[0] - a[0])
    const n = (d[k] - b[k]) / (d[0] - b[0])
    return lerp(v, c[k], t * t * (3 - 2 * t)) + span * t * (1 - t) * lerp(m, -n, t)
  })
}

// Keep each rigid assembly to one indexed draw per finish. Each row is a
// cross-section; separate sheets preserve the sharp panel breaks.
class Panels {
  batches = new Map()

  sheet(material, steps, row, tint = 0xffffff) {
    if (!this.batches.has(material)) this.batches.set(material, { xyz: [], rgb: [], index: [] })
    const { xyz, rgb, index } = this.batches.get(material)
    const color = new THREE.Color(tint)
    const samples = Array.isArray(steps) ? steps : range(steps)
    for (let i = 0; i < samples.length; i++) {
      const points = row(samples[i])
      const start = xyz.length / 3
      for (let j = 0; j < points.length; j++) {
        xyz.push(...points[j])
        rgb.push(color.r, color.g, color.b)
        if (i && j) {
          const k = start + j, l = k - points.length
          index.push(l - 1, l, k - 1, k - 1, l, k)
        }
      }
    }
  }

  line(material, points, radius, tint, steps = points.length - 1) {
    const curve = new THREE.CatmullRomCurve3(points.map(p => new THREE.Vector3(...p)))
    const { normals, binormals } = curve.computeFrenetFrames(steps, false)
    const ring = range(5, 0, tau)
    const path = curve.getSpacedPoints(steps)
    this.sheet(material, path.map((_, i) => i), i => ring.map(t => path[i].clone()
      .addScaledVector(normals[i], radius * Math.cos(t))
      .addScaledVector(binormals[i], radius * Math.sin(t)).toArray()), tint)
  }

  solid(material, front, back, tint) {
    for (let i = 0; i < front.length; i++) {
      const next = (i + 1) % front.length
      this.sheet(material, [i, next], j => [front[j], back[j]], tint)
    }
    for (const face of [front, back]) {
      this.sheet(material, face.slice(1), p => [face[0], p], tint)
    }
  }

  mirror() {
    for (const { xyz, rgb, index } of this.batches.values()) {
      const reflected = []
      const size = xyz.length
      for (let i = 0; i < size; i += 3) {
        if (xyz[i] === 0) {
          reflected.push(i / 3)
        } else {
          reflected.push(xyz.length / 3)
          xyz.push(-xyz[i], xyz[i + 1], xyz[i + 2])
          rgb.push(rgb[i], rgb[i + 1], rgb[i + 2])
        }
      }
      const count = index.length
      for (let i = 0; i < count; i += 3) {
        index.push(reflected[index[i + 2]], reflected[index[i + 1]], reflected[index[i]])
      }
    }
  }

  build() {
    const group = new THREE.Group()
    for (const [material, { xyz, rgb, index }] of this.batches) {
      const geometry = new THREE.BufferGeometry()
      geometry.setAttribute('position', new THREE.Float32BufferAttribute(xyz, 3))
      geometry.setAttribute('color', new THREE.Float32BufferAttribute(rgb, 3))
      geometry.setIndex(index)
      geometry.computeVertexNormals()
      const mesh = new THREE.Mesh(geometry, material)
      mesh.castShadow = mesh.receiveShadow = true
      group.add(mesh)
    }
    return group
  }
}

function finishes() {
  const base = { vertexColors: true, side: THREE.DoubleSide }
  const standard = (metalness, roughness) => new THREE.MeshStandardMaterial({ ...base, metalness, roughness })
  const light = color => new THREE.MeshBasicMaterial({ ...base, toneMapped: false, color })
  return {
    paint: new THREE.MeshPhysicalMaterial({
      ...base, color: 0xffc300, roughness: 0.189, metalness: 0.32,
      clearcoat: 0.79, clearcoatRoughness: 0.095,
    }),
    glass: standard(0.63, 0.125),
    trim: standard(0.22, 0.58),
    metal: standard(0.8, 0.265),
    tail: light(0xff101e),
    stop: light(0x700209),
    drl: light(0xeaf9ff),
  }
}

const front = { z: -1.35, radius: 0.352, track: 0.829, arch: 0.398 }
const rear = { z: 1.35, radius: 0.37, track: 0.848, arch: 0.42 }
const nose = -2.02, tail = 2.01
const widths = [...range(17, 0, 0.85), 0.88, 0.91, 0.935, 0.955, 0.973, 0.987, 0.995, 0.99975, 1]
// z, half breadth, deck height, fender crown
const bodySections = [
  [nose, 0.906, 0.515, 0.619], [-1.8, 0.95, 0.56, 0.735],
  [-1.38, 0.98, 0.617, 0.86], [-1.04, 0.956, 0.662, 0.809],
  [-0.66, 0.924, 0.713, 0.765], [-0.24, 0.909, 0.743, 0.77],
  [0.17, 0.916, 0.763, 0.8], [0.56, 0.946, 0.795, 0.862],
  [0.91, 0.992, 0.82, 0.933], [1.35, 1.016, 0.863, 0.957],
  [1.68, 1.007, 0.898, 0.949], [tail, 0.961, 0.924, 0.932],
]

function deck(z, u) {
  const [w, h, crown] = section(bodySections, z)
  const outer = clamp((u - 0.85) / 0.15, 0, 1)
  const y = h - 0.034 * u * u + (crown - h + 0.025) * smoothstep(u, 0.5, 0.85)
  return [u * w, y - 0.062 * (1 - Math.sqrt(1 - outer * outer)), z]
}

function side(z, y, offset = 0) {
  const [w, edge] = deck(z, 1)
  const depth = edge - y
  const waist = 1 - smoothstep(Math.abs(z), 0.5, 1.15)
  const axle = z < 0 ? front : rear
  const flare = smoothstep(Math.abs(z - axle.z), axle.arch, axle.arch + 0.189)
  const inset = (0.037 + 0.071 * waist) * smoothstep(depth, 0.035, 0.455)
  return [w + offset - flare * (inset - 0.025 * smoothstep(depth, 0.418, 0.604)), y, z]
}

function bodywork(b, { paint, trim, glass, metal }) {
  const stations = new Set()
  const lower = (from, to, count, bottom) => {
    const zs = range(count, from, to)
    b.sheet(paint, zs, z => {
      stations.add(z)
      const [, edge] = deck(z, 1)
      return [edge, edge - 0.02, ...range(7, edge - 0.06, bottom(z))].map(y => side(z, y))
    })
    b.sheet(trim, zs, z => {
      const y = bottom(z)
      if (y === 0.15) return [side(z, y), [0, 0.15, z]]
      return [side(z, y), side(z, y - 0.019, -0.016), side(z, 0.183, -0.029),
        side(z, 0.142, 0.007), side(z, 0.113), [0, 0.113, z]]
    }, 0x1d2125)
  }
  lower(nose, front.z - front.arch, 6, z => lerp(0.335, 0.194, smoothstep(z, nose, -1.75)))
  lower(front.z + front.arch, rear.z - rear.arch, 26, () => 0.15)
  lower(rear.z + rear.arch, tail, 6, z => lerp(0.295, 0.421, smoothstep(z, 1.77, tail)))
  for (const { z: center, radius, arch } of [front, rear]) {
    const angles = range(26, -Math.PI / 2, Math.PI / 2)
    const arc = t => [center + arch * Math.sin(t), radius + arch * Math.cos(t)]
    b.sheet(paint, angles, t => {
      const [z, y] = arc(t)
      stations.add(z)
      const [x, top] = deck(z, 1)
      const lip = 0.011 * Math.cos(t)
      return [[x, top, z], [x, lerp(top, y, 0.23), z], [x + lip, y + 0.016, z],
        [x + lip, y + 0.005, z], [x + lip - 0.006, y, z]]
    })
    b.sheet(trim, angles, t => {
      const [z, y] = arc(t)
      const [x] = deck(z, 1)
      return [[x + 0.011 * Math.cos(t) - 0.006, y, z], [0.689, y - 0.015, z], [0.689, 0.15, z]]
    }, 0x0a0b0d)
    for (const sign of [-1, 1]) {
      const z = center + sign * arch
      b.sheet(trim, [0.124, radius], y => [side(z, y), [0.689, y, z]], 0x13171a)
    }
  }

  b.sheet(paint, [...stations].sort((a, b) => a - b), z => widths.map(u => deck(z, u)))

  // Carbon rocker, door shut line, and rising air channel ahead of the rear wheel.
  b.sheet(trim, range(22, -0.954, 0.938), z => {
    const x = 0.938 + 0.043 * smoothstep(z, 0.1, 0.9)
    const fin = 0.107 * smoothstep(z, 0.63, 0.938)
    return [[0.72, 0.161, z], [x - 0.018, 0.169 + fin, z], [x, 0.156 + fin, z],
      [x, 0.127, z], [x - 0.038, 0.109, z], [0.73, 0.109, z]]
  }, 0x22262b)
  const gap = [[-0.71, 0.721], [-0.806, 0.65], [-0.832, 0.55], [-0.808, 0.442], [-0.765, 0.316],
    [-0.676, 0.217], [-0.502, 0.202], [-0.248, 0.222]]
  b.line(trim, gap.map(([z, y]) => side(z, y, 0.004)), 0.0039, 0x231a0f, 23)
  const trailing = [[0.283, 0.448], [0.359, 0.569], [0.426, 0.694], [0.453, 0.778]]
  b.line(trim, trailing.map(([z, y]) => side(z, y, 0.004)), 0.0039, 0x231a0f, 12)
  b.sheet(metal, range(5, 0.169, 0.336), z => [side(z, 0.682, 0.008), side(z, 0.697, 0.012)], 0x36393f)
  const scoop = [
    [-0.42, 0.212, 0.215], [-0.1, 0.208, 0.288], [0.25, 0.225, 0.424],
    [0.57, 0.261, 0.633], [0.701, 0.342, 0.697], [0.806, 0.61, 0.716], [0.815, 0.709, 0.709],
  ]
  b.sheet(trim, range(22, -0.42, 0.815), z => {
    const [low, high] = section(scoop, z)
    return range(6, low, high).map(y => side(z, y, 0.009))
  }, 0x090b0e)
  b.sheet(glass, range(22, -0.42, 0.815), z => {
    const [low, high] = section(scoop, z)
    return [side(z, low, 0.015), side(z, lerp(low, high, 0.24), 0.025), side(z, lerp(low, high, 0.31), 0.01)]
  }, 0x272a2e)
  b.sheet(paint, range(22, -0.42, 0.815), z => {
    const [y, top] = section(scoop, z)
    const k = (top - y) * 0.144
    return [side(z, y, 0.013), side(z, y - k * 0.32, 0.014 + k),
      side(z, y - k * 0.53, 0.008 + k), side(z, 0.157, 0.002)]
  })
}

function cabin(b, { paint, glass, trim, metal, drl }) {
  // z, roof height, roof half width, belt half width
  const canopy = [
    [-1.12, 0.634, 0.642, 0.735], [-0.91, 0.778, 0.661, 0.772],
    [-0.52, 1.015, 0.618, 0.773], [-0.197, 1.156, 0.588, 0.777],
    [0.079, 1.205, 0.569, 0.79], [0.405, 1.201, 0.56, 0.799],
    [0.664, 1.159, 0.543, 0.814], [1.075, 1.038, 0.533, 0.827],
    [1.45, 0.926, 0.535, 0.869], [1.72, 0.881, 0.538, 0.858],
  ]
  const roof = (z, u) => {
    const [h, r] = section(canopy, z)
    return [r * u, h - 0.034 * u * u - 0.019 * u ** 8, z]
  }
  const flank = (z, t, dx = 0) => {
    const [, , x] = section(canopy, z)
    const [width] = section(bodySections, z)
    const base = deck(z, x / width)
    return shift(mix(roof(z, 1), base, t), dx + 0.023 * Math.sin(Math.PI * t), 0, 0)
  }
  const tint = 0x14202b
  const roofStart = u => -0.207 + u * u * 0.115
  b.sheet(glass, 16, u => range(18, -1.112, roofStart(u)).map(z => roof(z, u)), tint)
  b.sheet(paint, 16, u => range(14, roofStart(u), 0.54).map(z => roof(z, u)))
  b.sheet(glass, range(10, 0, 0.89), u => range(20, 0.54, 1.7).map(z => roof(z, u)), 0x101921)
  b.sheet(paint, range(4, 0.89, 1), u => range(20, 0.54, 1.7).map(z => roof(z, u)))
  b.sheet(paint, range(48, -1.084, 1.7), z => range(8).map(v => flank(z, v)))
  const opening = [
    [-0.805, 0.7, 0.703], [-0.685, 0.247, 0.921], [-0.176, 0.063, 0.94],
    [0.207, 0.062, 0.939], [0.523, 0.095, 0.926], [0.8, 0.324, 0.886], [1.003, 0.711, 0.712],
  ]
  b.sheet(glass, range(33, -0.805, 1.003), z => {
    const [top, bottom] = section(opening, z)
    return range(7, top, bottom).map(v => flank(z, v, 0.006))
  }, tint)
  b.sheet(trim, 10, v => {
    const z = 0.351 + 0.257 * v
    return [flank(z, 0.078 + 0.846 * v, 0.012), flank(z + 0.043, 0.078 + 0.846 * v, 0.012)]
  }, 0x16191e)
  for (let i = 0; i < 6; i++) {
    const z = 0.87 + i * 0.115
    b.sheet(metal, range(9, 0, 0.886), u => [roof(z, u),
      shift(roof(z + 0.069, u), 0, 0.029, 0), shift(roof(z + 0.075, u), 0, 0.019, 0)], 0x252b30)
  }

  b.line(trim, [[0.768, 0.801, -0.653], [0.866, 0.828, -0.667], [0.965, 0.886, -0.617]], 0.018, 0x202327, 7)
  const pod = (u, v) => {
    const x = Math.cos(u)
    return [1.004 + 0.129 * x, 0.907 + 0.046 * Math.sin(u) * Math.sin(v) + 0.009 * x,
      -0.605 + 0.102 * Math.sin(u) * Math.cos(v) + 0.034 * x]
  }
  b.sheet(paint, range(12, 0, Math.PI), u => range(9, 0.813, Math.PI).map(v => pod(u, v)))
  b.sheet(glass, range(12, 0, Math.PI), u => range(10, Math.PI, tau + 0.813).map(v => pod(u, v)), 0x1a2025)
  b.line(drl, range(7, 0.31, 1.55).map(t => pod(t, Math.PI)), 0.004, 0xf6eddb)
}

function face(z, u, y, depth = 0) {
  const wrap = 1 - 0.34 * u * u - 0.66 * u ** 11
  const [w] = side(z, y)
  return [w * u, y, z + Math.sign(z) * wrap * (0.286 + depth)]
}

function endCaps(b, { paint, trim }) {
  for (const z of [nose, tail]) {
    b.sheet(paint, widths, u => {
      const start = deck(z, u)
      const wrap = 1 - u ** 5
      const y = start[1] - (z === nose ? 0.082 : 0.013) * wrap
      const end = face(z, u, y)
      return range(6).map(t => shift(mix(start, end, t), 0, 0.014 * wrap * Math.sin(Math.PI * t), 0))
    })
    b.sheet(trim, 24, u => [[side(z, 0.15)[0] * u, 0.15, z], face(z, u, 0.15)], 0x14171a)
  }
}

const back = (u, y, d) => face(tail, u, y, d)

function rearFascia(b, { paint, glass, trim, metal, tail: lamp, stop, drl }) {
  const lip = u => 0.821 - 0.032 * u ** 10
  const belt = u => 0.621 + 0.059 * u * u - 0.024 * u ** 10
  const valance = u => 0.419 - 0.086 * smoothstep(u, 0.284, 0.516) + 0.088 * smoothstep(u, 0.676, 0.936)
  b.sheet(paint, widths, u => {
    const h = deck(tail, u)[1] - 0.013 * (1 - u ** 5)
    return [back(u, h), back(u, h - 0.009, 0.009), back(u, lip(u) + 0.019, 0.013),
      back(u, lip(u), 0.006), back(u, lip(u), -0.044)]
  })
  b.sheet(trim, widths, u => [back(u, lip(u), -0.043), back(u, belt(u), -0.043)], 0x0c0e11)
  b.sheet(paint, widths, u => {
    const y = belt(u), l = valance(u)
    const reveal = 0.056 * (1 - smoothstep(u, 0.252, 0.433))
    return [back(u, y, -0.047), back(u, y, 0), back(u, y - 0.015, 0.018),
      back(u, y - 0.031, 0.018 - reveal), back(u, lerp(y, l, 0.486), 0.026 - reveal),
      back(u, l + 0.027, 0.009 - reveal), back(u, l, -0.016), back(u, l, -0.069)]
  })
  for (let i = 0; i < 7; i++) {
    const y = 0.643 + 0.026 * i
    b.sheet(trim, range(14, 0, 0.586), u => [back(u, y, -0.041), back(u, y, -0.026),
      back(u, y - 0.009, -0.025)], 0x303238)
  }
  // Swept light blades wrap around the haunches.
  const led = (u, h, depth) => back(u, h + 0.022 * u * u - 0.024 * u ** 12, depth)
  b.sheet(glass, range(32, 0.16, 0.985), u => {
    const y = 0.781 - 0.117 * smoothstep(u, 0.203, 0.477)
    return [led(u, 0.795, -0.022), led(u, 0.787, -0.013), led(u, y, -0.013), led(u, y - 0.006, -0.022)]
  }, 0x380611)
  b.sheet(lamp, range(35, 0.18, 1), u => {
    const w = 0.031 * smoothstep(u, 0.18, 0.3)
    return [led(u, 0.784, -0.009), led(u, 0.784 - w, -0.006)]
  })
  b.sheet(drl, range(33, 0.246, 0.994), u => [
    led(u, 0.778, -0.003), led(u, 0.772, -0.003),
  ], 0xff8170)
  b.sheet(glass, 9, t => {
    const z = tail - 0.193 * (1 - t)
    const offset = 0.004 * (1 - t ** 12)
    return [side(z, 0.801 - t * 0.012, offset), side(z, 0.801 - t * 0.145, offset)]
  }, 0x281219)
  b.sheet(lamp, 9, t => {
    const z = tail - 0.154 * (1 - t)
    const offset = 0.007 * (1 - t ** 12)
    return [side(z, 0.782, offset), side(z, 0.782 - 0.031 * t, offset)]
  })
  b.sheet(lamp, range(31, 0.31, 0.973), u => {
    const y = 0.76 - 0.077 * smoothstep(u, 0.31, 0.49) + 0.076 * smoothstep(u, 0.856, 0.973)
    return [led(u, y + 0.015, -0.005), led(u, y - 0.009, -0.005)]
  })
  for (let i = 0; i < 4; i++) {
    const u = 0.491 + i * 0.087
    b.sheet(stop, 3, v => [led(u + 0.047 * v, 0.692 + 0.065 * v, -0.009),
      led(u + 0.041 + 0.047 * v, 0.692 + 0.065 * v, -0.009)])
  }

  b.sheet(trim, widths, u => [back(u, valance(u), -0.066), back(u, 0.181, -0.067),
    back(u, 0.157, -0.009), back(u, 0.14, 0.004), back(u, 0.122, 0.002),
    back(u, 0.104, -0.071)], 0x15171b)
  for (const x of [0.126, 0.299, 0.402, 0.763]) {
    const fin = [[x, 0.267, 2.167], [x, 0.214, 2.317], [x, 0.093, 2.325],
      [x, 0.09, 1.912], [x, 0.136, 1.833]]
    b.solid(trim, fin, fin.map(p => shift(p, 0.018, 0, 0)), 0x222529)
  }
  const port = (t, r, dz) => {
    const x = Math.cos(t)
    return [0.588 + x * 0.132 * r, 0.24 + Math.sin(t) * 0.082 * r, 2.265 + dz - x * 0.028]
  }
  b.sheet(metal, range(36, 0, tau), t => [port(t, 1.038, -0.121), port(t, 1.038, -0.004),
    port(t, 1, 0.004), port(t, 0.883, 0), port(t, 0.84, -0.024)], 0xd0ccd0)
  b.sheet(trim, range(36, 0, tau), t => [port(t, 0.846, -0.023), port(t, 0.812, -0.05),
    port(t, 0, -0.053)], 0x08090b)
  b.sheet(stop, 4, u => [[u * 0.1, 0.355, 2.255], [u * 0.1, 0.333, 2.255]])

  const vent = (v, w, d = 0) => {
    const u = lerp(0.736 + 0.07 * v, 0.971 - 0.015 * v, w)
    const base = valance(u) + 0.053 - 0.028 * w
    return back(u, lerp(base, 0.606 - 0.025 * w, v), 0.034 + d)
  }
  b.sheet(trim, 6, v => range(9).map(w => vent(v, w)), 0x07090d)
  b.sheet(glass, 9, w => [vent(1, w, 0.008), vent(0.891, w, 0.005)], 0x222328)
  for (let i = 0; i < 3; i++) {
    b.sheet(metal, range(7, 0.038, 0.973), w => [
      vent(0.204 + i * 0.262, w, 0.017), vent(0.129 + i * 0.262, w, 0.001),
    ], 0x70767d)
  }
}

function spoiler(b, { glass, metal, trim }) {
  const strut = [[0.463, 0.874, 1.772], [0.466, 0.874, 1.966],
    [0.527, 1.094, 2.048], [0.527, 1.094, 1.941]]
  b.solid(metal, strut, strut.map(p => shift(p, 0.029, 0, 0)), 0x272b2f)
  const blade = (u, y, z) => [u * 0.943, 1.114 + y + 0.043 * u ** 4, z - 0.136 * u * u]
  b.sheet(glass, 20, u => [[0.011, 1.854], [0.019, 1.872], [-0.005, 2.016],
    [0.011, 2.117], [0.041, 2.173], [0.012, 2.172], [-0.024, 2.103],
    [-0.046, 1.984], [-0.028, 1.904], [0.011, 1.854]].map(([y, z]) => blade(u, y, z)), 0x252931)
  const end = [[0.932, 1.167, 1.683], [0.937, 1.193, 1.721], [0.955, 1.234, 2.035],
    [0.949, 1.119, 2.069], [0.944, 1.098, 2.025], [0.933, 1.071, 1.872]]
  b.solid(trim, end, end.map(p => shift(p, 0.015, 0, 0)), 0x202327)
  b.sheet(metal, 3, t => [
    shift(mix(end[0], end[2], t), 0.02, -0.018, 0.017),
    shift(mix(end[0], end[2], t), 0.02, -0.018 - t * 0.015, 0.017),
  ], 0xc3c5bf)
}

function headlights(b, { paint, trim, glass, drl }) {
  const p = (u, h, d) => face(nose, u, h, d)
  const chin = u => 0.292 + smoothstep(u, 0.37, 0.586) * 0.057 - 0.014 * u ** 3
  b.sheet(paint, widths, u => {
    const h = deck(nose, u)[1] - 0.082 * (1 - u ** 5)
    return [p(u, h), p(u, h - 0.012, 0.007), p(u, chin(u) + 0.04, -0.004),
      p(u, chin(u) + 0.019, -0.013), p(u, chin(u), -0.049)]
  })
  b.sheet(trim, widths, u => [p(u, chin(u) + 0.004, -0.047), p(u, 0.146, -0.047),
    p(u, 0.151, 0.022), p(u, 0.111, 0.024), p(u, 0.106, -0.046)], 0x16191d)
  b.sheet(paint, range(6, 0.413, 0.55), u => [p(u, chin(u) + 0.016, -0.008),
    p(u + 0.07, 0.269, 0.008), p(u + 0.18, 0.147, 0.003)])
  b.sheet(paint, range(6, 0.906, 1), u => [p(u, 0.361, -0.006), p(u, 0.147, -0.008)])
  for (const y of [0.187, 0.227, 0.267]) {
    b.sheet(trim, range(13, 0, 0.93), u => [p(u, y, -0.041), p(u, y - 0.012, -0.024)], 0x414144)
  }
  b.sheet(glass, range(18, 0.507, 0.992), u => [p(u, 0.371 - 0.028 * Math.sin(6 * u - 3), 0.013),
    p(u, 0.249 + 0.285 * u, 0.013)], 0x101620)
  b.sheet(drl, range(15, 0.558, 0.98), u => [p(u, 0.237 + 0.285 * u, 0.021),
    p(u, 0.218 + 0.285 * u, 0.021)])
  b.sheet(drl, range(15, 0.535, 0.94), u => [p(u, 0.389 - 0.024 * Math.sin(6 * u - 3), 0.021),
    p(u, 0.379 - 0.024 * Math.sin(6 * u - 3), 0.021)])
  b.line(trim, range(18, -2.014, -0.92).map(z => deck(z, 0.551 - 0.054 * (z + 2))), 0.003, 0x322313)
  const duct = (z, inset, lift = 0.005) => {
    const span = 0.148 * Math.sin((z + 1.752) * Math.PI / 0.622)
    return shift(deck(z, 0.378 + 0.137 * (z + 1.752) - span * inset), 0, lift, 0)
  }
  b.sheet(trim, range(13, -1.752, -1.13), z => [duct(z, 0), duct(z, 1)], 0x11151c)
  for (const z of [-1.493, -1.418, -1.343]) {
    b.sheet(glass, [0.04, 0.96], u => [duct(z, u), duct(z + 0.035, u, 0.015)], 0x262930)
  }
}

function plate(b, { trim, metal, drl }) {
  const corner = [[-0.212, 0.583, 2.282], [0.212, 0.583, 2.282], [0.212, 0.448, 2.282], [-0.212, 0.448, 2.282]]
  b.solid(trim, corner, corner.map(p => shift(p, 0, 0, -0.044)), 0x14171e)
  const letters = [
    [[0, 0], [0, 1], [0.85, 1], [1, 0.87], [1, 0.62], [0.84, 0.51], [0, 0.51], [0.4, 0.51], [1, 0]],
    [[0, 1], [0, 0.13], [0.14, 0], [0.86, 0], [1, 0.15], [1, 1]],
    [[1, 1], [0.1, 1], [0, 0.87], [0, 0.62], [0.1, 0.53], [0.9, 0.47], [1, 0.38], [1, 0.12], [0.9, 0], [0, 0]],
    [[0, 0], [0, 1], [0, 0.5], [1, 0.5], [1, 1], [1, 0]],
  ]
  letters.forEach((letter, i) => {
    const pts = letter.map(([x, y]) => [-0.145 + i * 0.076 + x * 0.05 + y * 0.011, 0.478 + y * 0.074, 2.285])
    for (let j = 1; j < pts.length; j++) b.line(drl, [pts[j - 1], pts[j]], 0.0064, 0xffe9bc)
  })
  for (const dir of [-1, 1]) {
    b.sheet(metal, range(7, 0, tau), t => [[dir * 0.185, 0.515, 2.289],
      [dir * 0.185 + 0.009 * Math.cos(t), 0.515 + 0.009 * Math.sin(t), 2.284]], 0xb6b7bc)
    b.sheet(metal, 1, t => [[dir * 0.094 * t, 0.689 + 0.067 * t, 2.299],
      [dir * 0.062 * t, 0.719 + 0.037 * t, 2.3]], 0xdadce0)
  }
}

function wheel({ trim, metal }) {
  const w = new Panels()
  const radial = (angle, x, r) => [x, r * Math.cos(angle), r * Math.sin(angle)]
  const lathe = (material, tint, profile, sides = 48) => w.sheet(material, range(sides, 0, tau),
    t => profile.map(([x, r]) => radial(t, x, r)), tint)
  lathe(trim, 0x191b1e, [[-0.135, 0.26], [-0.142, 0.323], [-0.117, 0.348], [-0.092, 0.352],
    [0.098, 0.352], [0.126, 0.345], [0.142, 0.326], [0.147, 0.303], [0.14, 0.273]])
  lathe(trim, 0x0e1013, [[-0.116, 0.278], [0.142, 0.278], [0.14, 0.261], [-0.116, 0.261]])
  lathe(metal, 0xc5c9cc, [[0.139, 0.284], [0.148, 0.281], [0.148, 0.274], [0.137, 0.269]])
  lathe(trim, 0x27292a, [[0.146, 0.293], [0.148, 0.297], [0.147, 0.302]])
  lathe(metal, 0x76797f, [[0.067, 0.203], [0.082, 0.208], [0.082, 0.102], [0.086, 0.098]])
  for (let i = 0; i < 20; i++) {
    const t = tau * i / 20
    w.sheet(trim, 1, k => [radial(t + k * 0.084, 0.083, 0.161 + k * 0.034),
      radial(t + k * 0.084 + 0.023, 0.083, 0.161 + k * 0.034)], 0x1e2023)
  }
  lathe(metal, 0x25272b, [[0.076, 0.104], [0.11, 0.095], [0.113, 0.05], [0.133, 0.04], [0.135, 0]], 24)
  lathe(metal, 0x94979a, [[0.131, 0.044], [0.135, 0.04], [0.135, 0.035]], 24)
  for (let i = 0; i < 5; i++) {
    const a = tau * i / 5
    for (const sign of [-1, 1]) {
      const spoke = (t, d = 0) => radial(a + sign * (0.071 + 0.199 * t) + d, 0.117 + 0.029 * t, 0.049 + 0.224 * t)
      const face = [spoke(0, -0.199), spoke(0.46, -0.084), spoke(1, -0.043),
        spoke(1, 0.048), spoke(0.46, 0.091), spoke(0, 0.204)]
      w.solid(metal, face, face.map(p => shift(p, -0.032, 0, 0)), 0x353940)
      w.sheet(metal, 4, t => [shift(spoke(t, -0.028), 0.003, 0, 0), shift(spoke(t, 0.019), 0.003, 0, 0)], 0xadb1b6)
    }
    const bolt = radial(a, 0.122, 0.061)
    w.sheet(metal, range(6, 0, tau), t => [bolt, shift(bolt, 0, 0.009 * Math.cos(t), 0.009 * Math.sin(t))], 0xb1b3b2)
  }
  return w.build()
}

export function createCar() {
  const group = new THREE.Group()
  const materials = finishes()
  const shell = new Panels()
  bodywork(shell, materials)
  cabin(shell, materials)
  endCaps(shell, materials)
  rearFascia(shell, materials)
  spoiler(shell, materials)
  headlights(shell, materials)
  shell.mirror()
  plate(shell, materials)
  const body = shell.build()
  group.add(body)

  const rim = wheel(materials)
  const caliper = new Panels()
  caliper.sheet(materials.trim, range(10, -0.407, 0.407), t =>
    [[0.069, 0.223], [0.105, 0.223], [0.109, 0.155], [0.072, 0.155]]
      .map(([x, r]) => [x, r * Math.sin(t), r * Math.cos(t)]), 0xe62b12)
  const brakeBlock = caliper.build()
  const wheels = []
  for (const axle of [front, rear]) {
    for (const sign of [-1, 1]) {
      const pivot = new THREE.Group()
      pivot.position.set(sign * axle.track, axle.radius, axle.z)
      pivot.scale.set(sign * (axle === rear ? 1.09 : 1), axle.radius / front.radius, axle.radius / front.radius)
      const spin = rim.clone()
      pivot.add(spin, brakeBlock.clone())
      group.add(pivot)
      wheels.push({ pivot, spin, front: axle === front })
    }
  }

  function update({ steer = 0, wheelAngle = 0, brake = false, roll = 0, pitch = 0, bounce = 0 } = {}) {
    body.rotation.set(pitch, 0, roll)
    body.position.y = bounce
    for (const w of wheels) {
      if (w.front) w.pivot.rotation.y = -steer
      w.spin.rotation.x = -wheelAngle
    }
    materials.stop.color.setHex(brake ? 0xff1423 : 0x700209)
    materials.tail.color.setHex(brake ? 0xff4934 : 0xff101e)
  }
  return { group, update }
}
