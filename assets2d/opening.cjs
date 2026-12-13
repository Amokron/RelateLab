// Two native storyboards, one audio clock. Run score.py before rendering.
const fs=require('node:fs'), path=require('node:path'), {once}=require('node:events'), {spawn}=require('node:child_process')
const root=path.resolve(__dirname,'..'), tmp=path.join(root,'verification/local/cinema')
const raw=path.join(root,'entry/src/main/resources/rawfile')
const out=path.join(tmp,'../performance')
fs.mkdirSync(out,{recursive:true})
const {Stage}=require('./performance/mesh.cjs')
const {loadLead,perform}=require('./performance/lead.cjs')
const {loadConsole,performConsole}=require('./performance/console.cjs')
const {loadPair,performPair}=require('./performance/pair.cjs')
const {key}=require('./performance/beats.cjs')
const {loadReel,performReel}=require('./performance/reel.cjs')
const fps=process.argv.includes('--30')?30:60
function energy(time){
 const f=time*30,j=Math.floor(f)
 return (env[j]||0)*(1-(f-j))+(env[j+1]||0)*(f-j)
}
const cast={}
const {createCanvas,loadImage,GlobalFonts}=require(require.resolve('@napi-rs/canvas',{paths:[path.join(tmp,'../open2d'),__dirname]}))
const env=require(path.join(tmp,'voice.json')), ff=process.env.FFMPEG||path.join(tmp,'../intro-render/ffmpeg.exe')
for(const [f,n] of [['STSONG.TTF','Book'],['simkai.ttf','Ink'],['msyh.ttc','Sans'],['consola.ttf','Mono']])
 if(!GlobalFonts.registerFromPath('C:/Windows/Fonts/'+f,n)) throw Error(f)
