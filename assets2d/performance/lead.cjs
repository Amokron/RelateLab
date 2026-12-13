// Front shots. Articulated body, a projected cranial surface, painted underdrawings,
// two arm chains and contact constraints. Inputs are the original ink & gouache keys.
'use strict'
const {W,lerp,smooth,bell,place,blend,painting,part}=require('./mesh.cjs')
const {Expression}=require('./face.cjs')
const beats=require('./beats.cjs')
const {max,min,abs}=Math

// Silhouettes follow the actual paint contours, including the asymmetry of both
// jaws. Never clip the plate containing the other hand into a moving sleeve.
const headX=`M638 319 Q626 312 616 303 L606 290 Q581 281 593 231
 Q571 223 586 188 Q582 218 589 206 Q584 182 632 149 Q622 149 589 175
 Q612 122 622 130 Q619 99 651 94 Q605 109 615 132 Q605 106 633 95
 Q641 84 670 82 Q690 74 705 53 Q688 70 675 71 Q716 46 759 36
 Q774 28 813 27 Q812 23 781 22 Q820 12 851 25 Q878 23 899 43
 Q913 42 928 65 Q967 62 977 111 C1000 133 1036 151 1037 212
 Q1047 226 1059 229 L1035 224 C1048 255 1031 289 1012 309
 Q1009 301 1012 291 Q1006 310 994 323 L994 333 L986 343 Q982 381 968 393
 Q965 408 953 410 Q947 447 923 477 Q909 497 892 520
 Q881 534 839 530 Q815 527 778 498 Q747 479 728 456 Q719 449 707 399
 Q692 413 670 398 Q648 387 640 358 Q635 343 638 319Z`
const headN=`M614 237 L620 203 L609 201 L621 169 L627 169
 C663 84 762 28 825 33 Q934 32 998 146 L1007 148 L1024 183 L1017 187
 L1026 211 L1041 217 L1042 248 L1058 265 C1070 296 1053 399 1012 407
 L1005 433 L993 432 L994 416 Q965 466 930 476 L916 480 Q916 462 925 440
 C883 479 876 488 846 489 C818 490 797 471 762 443 L760 474
 Q715 479 735 512 Q694 507 663 450 L675 482 Q658 454 649 424
 Q634 415 624 414 Q595 395 589 305 L589 289 L605 277 L601 246Z`
const jacket=`M702 356 L890 400 L911 466 Q937 474 961 510
 Q978 531 1005 544 C1114 595 1225 600 1264 652 Q1311 704 1345 872 L1357 941
 H222 Q242 797 305 682 C340 612 496 580 586 531 Q639 495 677 448 L694 441Z`
const sweater=`M751 392 L920 414 L918 493 Q932 496 942 535
 C1013 583 1124 599 1166 647 Q1200 694 1244 941 L397 941
 C443 681 449 640 525 608 Q548 598 604 584 L686 541 L696 536
 L735 477 L752 463Z`
const reel=`M451 941 L519 908 L558 894 L594 792 L611 779 L640 757
 L674 723 Q680 718 689 721 L734 735
 C781 681 867 647 957 647 C1068 647 1148 706 1190 779 L1222 769 Q1235 767 1242 781 L1259 809
 Q1278 826 1275 846 Q1303 863 1283 899 L1289 915 L1323 941 Z`
// Far digit peeks out from behind the others, as in the contact key.
const farDigit=`M1117 242 L1141 255 L1166 263 L1197 296 Q1200 301 1196 326 L1180 324 L1178 304 L1151 281 Q1108 273 1117 242Z`
const thumb=`M1085 451 L1095 418 L1101 393 Q1111 354 1126 358 Q1139 357 1122 396 L1120 411 L1101 447Z`
const armEar=`M1117 242 L1141 255 L1166 263 L1197 296 Q1203 301 1195 341
 Q1190 363 1198 384 C1188 413 1154 469 1160 502 L1167 531
 Q1192 531 1193 553 L1208 614 Q1266 637 1236 729 L1231 769
 Q1270 815 1260 856 L1272 941 H1040 L1024 867 L1070 711 L1087 639
 L1085 570 Q1085 559 1105 547 L1094 501 Q1071 465 1094 430
 Q1116 419 1131 401 L1138 377 L1132 343 L1114 335
 Q1086 347 1088 327 Q1102 324 1115 316 L1149 326 L1164 367
 Q1155 333 1159 320 L1135 302 L1108 301 Q1091 299 1095 281
 L1140 281 L1178 304 L1151 281 Q1108 273 1117 242Z`
