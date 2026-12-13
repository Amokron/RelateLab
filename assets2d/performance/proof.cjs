'use strict'
const {painting,lib,Stage}=require('./mesh.cjs')
const fs=require('node:fs'), path=require('node:path')
const {loadLead,perform}=require('./lead.cjs')
const {loadPair,performPair}=require('./pair.cjs')
const {loadConsole,performConsole}=require('./console.cjs')
const {loadReel,performReel}=require('./reel.cjs')
const out=path.resolve(__dirname,'../../verification/local/performance')
const {createCanvas}=lib
async function main(){
  fs.mkdirSync(out,{recursive:true})
  const name=process.argv[2]||'ning'
  const actor=await (name==='reel'?loadReel():name==='duo'?loadPair():name==='switch'?loadConsole():loadLead(name==='ning'))
  const frames=process.argv.slice(3).map(Number)
  for(const t of frames){
    const c=createCanvas(1672,941).getContext('2d')
    c.drawImage(actor.back.img,0,0,1672,941)
    console.time('pose')
    const p=(name==='reel'?performReel:name==='duo'?performPair:name==='switch'?performConsole:perform)(new Stage(c),actor,t)
    console.timeEnd('pose')
    if(p?.yaw!==undefined)console.log(name,t,'angle',p.yaw.toFixed(2),p.pitch.toFixed(2),'lip',p.lips.toFixed(3),'eye',p.blink.toFixed(2))
    fs.writeFileSync(path.join(out,name+'-'+t+'.png'),c.canvas.toBuffer('image/png'))
  }
}
main().catch(e=>{console.error(e);process.exit(1)})
