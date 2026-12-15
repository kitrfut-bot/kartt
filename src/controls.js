const directions = {forward:'KeyW',back:'KeyS',left:'KeyA',right:'KeyD'}

export function controls(player,{menu,jump,act,select,open,close}) {
  const keys=new Set()
  const pad=document.querySelector('#move')
  const buttons=[...pad.children]
  const pressed=new Map()
  let looking=null
  let moving=null
  let axisX=0,axisY=0

  function feedback() {
    for(const button of buttons) {
      const dir=button.dataset.move
      const down={forward:axisY>0,back:axisY<0,left:axisX<0,right:axisX>0}
      button.classList.toggle('held',down[dir]||keys.has(directions[dir]))
    }
  }
  function steer(e) {
    const rect=pad.getBoundingClientRect()
    const x=(e.clientX-rect.left)/rect.width-.5, y=.5-(e.clientY-rect.top)/rect.height
    const threshold=Math.max(.12,Math.hypot(x,y)*.4)
    axisX=Math.abs(x)>threshold?Math.sign(x):0
    axisY=Math.abs(y)>threshold?Math.sign(y):0
    feedback()
  }
  pad.onpointerdown=e=>{
    if (moving!==null) return
    pad.setPointerCapture(e.pointerId)
    moving=e.pointerId
    steer(e)
  }
  pad.onpointermove=e=>{if(e.pointerId===moving) steer(e)}

  // Browsers may suppress synthetic clicks after a swipe or a second touch.
  for (const bar of document.querySelectorAll('#belt, #options')) {
    bar.addEventListener('touchend',e=>{
      const button=e.target.closest('button')
      if(!button || !e.cancelable) return
      e.preventDefault()
      const touch=e.changedTouches[0]
      if (button.contains(document.elementFromPoint(touch.clientX,touch.clientY))) button.click()
    },{passive:false})
  }

  function rotate(yaw,pitch) {
    player.yaw+=yaw
    player.pitch=Math.max(-1.5,Math.min(1.5,player.pitch+pitch))
  }
  const canvas=document.querySelector('#world')
  canvas.oncontextmenu=e=>e.preventDefault()
  canvas.onpointerdown=e=>{
    if(looking || e.button===1) return
    canvas.setPointerCapture(e.pointerId)
    looking={id:e.pointerId,button:e.button,x:e.clientX,y:e.clientY,drag:false}
  }
  canvas.onpointermove=e=>{
    if(looking?.id!==e.pointerId) return
    const dx=e.clientX-looking.x,dy=e.clientY-looking.y
    if(!looking.drag && Math.hypot(dx,dy)<5) return
    const speed=2.7/Math.max(440,Math.min(innerWidth,innerHeight))
    rotate(dx*speed,dy*speed)
    looking.drag=true
    looking.x=e.clientX
    looking.y=e.clientY
  }
  canvas.onpointerup=e=>{
    if(looking?.id===e.pointerId && !looking.drag) act(looking.button===2?'place':'break',e.clientX,e.clientY)
  }

  function release(e) {
    if (moving===e.pointerId) {
      moving=null
      axisX=axisY=0
      feedback()
    }
    if (looking?.id===e.pointerId) looking=null
    pressed.delete(e.pointerId)
  }
  for (const event of ['pointerup','pointercancel','lostpointercapture']) addEventListener(event,release)
  for(const button of document.querySelectorAll('#actions button')) {
    const perform=()=>button.id==='jump'?jump():act(button.id)
    button.onpointerdown=e=>{
      button.setPointerCapture(e.pointerId)
      perform()
      pressed.set(e.pointerId,{perform,wait:.43})
    }
    button.onclick=e=>{if(e.detail===0) perform()}
  }
  function clear() {
    keys.clear()
    pressed.clear()
    moving=looking=null
    axisX=axisY=0
    feedback()
  }
  addEventListener('blur',clear)
  addEventListener('keydown',e=>{
    if (e.ctrlKey||e.metaKey||e.altKey) return
    if(e.code==='Escape') {
      e.preventDefault()
      if(!e.repeat) menu.open ? close() : open('pause')
      return
    }
    if(menu.open) return
    if(e.code==='Space'||e.code.startsWith('Arrow')) e.preventDefault()
    if(e.repeat) return
    keys.add(e.code)
    feedback()
    if(e.code==='Space') jump()
    if(e.code==='KeyF') act('break')
    if(e.code==='KeyR') act('place')
    if(e.code==='KeyE') open('bag')
    if(e.code==='KeyH') open('help')
    if(/^Digit[1-6]$/.test(e.code)) select(Number(e.code.at(-1))-1)
  })
  addEventListener('keyup',e=>{keys.delete(e.code);feedback()})
  const axis=(a,b)=>Number(keys.has(a))-Number(keys.has(b))
  function update(dt) {
    rotate(axis('ArrowRight','ArrowLeft')*dt*1.85,axis('ArrowDown','ArrowUp')*dt*1.48)
    for(const press of pressed.values()) {
      press.wait-=dt
      if(press.wait<=0) {
        press.perform()
        press.wait=.22
      }
    }
    const dx=axisX+axis('KeyD','KeyA'), dy=axisY+axis('KeyW','KeyS')
    for(let left=dt;left>0;left-=1/90) player.update(Math.min(left,1/90),dy,dx)
  }
  return {clear,update}
}
