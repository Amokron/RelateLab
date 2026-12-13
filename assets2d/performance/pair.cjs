// Countershot. Both elbows stay on the desk, with the camera moving independently
// of the smaller rib-cage, clavicle, neck, eye and hair motions.
'use strict'
const {W,painting,part,place,blend,lerp,smooth,bell,fall}=require('./mesh.cjs')
const {key,blink}=require('./beats.cjs')
const {sin,abs}=Math
const xu=`M0 479 C29 452 83 394 128 376 Q167 369 208 339 Q222 329 243 342 L263 350
 L284 330 Q292 324 309 333 Q285 302 284 282 L273 258 L277 245 L267 229 Q276 200 306 173
 Q306 136 371 131 C411 108 441 97 467 84 Q506 75 537 92 L574 96 Q600 99 612 122
 Q635 127 636 150 Q673 175 670 206 Q680 232 661 255 L632 285
 L628 308 Q638 291 643 305 Q643 322 630 345 L624 333 L638 363 Q643 378 622 379
 L617 382 L617 398 L612 404 L606 409 L608 414 L604 426 Q595 431 594 444
 Q592 480 552 468 Q522 456 499 453 Q485 454 472 485
 Q493 509 497 568 Q517 587 526 627 Q568 638 590 670 L603 754 Q602 780 591 792
 L550 800 L501 825 L475 851 L353 860 L301 820 L125 807 L0 792Z`
const ning=`M1672 612 Q1589 498 1506 453 L1433 413
 Q1485 384 1459 340 Q1450 254 1384 201 Q1336 142 1275 151 Q1222 139 1182 164
 Q1097 190 1070 276 Q1055 296 1056 331 L1049 365 Q1059 398 1071 409
 Q1070 438 1101 455 L1129 481 Q1152 499 1178 488 L1185 497 L1210 477
 Q1224 481 1238 498 L1216 511 Q1205 524 1196 557 Q1173 578 1184 616
 Q1188 630 1157 644 L1141 677 Q1135 704 1108 727 L1106 775 L1156 840
 Q1258 866 1322 865 Q1550 872 1672 868Z`
const frontMask=`M0 775 L85 775 L86 796 Q209 774 303 804 Q348 814 345 863 L444 879
 L523 795 Q612 784 707 797 Q793 776 899 790 L932 755 Q959 715 1024 747
 Q1062 744 1082 755 Q1223 755 1179 851 L1388 887 H1672 V941 H0Z`
async function loadPair(){
  const back=await painting('backplates/duo')
  const front=await painting('frames/duo'), shut=await painting('backplates/duo-under')
  const pigment={pixels:front.pixels.slice()}
  return {name:'duo',back,front,shut,pigment,xu:part(pigment,xu,1.06),ning:part(pigment,ning,.91),
          desk:part(front,frontMask,1.8)}
}
function profile(n,t){
  // The initial glance lands on the book. Xu looks up, Lin holds the pause,
  // then looks back. Different preparation, settling times and points of focus.
  const t0=n?42.98:42.1, u=t-t0
  const down=key(u,-1.8,.93,-.26,1,.53,-.08,.83,0,1.37,.05,1.66,.015,2.1,.11)
  const breathe=sin(t*1.87+(n?.4:2.53))
  const settle=fall(t,n?44.51:44.1,.21)
  const lean=key(u,-1.2,-.72,-.22,-.62,.59,.48,.94,.32,1.51,.45,2.7,.09)
  const angle=(n?-1:1)*(6.59*down-.69*lean+1.67*settle+.43*breathe)
  const sx=n?1339:381, sy=n?475:441
  const x=n?1271:434, y=n?368:338
  const sign=n?-1:1
  const rib=place(sx,712,sign*(15*lean-7*down),-4.5*breathe,sign*(2.25*lean+.24*breathe))
  const seat=rib(sx,sy)
  const neck=place(x,y,seat.x-sx+sign*(8*lean-8*down),seat.y-sy+3*down+1.8*settle,angle,.92*sign*down,-1.42*down)
  const lens=blink(t,t0-.02,n?44.81:44.4)
  const glance=key(u,-.69,.89,-.19,.93,.09,0)
  const trail=fall(u,.25,.26)
  const pose=(px,py)=>{
    const weight=smooth(n?861:795,n?480:435,py)
    const shoulder=bell(px-sx,py-sy,225,172)
    const clothing=rib(px,py,0,1+.019*shoulder*breathe)
    const body=blend({x:px,y:py,l:1},clothing,weight)
    const jaw=smooth(-63,79,sign*(px-x))
    const skull=smooth(n?612:558,n?384:350,py)
    const lower=smooth(n?618:579,n?500:478,py)
    const facial=bell(px-x,py-y,171,161)
    const hair=(n?smooth(1315,1453,px):smooth(414,285,px))*smooth(y-130,y+58,py)
    const lid=bell(px-(n?1146:590),py-(n?320:295),29,24)
    const brow=bell(px-(n?1149:598),py-(n?303:283),40,16)
    const local=neck(px+sign*trail*hair*4.1,
      py+(1.56*lens+.68*glance)*lid-(1.63*trail-1.21*down)*brow+1.3*hair*trail,98*facial,
      1+.03*lean*facial-.024*down*facial)
    // Skull must be rigid behind the temple too.
    const crown=smooth(n?434:363,n?336:285,py)
    return blend(body,local,Math.max(crown,lerp(skull,lower,jaw)))
  }
  return {pose,lens,glance}
}
function eye(pair,n,face){
  const cx=n?1154:584,cy=n?335:307
  const dst=pair.pigment.pixels, a=pair.front.pixels, b=pair.shut.pixels
  const t=face.lens+.24*face.glance*(1-face.lens)
  for(let x=cx-28;x<=cx+28;x++){
    const f=smooth(27,15,abs(x-cx))
    for(let y=cy-21;y<=cy+24;y++){
      const w=f*smooth(22,14,abs(y-cy))
      const i=(y*W+x)*4
      const y1=y-(5*face.glance+6*t)*w
      const y2=y+(1-t)*3*w
      const i1=Math.floor(y1),i2=Math.floor(y2)
      const top=(i1*W+x)*4,bottom=(i2*W+x)*4
      const k=smooth(.07,.99,t)
      for(let j=0;j<3;j++){
        const upper=lerp(a[top+j],a[top+4*W+j],y1-i1)
        const lower=lerp(b[bottom+j],b[bottom+4*W+j],y2-i2)
        dst[i+j]=lerp(a[i+j],lerp(upper,lower,k),w)
      }
    }
  }
}
function performPair(stage,pair,t){
  for(const n of [false,true]){
    const q=profile(n,t)
    eye(pair,n,q)
    stage.raster(n?pair.ning:pair.xu,q.pose,7)
  }
  stage.raster(pair.desk,(x,y)=>({x,y,l:1}),48)
  stage.finish()
}
module.exports={loadPair,performPair,profile}