const armCord=`M580 941 L628 918 L660 891 Q676 877 695 877 L749 825 L765 830
 L776 813 Q793 779 813 754 L826 722 L862 705 L897 687
 Q907 679 923 694 L940 707 L947 737 L938 751 L941 764 L936 777 L937 797
 Q936 816 924 823 L893 829 Q859 859 822 878 L811 894 L755 941Z`
function readyFace(n,source,under) {
  // Second key shows the metal earpiece and shirt usually hidden by the hand.
  // No second copy of the hairline, nose or eyes enters the frame.
  const face=new Expression(source,under,n)
  if(n){
    for(let y=210;y<438;y++)for(let x=971;x<1070;x++){
      const w=smooth(973,1001,x)*smooth(210,250,y)
      const j=(y*W+x)*4
      for(let c=0;c<3;c++)face.surface.pixels[j+c]=lerp(source.pixels[j+c],under.pixels[j+c],w)
    }
  }
  return face
}
async function loadLead(n){
  const name=n?'ning':'xu'
  const front=await painting('frames/'+name)
  const back=await painting('backplates/'+name)
  const under=await painting('backplates/'+name+'-under')
  const lift=n?await painting('backplates/ning-lift'):null
  const expression=readyFace(n,front,under)
  return {
    name,n,back,expression,
    face:part(expression.surface,n?headN:headX,.74),
    torso:part(under,n?sweater:jacket,1.35),
    reel:n?null:part(front,reel,.58),
    touch:n?part(lift,armEar,.69):null,
    farDigit:n?part(lift,farDigit,.65):null,
    thumb:n?part(lift,thumb,.86):null,
    tug:n?part(front,armCord,1.5):null
  }
}
function rig(n,p){
  const cx=n?831:822,cy=n?285:310
  const cheekX=n?844:863
  const lift=n?p.touch:p.lift
  const dx=24*p.sway,dy=-4.1*p.breath-5*p.lean-3.3*lift
  const root=place(cx,742,dx*.56,dy*.59,1.93*p.sway+(n?-.49:.33)*lift,
                   p.sway*4.2,-.87*p.lean,1+.022*p.lean)
  const clav=root(cx,533,107)
  const neckX=clav.x-cx,neckY=clav.y-533
  const tilt=p.roll+.16*p.breath+.33*p.sway
  const pitch=p.pitch+1.22*p.stress
  const head=place(cx,cy,neckX-.84*p.yaw+3.3*p.sway,neckY+1.62*pitch+1.59*p.stress+.77*p.breath,tilt,p.yaw,pitch,
    1+.028*p.lean-.003*abs(p.roll))
  function skull(x,y){
    const a=x-cheekX,b=y-cy
    const bone=bell(a,b+2,169,229)
    const nose=bell(a-(n?-1:9),b-55,31,56)
    const muzzle=bell(a,b-126,67,45)
    const depth=159*bone+35*nose+29*muzzle-4
    // Project the nasion, orbits and lower orbital ridge together; glasses
    // sit in a shallower, rigid plane than the moving eyelids.
    const plane=n?0:bell(a,b-12,138,52)
    const z=lerp(depth,171,.68*plane)
    const jaw=smooth(n?345:375,n?483:527,y)*smooth(144,54,abs(a))
    const eyeLine=cy+(n?8:6)
    const cheek=bell(abs(a)-80,y-eyeLine-47,59,44)
    const mouthRing=bell(a,y-(n?417:450),77,38)
    const browY=n?254:284
    const brow=bell(abs(a)-65,y-browY,54,19)
    const near=bell(abs(a)-30,y-browY,26,22)
    // A hinge under the ear rotates the mandible, moving its silhouette and
    // transmitting tension into the corners, throat and cheeks.
    let X=x+(n?-.7:-2.4)*p.jaw*jaw
    let Y=y+(n?8.75:10.2)*p.jaw*jaw+1.28*p.stress*mouthRing
    X+=a*.015*cheek*(p.smile+.4*p.lips-p.round)
    Y+=cheek*(-3.4*p.smile-1.52*p.squint+1.26*p.jaw-.66*p.blink)
    Y+=brow*(-7.5*p.brow+1.83*p.blink-.92*p.stress)-5.3*p.worry*near
    X-=.03*a*p.worry*near
    const end= smooth(110,210,abs(x-cx))*smooth(cy-132,cy+132,y)
    const tuft=smooth(182,24,y)*smooth(5,135,abs(x-cx))
    X+=p.follow*(end*(n?3.52:1.46)-2.47*tuft)
    Y+=p.follow*tuft*.83
    const l=1+.036*p.yaw/6*min(1,max(-1,a/170))-.013*pitch/5*bone+
      .015*p.breath*tuft+.022*cheek*p.smile-.035*jaw*p.jaw
    return head(X,Y,z,l)
  }
  function torso(x,y){
    const side=(x-cx)/(n?385:570)
    const left=bell(x-(n?547:384),y-(n?633:672),182,161)
    const right=bell(x-(n?1092:1230),y-(n?644:667),171,170)
    const clavicle=(n?right*.98+left*.23:left+.73*right)
    const ribs=bell(x-cx,y-646,289,275)
    const anchor=smooth(940,771,y)
    const bend=(n?11:17)*lift*clavicle
    const X=x+(5.56*p.breath*ribs+7*lift*clavicle)*side
    const Y=y-4.29*p.breath*(left+right+.89*ribs)-bend
    const cloth=root(X,Y,112*ribs+15*(right+left),1+.013*p.breath*ribs+.025*lift*clavicle)
    // Keep the bottom of the figure anchored beyond the camera gate.
    cloth.y=lerp(y,cloth.y,anchor)
    cloth.x=lerp(x,cloth.x,.38+.62*anchor)
    const link=smooth(n?604:643,n?460:507,y)*smooth(n?143:174,n?86:108,abs(x-cx))
    if(link>0){
      const cranium=skull(x,y)
      const throat=bell(x-cx,y-(n?512:555),47,39)
      // The second key was drawn with an open mouth. Hide its lower
      // contour under the original mandibular silhouette at every aperture.
      cranium.y+=2.3*p.stress*throat-(n?10.9:7.4)*bell(x-(n?841:837),y-(n?482:524),139,75)
      cranium.l-=.066*p.jaw*throat
      return blend(cloth,cranium,link)
    }
    return cloth
  }
  return {skull,torso,head,root,dx,dy}
}

