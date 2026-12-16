import * as THREE from 'three'

export function randomSource(seed) {
  return () => {
    seed = (Math.imul(seed, 1664525) + 1013904223) | 0
    return (seed >>> 0) / 4294967296
  }
}

// Batch repeating props in spatial cells, so culling still works around bends.
export function instances(scene, geometry, material, { shadows = true, range = 320, cell = 100 } = {}) {
  const cells = new Map()
  const item = new THREE.Object3D()
  return {
    add(x, y, z, sx, sy, sz, heading, color = 0xffffff, tilt = 0) {
      const key = Math.floor(x / cell) + ':' + Math.floor(z / cell)
      if (!cells.has(key)) cells.set(key, [])
      item.position.set(x, y, z)
      item.scale.set(sx, sy, sz)
      item.rotation.set(tilt, -heading, 0, 'YXZ')
      item.updateMatrix()
      cells.get(key).push([item.matrix.clone(), new THREE.Color(color)])
    },
    finish() {
      for (const items of cells.values()) {
        const mesh = new THREE.InstancedMesh(geometry, material, items.length)
        items.forEach(([matrix, color], i) => {
          mesh.setMatrixAt(i, matrix)
          mesh.setColorAt(i, color)
        })
        mesh.receiveShadow = true
        mesh.castShadow = shadows
        mesh.computeBoundingSphere()
        mesh.userData.range = range + mesh.boundingSphere.radius
        scene.add(mesh)
      }
      cells.clear()
    },
  }
}

export function canvasMap(width, height, draw) {
  const canvas = document.createElement('canvas')
  canvas.width = width
  canvas.height = height
  draw(canvas.getContext('2d'), width, height)
  const map = new THREE.CanvasTexture(canvas)
  map.colorSpace = THREE.SRGBColorSpace
  map.anisotropy = 4
  return map
}
