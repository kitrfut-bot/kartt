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