// The metal spool is a single rigid object. Both wrists inherit its transform.
// The fingertips tighten in small arcs instead of moving the circular rim.
function loadReel(p,r){
  const lift=p.lift
  const prop=place(949,918, r.dx*.54+p.reelShift,154*(1-lift)+25+1.79*p.breath,
    p.reelAngle,.8*p.sway,-2.1*lift,1+.028*lift)
  return (x,y)=>{
    const left=bell(x-715,y-809,81,96),right=bell(x-1209,y-878,85,82)
    const skin=left+right
    const weight=(p.grip-.48)
    const wrist=bell(x-545,y-941,102,41)
    const grab=1.49*weight
    const X=x+(left-right)*grab+1.7*p.breath*wrist
    const Y=y+(left+right)*grab+2.1*weight*left-.57*weight*right
    return prop(X,Y,skin*5,1+(.025*weight-.008*p.breath)*skin+.025*p.sway)
  }
}
function holdPhone(p,r){
  const contact=r.skull(1021,339)
  const release=1-p.touch
  // The thumb passes behind the right cup. The other fingers approach from
  // the audience side. Their tips settle separately, then flex on the rim.
  const finger=place(1105,332,contact.x-1105+release*83,contact.y-332+release*158,
    .74*p.roll-9*release+1.6*(p.grip-.48),.48*p.yaw, .34*p.pitch,1+.025*p.lean)
  const joint=finger(1137,541)
  const sleeve=place(1137,541,joint.x-1137,joint.y-541,2.54+3.6*release-1.5*p.grip)
  return (x,y)=>{
    const elbow=smooth(632,963,y)
    const bend=smooth(417,558,y)
    const tip0=bell(x-1136,y-257,38,21),tip1=bell(x-1112,y-292,39,17)
    const tip2=bell(x-1104,y-331,34,24),pressure=p.grip-.42
    const thumb=bell(x-1118,y-374,24,27)
    const grip=4.2*tip0+4*tip1+2.8*tip2
    const X=x-grip*pressure+release*(tip0*7.5+tip1*4)-thumb*pressure*4
    const Y=y+pressure*(4*tip2+tip1*1.4-1.7*tip0)+release*(tip0*2.6-tip2*3.7)
    const pt=finger(X,Y,0,1-.052*pressure*(tip1+tip2)+.037*release)
    const arm=sleeve(x+1.61*pressure*bend,y,0,1-.022*p.sway+.022*p.breath)
    const cloth=r.torso(x,y)
    cloth.x+=20*release+4*p.grip-31
    cloth.y+=126*release
    return blend(blend(pt,arm,bend),cloth,elbow)
  }
}
function grasp(p,r){
  const a=r.torso(906,693)
  const hand=place(906,693,a.x-906+8.6*(p.grip-.5),a.y-693-36*(p.grip-.4)+9.3*(1-p.touch),
                  -6*(p.grip-.6)+.54*p.roll)
  return (x,y)=>{
    const curl=bell(x-930,y-773,40,59)
    const wrist=hand(x+2.3*p.grip*curl,y-1.94*p.grip*curl,0,1+.039*p.grip)
    const toe=smooth(826,939,y)*smooth(821,754,x)
    return blend(wrist,r.torso(x,y),toe)
  }
}
function cable(c,A,B,C,swing){
  c.save(); c.lineCap='round'
  for(const [w,color,offset] of [[11.8,'#0f1010',0],[8.8,'#1e2020',-.52],[2,'#383832',-3]]){
    c.beginPath()
    c.moveTo(A.x+offset,A.y)
    c.bezierCurveTo(A.x-18+offset+swing,A.y+89,B.x+27+offset+swing,B.y-83,B.x+offset,B.y)
    c.bezierCurveTo(B.x-32+offset,B.y+86,C.x+5+offset,C.y-56,C.x+offset,C.y)
    c.strokeStyle=color;c.lineWidth=w;c.stroke()
  }
  c.restore()
}
function perform(stage,actor,t,test={}){
  const {n,expression}=actor
  const p=Object.assign(n?beats.ning(t):beats.xu(t),test)
  const r=rig(n,p)
  expression.frame(p)
  const hand=n?holdPhone(p,r):null,grip=n?grasp(p,r):null
  stage.raster(actor.torso,r.torso,10)
  if(n){
    // Cord sits over wool, under both the cup and the gripping fingers.
    stage.finish()
    const a=r.skull(1001,426),b=grip(918,709),c=grip(854,1007)
    cable(stage.ctx,a,b,c,p.follow*5.8+3.73*p.breath)
    stage.frame=stage.ctx.getImageData(0,0,stage.w,stage.h)
    stage.bytes=stage.frame.data
  }
  if(n)stage.raster(actor.thumb,hand,4)
  stage.raster(actor.face,r.skull,4.5)
  if(n){
    stage.raster(actor.tug,grip,7)
    stage.raster(actor.farDigit,(x,y)=>{
      const k=smooth(1198,1131,x)*smooth(315,268,y)
      const tip=hand(x+k*(14-2*p.grip),y-k*(13+3*(1-p.touch)))
      tip.l*=.81
      return tip
    },5)
    stage.raster(actor.touch,hand,5)
  }else{
    stage.raster(actor.reel,loadReel(p,r),7)
  }
  stage.finish()
  return p
}
module.exports={loadLead,perform,rig,holdPhone,grasp,loadReel}
