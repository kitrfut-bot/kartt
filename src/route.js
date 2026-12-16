// Each pair is a horizontal distance and the change in bearing over that section.
const bends = [
  [15, 0], [53, 64], [36, 0], [66, -96], [41, 0], [58, 46], [30, 0],
  [54, -84], [42, 0], [77, 154], [52, 0], [84, -131], [53, 0], [73, 88],
  [44, 0], [67, -62], [64, 0], [46, 43], [52, 0], [60, 48], [44, 0],
  [76, -152], [70, 0], [85, 129], [30, 0], [63, -84], [54, 0], [56, 46],
  [36, 0], [46, 32], [80, 0],
]

const lead = 44
const step = 0.5
const points = []
let x = 0, z = lead, heading = 0

function altitude(s) {
  return s * 0.037 + 4 * Math.sin(s / 82) - 1.8 * Math.sin(s / 37)
}

function append(curvature) {
  const s = points.length * step - lead
  points.push({ x, y: altitude(s), z, heading, curvature })
  x += step * Math.sin(heading + curvature * step / 2)
  z -= step * Math.cos(heading + curvature * step / 2)
  heading += curvature * step
}

const length = bends.reduce((sum, [distance]) => sum + distance, 0)
for (const [distance, degrees] of [[lead, 0], ...bends, [65, 0]]) {
  // Ease into and out of each arc over 8 m rather than snapping to full lock.
  const ramp = 8
  for (let d = step / 2; d < distance; d += step) {
    const ease = Math.min(1, d / ramp, (distance - d) / ramp)
    append(degrees * Math.PI / 180 / (distance - ramp) * ease)
  }
}

function sample(s, offset = 0) {
  const u = Math.max(0, Math.min(points.length - 1.01, (s + lead) / step))
  const i = Math.floor(u), a = points[i], b = points[i + 1], t = u - i
  const heading = a.heading + t * (b.heading - a.heading)
  return {
    x: a.x + t * (b.x - a.x) + offset * Math.cos(heading),
    y: a.y + t * (b.y - a.y),
    z: a.z + t * (b.z - a.z) + offset * Math.sin(heading),
    heading, grade: (b.y - a.y) / step, curvature: a.curvature,
  }
}

export const route = {
  sample, length, halfWidth: 5.3,
  gates: [245, 526, 803, 1087, 1385, length],
}
