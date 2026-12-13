'use strict'
// The editor works in seconds on the final 30 Hz audio clock. The cue sheet
// supplies the exact playback speed of each extract, including Lin's faster take.
const {lerp,smooth,fall,clamp}=require('./mesh.cjs')
const tracks=require('../tracks.json'), spans=require('../syllables.json')
const cues=require('../../verification/local/cinema/cues.json')
const envelope=require('../../verification/local/cinema/voice.json')
const {sin,min,max}=Math
function key(t,...pairs){
  if(t<=pairs[0])return pairs[1]
  for(let i=2;i<pairs.length;i+=2)if(t<=pairs[i]){
    return lerp(pairs[i-1],pairs[i+1],smooth(pairs[i-2],pairs[i],t))
  }
  return pairs.at(-1)
}
function blink(t,...beats){
  let v=0
  for(const b of beats){
    const d=t-b
    v=max(v,smooth(-.085,-.008,d)*smooth(.165,.021,d))
  }
  return v
}
const wide=[0,.47,.99,.74,.34,.405,.19]
const round=[0,.08,.02,.69,.02,.95,0]
const stretch=[0,.18,.2,0,.83,0,.28]
function filter(track,x,targets,sigma){
  let v=0,sum=0
  for(let i=Math.floor(x)-5;i<=Math.floor(x)+5;i++){
    const w=fall(i,x,sigma)
    if(i>=0&&i<track.length)v+=w*targets[+track[i]]
    sum+=w
  }
  return v/sum
}
function articulation(t){
  const i=t*30, j=i|0, level=lerp(envelope[j]||0,envelope[j+1]||0,i-j)
  const pose={jaw:0,lips:0,round:0,spread:0,stress:0,voice:0,closure:0}
  for (const [start,id,rate] of cues){
    const track=tracks[id]
    const ms=(t-start)*rate*1000
    if(!track||ms< -75||ms>=track.length*40+110)continue
    const x=ms/40-.5
    let seal=0
    for(const [,pin,a,b] of spans[id]){
      if(/^[bpm]/.test(pin)){
        const end=a+min(39,(b-a)*.22)
        seal=max(seal,smooth(a-44,a-6,ms)*smooth(end+34,end-7,ms))
      }
    }
    const power=.76+.26*Math.sqrt(level)
    const open=filter(track,x+.34,wide,1.24)
    const jaw=filter(track,x-.58,wide,1.66)
    const hush=1-smooth(0,.09,level)
    pose.lips=clamp((open*power-.065*hush)*(1-seal))
    pose.jaw=jaw*power*(1-.4*seal)
    pose.round=filter(track,x+.76,round,1.33)*(1-.53*seal)
    pose.spread=filter(track,x+.27,stretch,1.6)*(1-.55*seal)
    pose.stress=filter(track,x-.97,wide,2.55)
    pose.closure=seal
    pose.voice=level
  }
  return pose
}
function xu(t){
  const b=(at,len=.22)=>fall(t,at,len)
  const p=articulation(t)
  const finish=t>40
  p.breath=sin(1.54*t+.48)+.56*b(26.04,.43)+.49*b(45.56,.25)
  // The gaze leads each change in attitude. Torso, clavicles and the object
  // start separately. Wrist contact is solved in the prop's frame.
  p.lift=key(t,16,0,17.31,1,17.72,.94,18.61,.97,19.41,.91,20.89,.78,23.95,.64,24.7,.56,25.48,.43,26.57,.21,27.91,.16,44,-.16)
  p.reelAngle=key(t,16,-6,17.25,2.5,17.99,1,19.32,1.55,20.96,-1.3,24,-.7,25.38,1.1,26.62,-3.8,28,-3)
  p.reelShift=key(t,16,32,17.39,-9,18.97,-4,20.89,-15,23.94,1,25.26,-10,26.61,21,27.9,17)
  p.grip=.29+.64*b(17.15,.59)+.62*b(20.28,.34)+.57*b(24.39,.56)+.6*b(27.29,.63)
  p.look=key(t,16,-.19,17.49,-.26,17.63,.68,18.49,.62,18.61,.19,19.86,.12,20.04,-.53,20.81,-.51,23.95,.32,24.39,.37,24.56,-.13,25.36,-.05,25.51,-.47,26.13,-.56,26.29,.48,27.16,.39,27.29,.16,45.49,.63,45.85,.56,46.06,-.26,46.55,-.08,46.7,.05)
  p.glance=key(t,16,1,17.46,.91,17.65,-.12,18.18,-.07,19.06,.05,20,.04,20.42,.21,21,.42,23.94,.52,24.37,.36,24.66,.05,25.31,.03,25.89,.8,26.16,.6,26.4,-.13,27.91,.05,45.52,-.04,46,.1,46.31,.36,46.54,.03,47.54,.04)
  p.yaw=key(t,16,-5.9,17.38,-6.4,18.31,3.2,18.97,2.8,19.37,1.35,19.94,1.63,20.89,-5.3,24,-3.9,24.84,1.1,25.41,.6,26.08,-5,26.93,3.3,27.9,2.6,45.46,4.93,45.83,4.55,46.56,-3.8,47.55,-2.4)
  p.pitch=key(t,16,6.2,16.86,8,17.61,7.4,18.24,-2.4,18.65,.37,19.38,-1.05,20.34,1.29,21.1,4.6,23.95,4.9,24.66,.11,25.46,1,26.04,5.1,26.67,-1.82,27.4,.63,27.88,.04,45.46,-1,46.51,1.5,47.39,-.24)+1.47*b(19.78,.13)+1.36*b(24.87)+2*b(27.55,.15)+2.8*b(46.94,.167)
  p.roll=key(t,16,3.2,17.43,1.9,18.55,-1.6,19.67,-.79,21.1,2.37,23.96,-2,24.78,.54,26.11,2.21,27.2,-1.72,28.1,-1,45.46,-2.82,46.59,2.13,47.49,1.32)
  p.sway=key(t,16,-.56,17.6,.21,18.97,.42,21,-.25,24,-.32,25.4,.05,26.11,-.34,27.28,.62,28,.47,45.46,-.41,46.66,.45,47.52,.39)
  p.lean=key(t,16,.21,17.6,-.37,18.79,-.07,20.88,.46,23.95,-.34,25,.33,26.27,-.2,27.5,.67,28,.53,45.5,.04,46.97,.7,47.65,.52)
  p.blink=blink(t,17.62,20.29,24.21,25.94,27.91,46.32)
  p.brow=.48*b(17.98,.42)+.66*b(19.23,.42)-.38*b(20.58,.45)+.41*b(24.45,.29)-.48*b(25.46,.42)+.55*b(26.69,.41)+.71*b(45.99,.36)-.04
  p.worry=.19+.53*b(20.62,.77)+.67*b(25.47,.64)+.19*b(27.24,.6)
  p.squint=.049+.083*b(20.64,.39)+.072*b(25.21,.34)
  p.smile=finish?.45*smooth(46.38,47.39,t):-.11
  p.follow=.6*b(18.11,.26)-b(20.61,.32)+b(26.53,.31)-.79*b(46.26,.24)
  return p
}
function ning(t){
  const b=(at,len=.22)=>fall(t,at,len)
  const p=articulation(t)
  p.breath=sin(1.68*t+.44)+.81*b(32.07,.36)+.84*b(34,.33)+.59*b(36.12,.28)
  p.touch=key(t,29.84,0,30.71,1,31.15,.975,31.77,1,32.93,.67,33.45,.66,34.52,1,35.53,.99,36.28,.89,37.45,.97)
  p.grip=key(t,29.78,.16,30.64,.77,31.6,.61,32.17,.25,33.56,.7,34.71,1,35.94,.56,36.95,.91,37.6,.63)
  p.sway=key(t,29.77,.49,30.65,-.14,31.76,-.24,32.74,.2,33.85,.44,34.95,-.48,35.63,-.38,36.51,-.54,37.51,-.32)
  p.lean=key(t,29.76,-.33,30.73,.18,31.47,.32,32.63,-.24,33.77,.12,34.82,.65,35.46,.53,36.09,.21,36.85,.73,37.55,.54)
  p.look=key(t,29.76,.42,30.11,.49,30.27,-.59,31.6,-.55,31.76,.33,32.46,.39,32.59,-.18,33.81,-.22,33.99,-.48,34.23,-.54,34.38,-.11,35.58,-.05,35.76,-.28,36.02,-.25,36.17,.05,37.43,.08)
  p.glance=key(t,29.76,.67,30.13,.56,30.36,-.1,31.26,.08,31.85,.42,32.23,.69,32.67,.24,33.21,.11,33.99,.44,34.32,-.13,35.55,.04,35.86,.66,36.3,-.02,37.42,.08)
  p.yaw=key(t,29.73,5.73,30.11,5.11,30.98,-4.87,31.47,-4.11,32.37,3.97,33.26,1.8,34.01,2.25,34.86,-4.19,35.67,-3.7,36.36,-.17,37.55,-1.85)
  p.pitch=key(t,29.68,4.26,30.08,4.72,30.68,-1.92,31.62,1.7,32.23,5.75,32.96,.71,33.71,1.82,34.15,3.99,34.64,-2.62,35.16,-.28,35.96,4.57,36.47,-1.2,37.44,.17)+1.77*b(31.48)+1.43*b(35.47,.18)+2.2*b(37.03,.17)
  p.roll=key(t,29.81,2.1,30.75,4.03,31.79,2.54,32.95,-2.11,33.82,-1.9,34.69,2.62,35.62,1.67,36.53,-1.64,37.47,-.94)
  p.blink=blink(t,30.17,31.85,33.85,35.88)
  p.brow=.49*b(30.56,.33)-.39*b(31.41,.48)+.43*b(32.51,.53)+.37*b(34.44,.27)+.25*b(36.78,.45)
  p.worry=.15+.32*b(31.3,.53)+.56*b(33.45,1.08)+.52*b(35.1,.73)+.77*b(36.85,.66)
  p.squint=.03+.13*b(31.58,.44)+.12*b(35.3,.41)+.084*b(37.11,.48)
  p.smile=-.19-.21*b(36.84,.59)
  p.follow=-.96*b(30.64,.36)+.87*b(32.07,.33)-1.16*b(34.56,.33)+.72*b(36.28,.37)
  return p
}
module.exports={key,blink,articulation,xu,ning}
