import test from 'node:test'
import assert from 'node:assert/strict'
import { World, Player } from './world.js'

test('jump is available after split 60 Hz frames and clears a one-block ledge',()=>{
  const player=new Player(new World())
  const step=()=>{
    player.update(1/90,0,0)
    player.update(1/180,0,0)
  }
  step()
  assert.equal(player.jump(),true)
  assert.equal(player.jump(),false)
  let high=player.y
  for(let i=0; i<60; i++) {
    step()
    high=Math.max(high,player.y)
  }
  assert.ok(high>4)
  assert.equal(player.y,3)
  assert.ok(player.grounded)
})

test('a block occupies its cell, blocks walking, and survives a reload',()=>{
  const world=new World()
  const player=new Player(world)
  player.yaw=0
  const hit=world.target([.5,4.6,-.5],[0,-1,0])
  assert.deepEqual(hit.cell,[0,2,-1])
  assert.deepEqual(hit.previous,[0,3,-1])
  assert.equal(player.collides(player.x,player.y,player.z,hit.previous),false)
  assert.equal(player.collides(player.x,player.y,player.z,[0,3,0]),true)
  world.edit(...hit.previous,'brick')
  for(let i=0;i<30;i++) player.update(1/90,1,0)
  assert.ok(player.z>=.25 && player.z<.3)
  const restored=new World([...world.edits])
  assert.equal(restored.get(...hit.previous),'brick')
  restored.edit(...hit.cell,null)
  assert.equal(new World([...restored.edits]).get(...hit.cell),undefined)
})

test('both starting camera angles have a reachable building face',()=>{
  const world=new World()
  const player=new Player(world)
  for(const portrait of [false,true]) {
    player.reset(portrait)
    const {x,y,z,yaw,pitch}=player
    const ray=[Math.sin(yaw)*Math.cos(pitch),-Math.sin(pitch),-Math.cos(yaw)*Math.cos(pitch)]
    const eye=[x,y+1.6,z]
    const hit=world.target(eye,ray)
    assert.equal(hit.type,'water')
    world.edit(...hit.previous,'planks')
    assert.deepEqual(world.target(eye,ray).cell,hit.previous)
    world.edit(...hit.previous,null)
  }
})
