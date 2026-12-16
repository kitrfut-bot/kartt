const axle = 1.35 // distance from the centre of mass to either axle, m
const halfWidth = 1.02
const halfLength = 2.3
const tireRadius = 0.36

const clamp = (x, min, max) => Math.min(max, Math.max(min, x))
const damp = (x, target, rate, dt) => target + (x - target) * Math.exp(-rate * dt)
const resist = (x, amount) => Math.sign(x) * Math.max(0, Math.abs(x) - amount)

export class Vehicle {
  constructor(route) {
    this.route = route
    this.reset()
  }

  reset(s = 0) {
    this.s = clamp(s, -6, this.route.length + 12)
    this.road = this.route.sample(this.s)
    this.yaw = this.road.heading
    this.offset = this.speed = this.lateral = this.yawRate = 0
    this.steer = this.wheelAngle = this.reverseDelay = this.rearLock = 0
    this.roll = this.pitch = this.bounce = this.heaveRate = 0
    this.slip = this.impact = 0
    this.onRail = false
  }

  step(dt, { steer = 0, gas, brake, handbrake, sensitivity = 1 }) {
    const u = this.speed, v = this.lateral
    const pace = Math.abs(u)
    const { heading, curvature, grade } = this.road
    const error = this.yaw - heading

    // Ease steering into a nearby rail, but never inhibit steering away.
    const clearance = this.route.halfWidth - halfWidth - Math.sign(steer) * this.offset
    const aim = steer * clamp(clearance / 1.25, 0.06, 1)
    const lock = 0.46 / (1 + (pace / 14) ** 2)
    // Let go to settle parallel to the road, without seeking its centre.
    const assist = -error * u * 4.8 / (36 + u * u) * (1 - 0.88 * Math.abs(aim))
    const demand = aim * lock * (0.6 + 0.4 * sensitivity) + clamp(assist, -0.12, 0.12)
    this.steer = damp(this.steer, demand, steer ? 12 * sensitivity : 16, dt)
    this.rearLock = damp(this.rearLock, handbrake ? 1 : 0, 10, dt)

    // Single-track dynamics. Forces are per unit mass; cap tire slip at low speed.
    const sin = Math.sin(this.steer), cos = Math.cos(this.steer)
    const divisor = Math.max(pace, 3)
    const frontSlip = (u * sin - (v + axle * this.yawRate) * cos) / divisor
    const rearSlip = (axle * this.yawRate - v) / divisor
    const front = 11 * Math.tanh(10.8 * frontSlip)
    const rear = 11.5 * Math.tanh(10.6 * rearSlip) * (1 - 0.68 * this.rearLock)
    const lateralForce = front * cos + rear
    const torque = axle * (front * cos - rear)
    const stability = 21 * resist(v / divisor, 0.15) * Math.sign(u)
    this.yawRate += dt * (torque / 1.65 + stability - (0.8 + 1.3 * this.rearLock) * this.yawRate)
    this.lateral += dt * (lateralForce - u * this.yawRate)

    if (brake && u > 0.1) this.reverseDelay = 0.22
    else this.reverseDelay = Math.max(0, this.reverseDelay - dt)
    const stopping = (brake && (u > 0 || gas || this.reverseDelay > 0)) || (gas && u < 0)
    let drive = 0
    if (!stopping && gas) drive = 9.8 - 0.043 * u
    if (!stopping && brake) drive = -5 - 0.38 * u
    const drag = (stopping ? 15 : drive ? 0.7 : 1.9) + 0.003 * u * u + 8 * this.rearLock
    const thrust = drive * (1 - 0.6 * this.rearLock) - 9.81 * grade * Math.cos(error)
    const accel = thrust - front * sin + v * this.yawRate
    this.speed = clamp(resist(u + dt * accel, dt * drag), -11, 50)
    this.impact *= Math.exp(-8 * dt)

    // Project the body's velocity into the moving road frame. The inside
    // of a bend covers the same centreline distance in a shorter arc.
    this.yaw += this.yawRate * dt
    const angle = error + 0.5 * dt * (this.yawRate - curvature * u)
    const along = this.speed * Math.cos(angle) - this.lateral * Math.sin(angle)
    const across = this.speed * Math.sin(angle) + this.lateral * Math.cos(angle)
    const progressRate = along / (1 - curvature * this.offset)
    this.s = clamp(this.s + dt * progressRate, -6, this.route.length + 12)
    this.offset += dt * across
    this.road = this.route.sample(this.s)
    if (this.s === -6 || this.s === this.route.length + 12) {
      this.speed = this.lateral = this.yawRate = 0
    }
    this.resolveRail(progressRate)

    this.wheelAngle += this.speed * dt / tireRadius
    const scrub = Math.max(Math.abs(frontSlip), Math.abs(rearSlip))
    const skid = Math.max((scrub - 0.065) * 5, this.rearLock)
    this.slip = damp(this.slip, Math.min(1, skid, pace / 6), 12, dt)
    this.roll = damp(this.roll, 0.004 * lateralForce, 9, dt)
    this.pitch = damp(this.pitch, clamp((this.speed - u) / dt, -20, 12) * 0.003, 10, dt)
    // A change in grade moves the axles first; the sprung body follows.
    this.heaveRate -= (this.road.grade - grade) * progressRate
    this.heaveRate -= dt * (225 * this.bounce + 18 * this.heaveRate)
    this.bounce = clamp(this.bounce + dt * this.heaveRate, -0.09, 0.09)
  }

  resolveRail(progressRate) {
    const angle = this.yaw - this.road.heading
    const sin = Math.sin(angle), cos = Math.cos(angle)
    const extent = halfWidth * Math.abs(cos) + halfLength * Math.abs(sin)
    const limit = this.route.halfWidth - extent - 0.08
    const gap = limit - Math.abs(this.offset)
    this.onRail = gap <= 0 || (this.onRail && gap < 0.6)
    if (!this.onRail) return

    // Keep unwinding after the first contact so the nose doesn't snag again.
    const side = Math.sign(this.offset)
    const tangent = this.speed * cos - this.lateral * sin
    const parallelRate = this.road.curvature * progressRate - clamp(4.8 * angle, -1.65, 1.65)
    if (side * tangent * (this.yawRate - parallelRate) > 0) this.yawRate = parallelRate
    if (gap >= 0) return

    this.offset = side * limit
    const normal = side * (this.speed * sin + this.lateral * cos)
    if (normal <= 0) return

    // Shed normal velocity once, then let the body slide along the rail.
    const slide = resist(tangent, Math.min(0.55 * Math.abs(tangent), 1.2 * normal))
    const rebound = -side * Math.min(0.75, 0.055 * normal)
    this.speed = slide * cos + rebound * sin
    this.lateral = rebound * cos - slide * sin
    this.impact = Math.max(this.impact, clamp((normal - 1) / 10, 0, 1))
  }
}
