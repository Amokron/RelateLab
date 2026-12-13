'use strict'
const {painting,part,place,blend,xy,smooth,bell,fall}=require('./mesh.cjs')
const {key}=require('./beats.cjs')
const {min,sin}=Math
const handPath=`M1672 0 L1619 0 Q1580 24 1529 37 Q1476 42 1453 92 Q1372 115 1379 178
 Q1311 207 1218 218 Q1178 215 1154 246 L1116 303 Q1096 301 1061 331
 L1020 356 Q1005 365 988 392 L937 452 Q919 459 893 504
 Q852 535 841 557 Q848 587 899 567 Q937 551 976 504
 Q998 494 1060 442 Q1090 434 1119 414 L1105 445 Q1097 466 1123 486
 L1174 523 Q1164 557 1190 563 Q1209 568 1246 535 L1273 542
 L1309 552 Q1329 544 1312 507 Q1334 508 1367 498 Q1375 491 1360 469
 L1336 455 Q1380 432 1430 406 Q1469 379 1491 356 L1539 406 Q1564 419 1583 404
 L1672 349 Z`
const keyBed='M655 550 L975 538 L966 705 L668 722 Z'
async function loadConsole(){
 const back=await painting('backplates/switch'),start=await painting('frames/switch')
 return {name:'switch',back,hand:part(start,handPath,.74),cap:part(back,keyBed,1.3)}
}
function handBones(t){
 const first=t<6, recall=t<24&&!first
 const u=first?t:recall?t-21.06:t-28.05
 // A hesitation on "等一下", a strike, a later recollection and a release.
 // The key cannot travel until the pad lands on its top surface.
 const hit=first?3.37:recall?1.94:.73, r=u/hit
 const press=smooth(hit,hit+.104,u)*(first?1:smooth(hit+.72,hit+.61,u))
 const approach=key(r,0,0,.46,.65,.68,.76,.79,.71,1,1,1+.73/hit,1,1+1.5/hit,.28)
 const float=1-approach
 const wobble=1.7*sin(5.4*t)*float
 const grip=fall(u,hit,.32)
 const targetX=814+float*(first?93:68)+wobble
 const targetY=609-119*float+press*11.5+min(wobble,0)
 const root=place(1410,211,-70+103*float,14-65*float+6*press,-2.54+8.6*float+grip*.63)
 const knuckle=root(867,575)
 const dx=targetX-knuckle.x, dy=targetY-knuckle.y
 function bone(x,y){
   // The index flexes about two joints. Diffuse the flex into the palm
   // but keep the other fingers partly curled as the hand comes down.
   const distal=smooth(1085,889,x)
   const flex=smooth(1179,921,x)
   const pad=bell(x-871,y-569,40,33)
   const proximal=bell(x-1054,y-391,63,66)
   const curl=bell(x-1260,y-496,129,86)
   const contact=.64*flex+.36*distal
   const point=root(x,y)
   point.x+=contact*dx+8.8*curl*(float-.33)+2.1*press*pad
   point.y+=contact*dy+9.1*float*proximal+curl*(-18*float+9*grip)-press*pad*1.9
   point.l=1+pad*(.23*approach+.37*press)+.026*grip*proximal
   const fix=Math.max(smooth(1508,1668,x),smooth(162,4,y)*smooth(1173,1411,x))
   return blend(point,xy(x,y),fix)
 }
 function cap(x,y){
   const top=smooth(555,585,y)*smooth(685,640,y)*smooth(668,726,x)*smooth(949,920,x)
   return xy(x,y+11.5*press*top,1+top*.27*press)
 }
 return {bone,cap,approach,press,targetX,targetY}
}
function performConsole(stage,art,t){
 const a=handBones(t)
 if(a.press>0)stage.raster(art.cap,a.cap,4)
 stage.finish()
 const c=stage.ctx
 c.save()
 c.translate(a.targetX+14,616+a.press*10)
 c.rotate(-.12)
 c.scale(1,.39)
 const g=c.createRadialGradient(0,0,0,0,0,104)
 g.addColorStop(0,'rgba(52,17,7,'+(.47*a.approach)+')')
 g.addColorStop(1,'rgba(31,15,5,0)')
 c.fillStyle=g;c.fillRect(-107,-107,214,214)
 c.restore()
 stage.frame=c.getImageData(0,0,stage.w,stage.h)
 stage.bytes=stage.frame.data
 stage.raster(art.hand,a.bone,8)
 stage.finish()
 return a
}
module.exports={loadConsole,performConsole,handBones}
