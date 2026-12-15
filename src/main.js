import '@fontsource/lilita-one/latin-400.css'
import '@fontsource-variable/fredoka/index.css'
import './style.css'
import {World, Player} from './world.js'
import {createView} from './view.js'
const world = new World()
const player = new Player(world)
if (innerWidth<innerHeight) {player.x-=.76;player.z+=1.48}
const view = createView(document.querySelector('#world'),world,player)
view.render(.016,0)
import {icon,blockIcon} from './icons.js'
import {blocks} from './world.js'
const $ = id=>document.getElementById(id)
for(const button of document.querySelectorAll('[data-icon]')) button.innerHTML=icon(button.dataset.icon)
$('sound').innerHTML=icon('sound')
$('place').innerHTML=blockIcon('grass',true)
const slots=Object.keys(blocks).slice(0,6)
slots.forEach((type,i)=>{
  const button=document.createElement('button')
  button.setAttribute('aria-label',blocks[type][0])
  button.setAttribute('aria-pressed',!i)
  button.innerHTML=blockIcon(type)
  $('belt').insertBefore(button,$('bag'))
})
