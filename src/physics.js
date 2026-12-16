const axle = 1.35 // distance from the centre of mass to either axle, m
const halfWidth = 1.02
const halfLength = 2.3
const tireRadius = 0.35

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
  }

  step(dt, { steer = 0, gas, brake, handbrake, sensitivity = 1 }) {
    const u = this.speed, v = this.lateral
    const pace = Math.abs(u)
    const { heading, curvature, grade } = this.road
    const error = this.yaw - heading

    // Let go to settle parallel to the road, without seeking its centre.
    const lock = 0.46 / (1 + (pace / 14) ** 2)
    const assist = -error * u * 4.8 / (36 + u * u) * (1 - 0.88 * Math.abs(steer))
    const demand = steer * lock * (0.6 + 0.4 * sensitivity) + clamp(assist, -0.12, 0.12)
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
    const drive = stopping ? 0 : gas ? 9.8 - 0.043 * u : brake ? -5 - 0.38 * u : 0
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
    const ds = dt * along / (1 - curvature * this.offset)
    this.s = clamp(this.s + ds, -6, this.route.length + 12)
    this.offset += dt * across
    this.road = this.route.sample(this.s)
    if (this.s === -6 || this.s === this.route.length + 12) {
      this.speed = this.lateral = this.yawRate = 0
    } else {
      this.resolveRail(dt, ds / dt)
    }

    this.wheelAngle += this.speed * dt / tireRadius
    const scrub = Math.max(Math.abs(frontSlip), Math.abs(rearSlip))
    this.slip = damp(this.slip, clamp((scrub - 0.065) * 5, 0, 1), 12, dt)
    this.roll = damp(this.roll, 0.004 * lateralForce, 9, dt)
    this.pitch = damp(this.pitch, clamp((this.speed - u) / dt, -20, 12) * 0.003, 10, dt)
    this.heaveRate -= (this.road.grade - grade) * ds / dt
    this.heaveRate -= dt * (225 * this.bounce + 18 * this.heaveRate)
    this.bounce = clamp(this.bounce + dt * this.heaveRate, -0.09, 0.09)
  }

  resolveRail(dt, progressRate) {
    const angle = this.yaw - this.road.heading
    const sin = Math.sin(angle), cos = Math.cos(angle)
    const extent = halfWidth * Math.abs(cos) + halfLength * Math.abs(sin)
    const limit = this.route.halfWidth - extent - 0.08
    if (Math.abs(this.offset) <= limit) return

    const side = Math.sign(this.offset)
    this.offset = side * limit
    const normal = side * (this.speed * sin + this.lateral * cos)
    if (normal <= 0) return

    // Shed normal velocity once, then let the body slide along the rail.
    const tangent = this.speed * cos - this.lateral * sin
    const slide = resist(tangent, 0.48 * normal + dt * (2 + 0.2 * Math.abs(tangent)))
    const rebound = -side * Math.min(1.8, 0.12 * normal)
    this.speed = slide * cos + rebound * sin
    this.lateral = rebound * cos - slide * sin
    this.impact = Math.max(this.impact, clamp((normal - 1) / 10, 0, 1))
    const parallelRate = this.road.curvature * progressRate - clamp(8 * angle, -3, 3)
    if (side * tangent * (this.yawRate - parallelRate) > 0) this.yawRate = parallelRate
  }
}
