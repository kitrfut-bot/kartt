import '@fontsource/lilita-one/latin-400.css'
import '@fontsource-variable/fredoka/index.css'
import './style.css'
import {World, Player, blocks, inside} from './world.js'
import {createView} from './view.js'
import {icon,blockIcon} from './icons.js'
import {Sounds} from './sounds.js'
import {controls} from './controls.js'

const $ = id => document.getElementById(id)
const saveKey='paperwild:v1'
let stored={}
try { stored=JSON.parse(localStorage.getItem(saveKey)) || {} } catch { /* Storage is optional. */ }
const world=new World(Array.isArray(stored.edits)?stored.edits:[])
const player=new Player(world)
const home=()=>player.reset(innerWidth<innerHeight)
home()
const view=createView($('world'),world,player)
const sound=new Sounds()
const menu=$('menu')
const types=Object.keys(blocks)
const slots=stored.slots?.length===6 && stored.slots.every(t=>types.includes(t))?stored.slots:types.slice(0,6)
let selected=slots[stored.selected]?stored.selected:0
let noticeTimer
function notice(text) {
  $('notice').textContent=text
  $('notice').classList.add('visible')
  clearTimeout(noticeTimer)
  noticeTimer=setTimeout(()=>$('notice').classList.remove('visible'),1250)
}
function save() {
  try {
    localStorage.setItem(saveKey, JSON.stringify({edits:[...world.edits],slots,selected,sound:sound.enabled}))
  } catch { notice('Could not save on this device') }
}
function audio(enabled) {
  sound.setEnabled(enabled)
  $('sound').setAttribute('aria-pressed',enabled)
  $('sound').innerHTML=icon(enabled?'sound':'muted')
}
audio(stored.sound!==false)
for (const event of ['pointerdown','keydown']) addEventListener(event,()=>sound.unlock(),{capture:true})
$('sound').onclick=async()=>{
  audio(!sound.enabled)
  save()
  if(sound.enabled) {await sound.unlock(); sound.play('select')}
}

for(const button of document.querySelectorAll('[data-icon]')) button.innerHTML=icon(button.dataset.icon)
function setSlot(button,type,pressed) {
  button.setAttribute('aria-label',blocks[type][0])
  button.setAttribute('aria-pressed',pressed)
  button.innerHTML=blockIcon(type)
}
const tray=slots.map((_,i)=>{
  const button=document.createElement('button')
  $('belt').insertBefore(button,$('bag'))
  button.onclick=()=>select(i)
  return button
})
function drawTray() {
  tray.forEach((b,i)=>setSlot(b,slots[i],selected===i))
  $('place').innerHTML=blockIcon(slots[selected],true)
}
function select(i) {
  selected=i
  drawTray()
  notice(blocks[slots[i]][0])
  sound.play('select')
  save()
}
drawTray()

function jump() {
  if(player.jump()) sound.play('jump')
}
function act(action,x,y) {
  const hit=x===undefined?view.aim():view.pick(x,y)
  if(hit==='fox') return sound.play('open')
  if(!hit) return notice('Aim at a nearby block')
  const placing=action==='place'
  const cell=placing?hit.previous:hit.cell
  if(!inside(...cell) || cell[1]===0) return notice('Edge of the world')
  if(placing && player.collides(player.x,player.y,player.z,cell)) return notice('Step back to build here')
  world.edit(...cell,placing?slots[selected]:null)
  view.edit(cell,placing?slots[selected]:hit.type)
  sound.play(action)
  save()
}

const page=$('page')
function option(label,action,style='') {
  const button=document.createElement('button')
  button.className='paper '+style
  button.textContent=label
  button.onclick=action
  page.append(button)
}
function close() {
  menu.close()
  sound.play('close')
}
function open(kind) {
  input.clear()
  sound.play('open')
  $('title').textContent={pause:'Paused',help:'How to play',bag:'Backpack',reset:'Start over?'}[kind]
  page.replaceChildren()
  if(kind==='bag') {
    page.innerHTML='<p>Pick a block for your selected slot.</p><div id="library"></div>'
    for(const type of types) {
      const button=document.createElement('button')
      setSlot(button,type,slots[selected]===type)
      button.title=blocks[type][0]
      button.onclick=()=>{
        if(!slots.includes(type)) slots[selected]=type
        select(slots.indexOf(type))
        close()
      }
      $('library').append(button)
    }
  } else if(kind==='help') {
    page.innerHTML=`<div class="guide">
      ${icon('arrow')}<p>Use the pad to move. Drag the world to look around.</p>
      ${icon('jump')}<p>Jump up ledges with the up arrow.</p>
      ${icon('pick')}<p>Aim the crosshair and use the pick to break a block, or tap a block directly.</p>
      ${blockIcon('grass',true)}<p>Choose a block in the tray. Press + to build on the face you’re aiming at.</p>
      ${icon('bag')}<p>Open the backpack for more blocks. Your builds save on this device.</p>
      </div><p class="keys">WASD move · Arrows look · Space jump<br>F break · R place · 1–6 select · E backpack</p>`
    option('Got it',close,'primary')
  } else if(kind==='pause') {
    option('Resume',close,'primary')
    option('How to play',()=>open('help'))
    option('Return to start',()=>{ home(); close() })
    option('Reset world',()=>open('reset'),'danger')
  } else {
    page.innerHTML='<p>Resetting removes all your builds on this device. This cannot be undone.</p>'
    option('Keep my world',()=>open('pause'),'primary')
    option('Reset world',()=>{world.edits.clear();save();location.reload()},'danger')
  }
  if(!menu.open) menu.showModal()
}
for(const id of ['help','pause','bag']) $(id).onclick=()=>open(id)
$('close').onclick=close
menu.onclick=e=>{if(e.target===menu)close()}
const input=controls(player,{menu,jump,act,select,open,close})

let last=performance.now(), time=0, distance=0
function frame(now) {
  const dt=Math.min(.12,(now-last)/1000)
  last=now
  if(!menu.open && !document.hidden) {
    const {x,z}=player
    input.update(dt)
    time+=dt
    if(player.grounded) distance+=Math.hypot(x-player.x,z-player.z)
    if(distance>1.42) {sound.play('step');distance=0}
    view.render(dt,time)
  }
  requestAnimationFrame(frame)
}
requestAnimationFrame(frame)
