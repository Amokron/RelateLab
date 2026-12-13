'use strict'
// Run after assets2d/score.py. This suite checks the film rig in source-pixel
// space, independent of camera crop, subtitles and video compression.
const assert = require('node:assert/strict')
const {rig, holdPhone, grasp, loadReel} = require('../assets2d/performance/lead.cjs')
const {handBones} = require('../assets2d/performance/console.cjs')
const {profile} = require('../assets2d/performance/pair.cjs')
const {xu, ning} = require('../assets2d/performance/beats.cjs')
const {reelRig} = require('../assets2d/performance/reel.cjs')

let minArea = Infinity, sampled = 0
const distance = (a,b) => Math.hypot(a.x-b.x,a.y-b.y)

function checkSurface(part, move, time, x, y, w, h, step=15) {
  for (let a=x; a<x+w; a+=step) for (let b=y; b<y+h; b+=step) {
    const o=move(a,b), right=move(a+1,b), below=move(a,b+1)
    const area=(right.x-o.x)*(below.y-o.y)-(below.x-o.x)*(right.y-o.y)
    if (!(area>0 && Number.isFinite(area) && o.l>0 && Number.isFinite(o.l))) {
      throw Error(part+' folded or nonfinite at '+time+' s, '+a+','+b)
    }
    minArea=Math.min(minArea,area)
    sampled++
  }
}

function checkLead(lin,t) {
  const p=lin ? ning(t) : xu(t)
  const bones=rig(lin,p)
  assert.ok(p.lips>=0 && p.lips<=1 && p.blink>=0 && p.blink<=1)
  assert.ok(p.closure<.98 || p.lips<=.021, 'bilabial failed to close at '+t)
  checkSurface('head',bones.skull,t,570,10,512,520,11)
  checkSurface('body',bones.torso,t,262,360,1050,580,17)
  if (lin) {
    const touch=holdPhone(p,bones)
    if (p.touch>.992) {
      assert.ok(distance(touch(1105,332),bones.skull(1021,339))<5,'off headset at '+t)
    }
    checkSurface('grip on cup',touch,t,1040,240,246,700,11)
    checkSurface('grip on cord',grasp(p,bones),t,580,684,370,261)
  } else {
    checkSurface('reel',loadReel(p,bones),t,400,621,911,317)
  }
}

// Evaluate the relevant tracks on the film clock including the release
// and follow-through. The camera only sees the hand through 3.58 seconds.
for (let i=0; i<52*60; i++) {
  const t=i/60
  if (t<3.58 || t>=21.06 && t<23.95 || t>=28.05 && t<29.83) {
    const q=handBones(t)
    if (q.press>0) {
      const pad=q.bone(867,575), cap=q.cap(814,609)
      assert.ok(distance(pad,cap)<3.3,'button moved before contact at '+t)
    }
    checkSurface('hand',q.bone,t,836,0,835,590)
    checkSurface('button',q.cap,t,655,538,320,185,7)
  } else if (t>=16 && t<17.69) {
    const r=reelRig(t)
    checkSurface('left sleeve',r.sleeve,t,17,475,452,465,9)
    checkSurface('right sleeve',r.sleeve,t,1176,475,448,465,9)
    checkSurface('reel insert',r.drum,t,485,137,705,730,27)
    checkSurface('left hand',r.hand,t,350,219,308,438)
    checkSurface('right hand',r.hand,t,1054,253,274,416)
  } else if (t>=17.69 && t<28.05 || t>=45.46 && t<47.65) {
    checkLead(false,t)
  } else if (t>=29.83 && t<37.65) {
    checkLead(true,t)
  } else if (t>=41.72 && t<45.46) {
    for (const side of [true,false]) {
      checkSurface('profile',profile(side,t).pose,t,side?1040:0,92,630,770)
    }
  }
}

assert.ok(reelRig(16.05).center.y-reelRig(17.3).center.y>250)
for (const t of [3.37,23,28.78]) {
  assert.ok(handBones(t-.07).press===0 && handBones(t+.13).press===1)
  if (t>6) assert.equal(handBones(t+.75).press,0)
}
const before=ning(29.85), after=ning(30.71)
const resting=rig(true,before), raised=rig(true,after)
assert.ok(holdPhone(before,resting)(1105,332).y-holdPhone(after,raised)(1105,332).y>140)
assert.ok(distance(resting.torso(1092,644),raised.torso(1092,644))>12)
assert.ok(distance(resting.skull(844,293),raised.skull(844,293))>20)
assert.ok(xu(20.94).lips===0 && ning(34.47).lips>.8 && ning(35.97).lips===0)
assert.ok(profile(false,42.6).glance===0 && profile(true,42.6).glance>.7)
console.log('PASS 60 Hz film. Contact, release, turn, pause and '+sampled+' local areas, min '+minArea.toFixed(3))
