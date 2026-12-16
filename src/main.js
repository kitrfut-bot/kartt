import '@fontsource/barlow/latin-900-italic.css'
import { createScene } from './scene.js'
import { Vehicle } from './physics.js'
import { route } from './route.js'

async function start() {
  await document.fonts.load('italic 900 40px "Barlow"')
  const scene = await createScene(document.querySelector('#world'))
  const vehicle = new Vehicle(route)
  scene.graphics('high')
  function draw() {
    scene.resize()
    scene.draw(vehicle,{menu:true,dt:0,brake:false})
  }
  draw()
  document.querySelector('#loading').hidden=true
  window.addEventListener('resize',draw)
}
await start()
