// Low camera insert. The wrists share the reel's coordinate system. The steel
// spool and hub never deform. The cloth between cuff and elbow takes up the pull.
'use strict'
const {part,painting,place,blend,smooth,bell,xy}=require('./mesh.cjs')
const {xu}=require('./beats.cjs')
const body=`M628 0 L973 0 C1054 117 1257 116 1317 221
 Q1367 275 1381 397 Q1431 637 1439 730 L1456 831 L1446 941 H150
 Q144 877 155 767 Q175 563 212 392 C244 218 297 141 411 120 Q564 82 628 0Z`
const drum=`M485 512 C475 313 644 137 838 137 C1036 137 1194 295 1194 501
 C1194 711 1033 873 838 873 C640 873 485 704 485 512Z`
const left=`M349 533 L379 475 L418 341 Q420 329 430 323 Q431 298 446 294
 L490 261 Q519 218 533 223 L595 241 Q609 245 638 278
 Q658 303 627 304 L596 283 L540 272 L514 297 L554 286 Q567 283 577 295
 L621 327 L651 370 Q657 383 644 394 L635 394 L639 424
 Q642 439 621 440 Q616 459 600 453 L555 444 L503 453 Q493 541 455 559
 L443 587 L424 653 L352 600Z`
const right=`M1179 655 Q1196 575 1183 501 L1139 501 L1098 511
 Q1068 513 1077 488 Q1050 485 1067 461 L1079 433 Q1054 456 1054 434
 L1071 391 L1133 341 Q1151 334 1159 340 L1192 346 L1158 314 L1116 321
 L1076 346 Q1043 349 1058 324 L1089 295 Q1102 282 1124 276 L1162 264
 Q1179 260 1194 282 L1242 332 L1255 367 Q1278 382 1267 407
 L1287 495 L1315 538 L1317 615 L1265 669Z`
const sleeveL=`M119 941 Q-2 814 54 660 Q81 585 137 563
 L180 534 L263 548 L335 495 Q348 477 375 475
 L345 522 Q340 585 399 628 Q457 641 461 563
 C471 597 479 681 445 753 Q390 812 369 941Z`
const sleeveR=`M1291 941 Q1264 852 1218 802 Q1170 737 1209 584
 Q1193 666 1276 645 Q1344 544 1287 496
 Q1321 500 1351 551 L1420 575 Q1508 579 1551 638
 C1623 712 1621 857 1545 941Z`
async function loadReel(){
 const back=await painting('backplates/xu-coat'),key=await painting('backplates/xu-lift')
 return {name:'reel',back,body:part(back,body,4),drum:part(key,drum,1),
         left:part(key,left,.72),right:part(key,right,.72),
         sleeveL:part(key,sleeveL,2.8),sleeveR:part(key,sleeveR,2.8)}
}
function reelRig(t){
 const p=xu(t)
 const l=p.lift, lag=1-l
 const roll=p.reelAngle-.42*p.grip
 const metal=place(840,504,p.reelShift*1.17,lag*272+12+2*p.breath,roll, -5.4*lag,15.7*lag,.975+.024*l)
 const center=metal(840,504)
 function drum(x,y){
   const pt=metal(x,y)
   const flash=bell(x-665-428*l,y-232,134,88)
   pt.l=1+.107*flash-.038*lag
   return pt
 }
 function chest(x,y){
   const up=(11*p.breath+22*l)*smooth(81,360,y)*smooth(891,360,y)
   const d=Math.hypot(x-center.x,y-center.y-18)
   const contactShadow=.37*smooth(422,356,d)
   return xy(x+8.6*p.sway*smooth(22,260,y)*smooth(936,622,y),y-up,1-contactShadow)
 }
 function hand(x,y){
   const sign=x<840?1:-1
   const fingers=bell(x-(sign>0?610:1095),y-(sign>0?362:398),56,118)
   const thumb=bell(x-(sign>0?602:1104),y-(sign>0?270:308),61,29)
   const curl=p.grip-.5
   const point=metal(x+sign*curl*(4.7*fingers+6*thumb),y+8.8*curl*thumb-3.7*curl*fingers)
   point.l=1-.043*lag+.035*p.grip
   return point
 }
 function sleeve(x,y){
   const side=x<840?-1:1
   const a=side<0?116:1550,b=side<0?373:1290
   const near=smooth(0,1.04,.69*((x-a)/(b-a))+.54*((893-y)/299))
   const joint=hand(x,y)
   const elbow=xy(x-side*92*lag,y+223*lag)
   const pt=blend(elbow,joint,near)
   pt.l*=1+.028*l
   return pt
 }
 return {chest,drum,hand,sleeve,center}
}
function performReel(stage,art,t){
 const q=reelRig(t)
 stage.raster(art.body,q.chest,17)
 stage.raster(art.drum,q.drum,13)
 for(const hand of [art.left,art.right])stage.raster(hand,q.hand,7)
 for(const cuff of [art.sleeveL,art.sleeveR])stage.raster(cuff,q.sleeve,10)
 stage.finish()
 return q
}
module.exports={loadReel,performReel,reelRig}