const {sin,cos,PI,min,max,pow,exp}=Math, tau=2*PI, clamp=x=>max(0,min(1,x)), ease=x=>clamp(x)**2*(3-2*clamp(x))
const cream='#fff2d9', gold='#ffcc89', night='#051317', ink='#30271d'
let ctx,W,H,p,art={},t,vol
function scope(fn,alpha=1){if(alpha<=0)return;ctx.save();ctx.globalAlpha*=clamp(alpha);fn();ctx.restore()}
function box(x,y,w,h,col){ctx.fillStyle=col;ctx.fillRect(x,y,w,h)}
function line(x,y,u,v,c,w=.8){ctx.beginPath();ctx.moveTo(x,y);ctx.lineTo(u,v);stroke(c,w)}
function stroke(c,w){ctx.strokeStyle=c;ctx.lineWidth=w;ctx.stroke()}
function fill(c){ctx.fillStyle=c;ctx.fill()}
function dot(x,y,r,c,h=r){ctx.beginPath();ctx.ellipse(x,y,r,h,0,0,tau);fill(c)}
function ring(x,y,r,c,w){ctx.beginPath();ctx.arc(x,y,r,0,tau);stroke(c,w)}
function gradient(x,y,u,v,...cols){let g=ctx.createLinearGradient(x,y,u,v);cols.forEach((c,i)=>g.addColorStop(i/(cols.length-1),c));return g}
function glow(x,y,r,c){let g=ctx.createRadialGradient(x,y,0,x,y,r);g.addColorStop(0,c);g.addColorStop(1,c.slice(0,7)+'00');box(x-r,y-r,2*r,2*r,g)}
function text(s,x,y,size,color=cream,face='Book',align='center'){
 ctx.textBaseline='middle';ctx.textAlign=align;ctx.font=size+'px '+face;ctx.fillStyle=color;ctx.fillText(s,x,y)
}
function caption(s,a,b){
 const lines=s.split('|'),z=p?24:21
 scope(()=>{
  ctx.shadowColor='#000';ctx.shadowBlur=5
  lines.forEach((l,i)=>text(l,W/2,H*.88+(i-lines.length+1)*36,z,'#fffcf3','Sans'))
 },min(ease((t-a)/.14),ease((b-t)/.16)))
}
function tint(a){scope(()=>box(0,0,W,H,night),a)}
function light(x,y,r,a){scope(()=>{ctx.globalCompositeOperation='screen';glow(x,y,r,'#ff992da0')},a)}
function room(hall,z,ax,ay){
 const img=hall?art.hall:art.studio
 const w=max(W/img.width,H/img.height)*z*img.width,h=w*img.height/img.width
 scope(()=>{
  ctx.translate((W-w)*ax,(H-h)*ay);ctx.scale(w/960,h/540)
  ctx.drawImage(img,0,0,960,540)
  const right=hall?(p?650:610):0,span=hall?335:p?286:374
  // Rain behind the mullions, occasional drops that catch a window reflection
  for(let i=0;i<164;i++){
   let q=(i*61.2+t*(112+71*sin(i*58)))%322,x=right+(i*67.77)%span-q*.045
   if(x<right||q>(hall?246+.22*(x-right):306))continue
   line(x,q,x+.72,q-8-i%7,'#b2daff40',.55)
   if(i%9===0)dot(x,(q+i)%227,.84,'#d7f0ff75',1.62)
  }
  if(hall)light(p?144:262,p?212:239,134,.36+.054*sin(t*3))
  else{
   light(p?428:451,p?315:282,130,.48+.07*sin(t*3.65))
   light(p?882:575,p?58:91,94,.27)
   for(const [x,y] of p?[[779,358],[847,358]]:[[583,320],[605,320]]){
    const a=-.66+.85*vol+.24*sin(t*11)
    line(x,y+2,x+sin(a)*6,y+2-cos(a)*6,'#66240a',.86)
   }
  }
 })
}
function air(){
 for(let i=0;i<53;i++){
  const x=(i*153.237+t*3+9*cos(t*.73+i))%W,y=(H*2+i*68.781-t*(i%4+3))%H
  scope(()=>dot(x,y,.43+i%6*.15,gold),.17+.14*cos(i*2+t*1.47))
 }
 let g=ctx.createRadialGradient(W/2,H*.46,H*.16,W/2,H*.46,Math.hypot(W,H)*.54)
 g.addColorStop(0,'#040a0f00');g.addColorStop(1,'#02090fd9')
 box(0,0,W,H,g);box(0,H*.64,W,H*.36,gradient(0,H*.64,0,H,'#020b1100','#030d15b8','#03090df7'))
}
// Independent rigid reels, rotating around their axles. A falling angular speed
// in the last beat lets the tape coast to a stop as the question ends.
function transport(u){
 const a=min(u,3.39)+.188*(1-exp(-max(0,u-3.39)/.188))
 shot('deck',836,460,p?1.06+.011*u:1.02+.055*u,()=>{
  for(const [x,y,r,omega] of [[587,340,196,2.43],[1085,340,196,2.72],[541,582,23,5.1],[1131,582,23,5.1]]){
   scope(()=>{
    ctx.translate(x,y);ctx.beginPath();ctx.arc(0,0,r,0,tau);ctx.clip()
    ctx.rotate(a*omega);ctx.drawImage(art.deck,x-r,y-r,r*2,r*2,-r,-r,r*2,r*2)
   })
   glow(x+110,y-76,112,'#ffab352b')
  }
  rain(0,333,0,441,52,156)
  glow(836,751,42,'#ff4300bd')
  for(const x of [724,947])light(x,720,109,.18+.5*vol)
 },true)
 if(p){
  text('原 带   /   试 听',W/2,H*.153,18,gold,'Sans')
  for(let j=-62;j<63;j++){
   const h=1+21*energy(t+j/30)*Math.abs(cos(j*19))
   line(W/2+j*2.8,H*.795-h,W/2+j*2.8,H*.795+h,gold,1.1)
  }
 }
}
function ledger(){
 const u=t-6
 room(false,1.48,.44,.73);tint(.39)
 scope(()=>{
  ctx.translate(W/2,H*.444+64*(1-ease(u/.57))-6*u)
  ctx.rotate(-.047-.057*(1-ease(u/.74)))
  const s=(p?.78:1.05)+.038*u;ctx.scale(s,s)
  box(-289,-162,593,367,'#050b0dde')
  box(-294,-171,588,358,'#493827')
  for(let i=7;i>=0;i--)box(-286+i,-166+i,569,342,i%2?'#7c674c':'#c7ad82')
  box(-286,-166,569,342,gradient(-240,-151,200,160,'#a38d6e','#f4ddb2','#dab482'))
  box(-263,-165,6,340,'#52261942')
  text('广 播 站 值 班 交 接 册',0,-109,28,ink,'Book')
  text('Nº  006',207,-80,12,'#703122','Mono')
  for(let y=-63;y<=138;y+=65)line(-226,y,232,y,'#514630')
  for(let x of [-226,-87,232])line(x,-63,x,132,'#514630')
  text('节目状态',-157,-30,22,ink);text('直播中断',61,-32,30,'#223340','Ink')
  text('事故原因',-157,35,22,ink);text('值班签字',-157,99,22,ink)
  for(let i=0;i<6;i++)dot(-273,i*53-131,5,'#302824')
  scope(()=>{ctx.rotate(.12);text('存 档',162,77,22,'#a5452a','Ink');ctx.strokeStyle='#9b4534';ctx.lineWidth=2;ctx.strokeRect(118,56,88,40)},.7)
  line(-48,45,-48+235*ease((u-1.17)/.95),45,'#963626',2)
  glow(-231+u*136,-128,237,'#ffffcc49')
 })
 air();caption('交接册上，「事故原因」还空着。',6.3,9.62)
 tint(.6*(1-ease(u/.25))+ease((t-9.51)/.37))
}
function flares(x,y,r,a){
 scope(()=>{
  ctx.globalCompositeOperation='screen';glow(x,y,r,'#ffae4077')
  box(x-2*r,y-1,4*r,2,gradient(x-r*2,y,x+2*r,y,'#ffe77900','#ffe69977','#ffe77900'))
 },a)
}
function rain(x0,x1,y0,y1,count,speed){
 scope(()=>{
  ctx.beginPath();ctx.rect(x0,y0,x1-x0,y1-y0);ctx.clip()
  for(let i=0;i<count;i++){
   const v=(i%31)/31,dy=(i*93.9+t*speed*(v+.85))%(y1-y0+55),y=y0+dy-16
   const x=x0+(i*197.31+2011-dy*(speed>400?.19:.035))%(x1-x0)
   const l=9+v*25
   line(x,y,x+l*(speed>400?.19:.035),y-l,i%4?'#abd7fb42':'#ffedbf57',.74+v*.94)
   if(speed<400&&i%3===0)dot(x,y,1.32,'#cdeaff94',2.4)
  }
 })
}
// Move the physical camera through a 1672 x 941 painted frame. Never distort a face.
function shot(name,x,y,z,overlay,format=false){
 const im=art[name]
 const k=(p&&format?W/1000:max(W/im.width,H/im.height))*z
 const dx=max(W-im.width*k,min(0,W/2-k*x))
 const dy=p&&format?H*.487-y*k:max(H-im.height*k,min(0,H/2-k*y))
 scope(()=>{
  ctx.translate(dx,dy);ctx.scale(k,k);ctx.drawImage(im,0,0)
  if(overlay)overlay()
  if(p&&format){
   box(0,0,im.width,100,gradient(0,0,0,100,night,'#05131700'))
   box(0,im.height-125,im.width,126,gradient(0,im.height-125,0,im.height,'#05131700',night))
  }
 })
}
function storm(u){
 shot('storm',1050+40*sin(.51*u),448,1+.036*u,()=>{
  rain(0,1672,0,941,460,830)
  flares(1069,442,208,.43+.05*sin(5*t))
  glow(1203,89,28,'#ff3000aa')
  scope(()=>dot(1203,89,5,'#fff8cc'),pow(max(0,cos(t*3)),5))
  for(let j=0;j<10;j++){
   scope(()=>{
    ctx.translate(1800-(198*j+u*(164+13*j))%2070,98+(j*165+u*86)%799+48*sin(j+u*2))
    ctx.rotate(.9*u+j)
    ctx.beginPath();ctx.moveTo(-25,0);ctx.quadraticCurveTo(-3,-17,24,0);ctx.quadraticCurveTo(6,16,-25,0)
    fill(gradient(-20,0,21,0,'#05151a','#182f32','#7a6941'))
   },.73)
  }
 })
}
function hand(){
 const past=t<6,u=past?t:t-21
 consoleAction(past?1.03+.064*u:1.53-.115*u,841,562,past?.55+.23*cos(t*10):.21)
 if(past){
  air()
  const y=H*.19
  scope(()=>{
   text('六 年 前',W/2,y,34,cream)
   text('校 园 广 播 站   /   直 播 中',W/2,y+43,15,gold,'Sans')
  },ease(t/.45)*(1-ease((t-2.68)/.57)))
  if(t<3.58){
   const u=ease((t-2.65)/.93)
   scope(()=>{
    const w=W*.34
    for(let j=0;j<48;j++){
     const level=(.08+.82*Math.abs(sin(t*9+j*.32)*cos(t*7-j*.2)))*(1-u)
     box(W/2-w/2+j*w/48,H*.78-level*24,2,level*24+.5,j>41?'#ff6633':gold)
    }
   },ease((t-.43)/.6))
  }
  tint(1-ease(t/.42)+ease((t-3.49)/.14))
  if(t>=3.58){
   const u=t-3.58
   scope(()=>{
    for(let i=-110;i<=110;i++){
     const v=1-clamp((u-.25+i/290)*2.65)
     const h=.52+v*(1+Math.abs(46*sin(i*.17)*cos(i*2.3)*sin(i*4+t*17)))
     line(W/2+i*1.83,H*.46-h,W/2+i*1.83,H*.46+h,gold,.89)
    }
    text('直 播 信 号 中 断',W/2,H*.46+64,20,cream,'Sans')
   },ease(u/.17)*(1-ease((t-5.6)/.4)))
  }
  caption('那声「等一下」很轻，',.33,3.31)
  caption('隔着玻璃谁也没听见。',3.37,5.95)
 }
}
// Intercut close-ups use separate camera tracks and the same physical performance.
// Expose the backplate first. Only the foreground surfaces follow the joints.
function closeActor(n,z,x,y){
 const name=n?'ning':'xu'
 shot(name,x,y,z,()=>{
  if(n){
   rain(1180,1672,0,710,105,126)
   flares(195,366,230,.37+.12*sin(t*4))
  }else{
   rain(0,491,0,487,85,106)
   flares(1283,362,222,.47+.055*sin(t*3))
  }
  perform(new Stage(ctx),cast[name],t)
  if(!n)scope(()=>glow(951,348,66,'#ffcb6444'),pow(max(0,cos(2.14*t)),3))
 })
}
function consoleAction(z,x,y,a){
 shot('switch',x,y,z,()=>{
  const q=performConsole(new Stage(ctx),cast.switch,t)
  flares(822,619,132,a+.36*q.press)
  light(q.targetX,q.targetY,63,.21*q.press)
  for(let i=0;i<3;i++)glow(345+i*70,368,45,'#ffb0331d')
 })
}
function identity(n,a,b){
 const y=p?H*.715:H*.54,x=p?W/2:W*(n?.805:.184)
 scope(()=>{
  const c=n?'#ace0e3':gold
  glow(x,y,134,'#071419c0')
  text(n?'林 宁':'许 舟',x,y,42,cream)
  line(x-64,y+33,x+64,y+33,c,.77)
  text(n?'当年的值班员':'末期节目负责人',x,y+57,17,c,'Sans')
 },min(ease((t-a)/.49),ease((b-t)/.41)))
}
// A rain of anonymous messages, then the one allegation that sticks.
function rumor(){
 const u=t-21.06
 scope(()=>{
  const lines=['她自己关的？','整段节目都断了。','那晚是谁值班？','林宁把节目掐了？']
  lines.forEach((str,j)=>{
   const age=u-.35*j
   if(age<0)return
   const x=W*(p?.5:[.29,.67,.39,.5][j]), y=H*(p?.14:.16)+(j*41)-age*12
   scope(()=>{
    glow(x,y,109,'#001024df')
    text(str,x,y,j===3?33:23,j===3?cream:'#ebd8c4','Ink')
   },ease(age/.24)*(1-ease((u-2.43)/.35))*(j===3?1:.67))
  })
 })
}
function encounter(){
 if(t<16){
  storm(t-9.88);air()
  scope(()=>{
   text('今 晚   /   最 后 一 班',W/2,H*.23,16,gold,'Sans')
   text('22:00  断电',W/2,H*.23+51,41,cream,'Book')
  },ease((t-11.37)/.6)*(1-ease((t-15.25)/.54)))
  caption('雨顺着窗框渗进来。',10.1,12.45)
  caption('距离广播站停播，还有一小时。',12.48,15.86)
  tint(1-ease((t-9.88)/.5))
 }else if(t<28.05){
  if(t<17.69){
   const u=ease((t-16)/1.69)
   shot('reel',p?632+141*u:831+31*u,548-61*u,p?1.09-.075*u:1.134-.104*u,()=>{
    const q=performReel(new Stage(ctx),cast.reel,t)
    flares(q.center.x-13,q.center.y-340,174,.18+u*.25)
   })
  }else if(t>21.06&&t<23.95){
   hand();rumor()
  }else{
   const u=t-17.69
   closeActor(false,t<21.06?1.008+.013*u:(p?1.06:1.15)+.021*(t-23.95),853,428)
  }
  air();identity(false,18.94,21.06)
  caption('这是六年前最后一次排练的原带。',16.2,18.92)
  caption('留言板到现在还说，',19.03,21)
  caption(p?'那晚是林宁自己|把整段节目掐了。':'那晚是林宁自己把整段节目掐了。',21.13,23.91)
  caption('机器只剩一小时。',24.09,26)
  caption('我想用最后一期澄清。',26.12,27.99)
 }else if(t<37.65){
  const u=t-28.05
  if(t<29.83){
   // Sound bridge from the microphone key to the person who used it.
   consoleAction(1.73-u*.12,812,602,.35)
  }else{
   // Push through her intake of breath. Preserve a little room on the right
   // for the wrist during the first beat, then land on her eyes for 就一遍.
   const push=ease((t-35.18)/1.36)
   const z=1.004+.012*(t-29.83)+push*(p?.081:.391)
   const cx=p?key(t,29.83,920,30.8,867,33.17,887,34.7,852,35.95,854,36.54,844):841+12*sin(t*1.1)
   closeActor(true,z,cx,369)
  }
  air();identity(true,29.84,32.22)
  caption('我按话筒时，',28.31,29.82)
  caption('值班员还没碰直播键。',29.88,32)
  caption('发出去之前，',32.24,34)
  caption('让我先听一遍。',34.1,35.92)
  caption('就一遍。',36.14,37.49)
 }else if(t<41.72){
  const u=t-37.65
  transport(u)
  air()
  caption('最先听到的，究竟是录音还是传言？',38,41.4)
 }else if(t<45.46){
  const u=t-41.72
  shot('duo',836,451,(p?1.084:1.015)+.021*u,()=>{
   rain(685,1030,0,508,64,125)
   performPair(new Stage(ctx),cast.duo,t)
   flares(821,161,134,.49+.12*sin(t*4))
  },true)
  air()
  if(p)scope(()=>text('2 1 : 5 8    /    直 播 前',W/2,H*.147,16,gold,'Sans'),ease(u/.55))
  scope(()=>{
   text('你 是 最 后 一 班 实 习 值 班 员',W*.5,H*(p?.77:.815),16,gold,'Sans')
   text('这盘原带，你会播出去吗？',W*.5,H*(p?.837:.906),p?30:28,cream)
  },ease((u-.19)/.46)*(1-ease((u-3.3)/.44)))
 }else{
  closeActor(false,(p?1.145:1.32)+(t-45.46)*.026,854,384)
  air();caption('从哪儿开始？你定。',45.52,47.41)
 }
 for(const k of [16,17.69,21.06,23.95,28.05,29.83,37.65,41.72,45.46,47.65]){
  const d=t-k
  if(Math.abs(d)<.29)tint((k===47.65?1:.58)*(1-ease(Math.abs(d)/.27)))
 }
}
function title(){
 const u=t-47.65
 storm(4.35-u);air();tint(.56)
 const y=H*(p?.405:.415)
 scope(()=>{
  const chars='停播前一小时',d=p?62:75
  for(let j=0;j<6;j++){
   const k=ease((u-.105*j)/.79)
   scope(()=>text(chars[j],W/2+(j-2.5)*(d+10-9*k),y+14*(1-k),d,cream,'Book'),k)
  }
  const w=ease(u/1.27)*(p?175:212)
  line(W/2-w,y+62,W/2+w,y+62,'#e3b4809c')
  for(let i=-25;i<26;i++){
   const h=1+18*exp(-.006*i*i)*Math.abs(sin(1.1*i+u*2.2)*sin(.22*i-u))
   line(W/2+i*1.96,y+62-h,W/2+i*1.96,y+62+h,gold,1.07)
  }
  text('R E L A T E L A B',W/2,y+109,18,gold,'Mono')
 },ease(u/.67))
 tint(1-ease(u/.66)+ease((u-3.63)/.67))
}
function draw(i,scale){
 t=i/fps;vol=energy(t)
 ctx.resetTransform();ctx.scale(scale,scale);ctx.globalAlpha=1;box(0,0,W,H,night)
 if(t<6)hand()
 else if(t<9.88)ledger()
 else if(t<47.65)encounter()
 else title()
}
async function render(vertical,proof){
 p=vertical;W=p?540:960;H=p?960:540
 let name=p?'opening':'opening_wide'
 for(let n of ['studio','hall'])art[n]=await loadImage(path.join(raw,p?'':'bg_wide',n+'.jpg'))
 for(let n of ['storm','deck'])art[n]=await loadImage(path.join(__dirname,'frames',n+'.png'))
 if(!cast.xu){
  for(const n of [false,true])cast[n?'ning':'xu']=await loadLead(n)
  cast.reel=await loadReel()
  cast.duo=await loadPair()
  cast.switch=await loadConsole()
  for(const entry of Object.values(cast))art[entry.name]=entry.back.img
 }
 const s=proof?.5:2, canvas=createCanvas(W*s,H*s);ctx=canvas.getContext('2d')
 if(proof){
  const cols=p?4:2, sheet=createCanvas(W*s*cols,H*s*8/cols)
  ;[3.46,16.45,17.44,19.34,30.01,31.45,43.6,46.84].forEach((v,k)=>{
   draw(Math.round(v*fps),s);sheet.getContext('2d').drawImage(canvas,W*s*(k%cols),H*s*Math.floor(k/cols))
  })
  fs.writeFileSync(path.join(out,name+'.png'),sheet.toBuffer('image/png'))
  return
 }
 let proc=spawn(ff,['-loglevel','error','-y','-f','rawvideo','-s',W*s+'x'+H*s,'-pix_fmt','rgba','-r',String(fps),'-i','pipe:0','-i',path.join(tmp,'mix.wav'),'-vf','scale=out_color_matrix=bt709:out_range=tv','-c:v','libx264','-threads','6','-crf','16','-preset','fast','-pix_fmt','yuv420p','-c:a','aac','-b:a','192k','-colorspace','bt709','-color_primaries','bt709','-color_trc','bt709','-movflags','+faststart',path.join(out,name+'.mp4')],{stdio:['pipe','ignore','inherit']})
 const done=once(proc,'close')
 for(let i=0;i<52*fps;i++){
  draw(i,s)
  if(!proc.stdin.write(Buffer.from(canvas.data())))await once(proc.stdin,'drain')
  if(i%(fps*5)===0)console.log(name,i/fps+' / 52 s')
 }
 proc.stdin.end()
 if((await done)[0]!==0)throw Error('encoder failed')
}
async function main(){
 const formats=process.argv.includes('--wide')?[false]:process.argv.includes('--portrait')?[true]:[false,true]
 for(let v of formats)await render(v,process.argv.includes('--proof'))
}
main().catch(e=>{console.error(e);process.exit(1)})
