// Surface coordinates of the two painted keys. Distances are in the original
// 1672x941 drawings, before the mandible, cheek, cranium or camera transform.
// Measurements are asymmetric on purpose. Eyelashes and lip rims do not mirror.
'use strict'
const {W,clamp,lerp,smooth}=require('./mesh.cjs')
const {max,min,abs}=Math
const XU = {
  eyes: [
    [800, 314, 803, [315,310,307,305,305,306,309,315,324], [315,320,323,325,326,325,324,322,324], [321,325,328,330,330,330,329,327,327]],
    [929, 318, 929, [327,318,312,309,309,310,313,318,319], [327,327,327,328,329,328,326,323,319], [328,328,330,332,334,334,332,328,323]]
  ],
  lips: [861,449,859,454,44,43,
    [448,449,448,447,448,449.7,448.5,448.5,450,451.5,450],
    [454,454,452,449,447,449,448,448,452,455,455],
    [454,455,457,459,460,460,460,460,459,456,455]]
}
const NING = {
  eyes: [
    [770,296,776,[299,294,289,286,285,286,289,294,304], [299,302,305,308,309,308,306,305,304], [303,307,310,312,312,311,308,306,306]],
    [902,288,902,[300,290,284,280,278,278,280,284,284], [300,300,300,300,300,299,296,290,284], [301,301,303,305,305,303,300,295,290]]
  ],
  lips: [846,415,842,422,44,41,
    [419,419,417,415,414,415,413,413.5,415,415,414.5],
    [423.5,423,419,416,413,413,413,415,419,421,421],
    [423.5,424,426,428,429,429,429,427,425,422,421]]
}
// Catmull-Rom through measured contours. No discontinuities at control points.
function curve(knots, f) {
  const N=knots.length-1, v=clamp((f+1)*.5)*N
  const i=min(N-1,v|0), k=v-i
  const a=knots[max(0,i-1)],b=knots[i],c=knots[i+1],d=knots[min(N,i+2)]
  return b+.5*k*((c-a)+k*((2*a-5*b+4*c-d)+k*(3*(b-c)-a+d)))
}
// Two material samples from the same point on the moving surface. Both eyes
// use a continuous upper eyelid with lashes, a lower rim and a sliding cornea.
function sample(data,x,y,ch) {
  const ix=x|0,iy=y|0,u=x-ix,v=y-iy,i=(iy*W+ix)*4+ch,j=i+W*4
  return (data[i]*(1-u)+data[i+4]*u)*(1-v)+(data[j]*(1-u)+data[j+4]*u)*v
}
function dye(frame,i,w,tex,x,y,aux,u,v,b,light=1) {
  if(w<=0)return
  for(let ch=0;ch<3;ch++){
    const a=sample(tex,x,y,ch)
    const value=b>0?lerp(a,sample(aux,u,v,ch),b):a
    frame[i+ch]=lerp(tex[i+ch],value*light,w)
  }
}
function eyelid(out,front,closed,info,p,index,n) {
  const [cx,cy,iris,upper,lower,shut]=info
  const glance=p.glance, blink=clamp(p.blink+max(0,glance)*.23*(1-p.blink)+p.squint*(1-p.blink))
  const dilate=max(0,p.brow)*.85
  const gazeX=min(6,max(-6,5*p.look)),gazeY=min(6,max(-5,5*glance))
  const dx=n?(index?-1:0):0
  const dy=n?2.6:2.5
  for(let x=cx-42;x<=cx+42;x++){
    const f=(x-cx)/32, edge=smooth(1.28,.91,abs(f))
    if(edge===0)continue
    const a=curve(upper,f), b=curve(lower,f), end=curve(shut,f)
    const h=max(0,b-a), k=1-min(1,f*f)
    const high=lerp(a-dilate*k,end-dy,blink)
    const low=lerp(b-.95*p.smile*k,end-dy,blink)
    const transition=smooth(.03,.9,blink)
    const xo=x+dx
    for(let y=cy-31;y<cy+33;y++){
      const i=(y*W+x)*4
      const fade=edge*smooth(30,17,cy-y)*smooth(31,20,y-cy)
      if(!fade)continue
      const r=y-high
      // Lid tissue, lash and sclera occlusion. Only the pupil moves inside
      // the aperture. The painted iris keeps its radius through a blink.
      const dyTop=a-high, dyEnd=end-high
      const ya=y+dyTop*smooth(cy-28,high-3,y)
      const yb=y+dyEnd*smooth(cy-28,high-5,y)
      const lowerA=y+(b-low)*smooth(cy+29,low,y)
      const eyeCenter=iris+gazeX
      const cornea=smooth(26,13,abs(x-eyeCenter))
      const xx=x-gazeX*cornea
      const yy=y-(gazeY+.36*blink)*cornea
      const topMask=smooth(-1.45,2.25,r)
      const botMask=smooth(-.8,1.9,y-low)*smooth(1,.67,blink)
      const sx=lerp(x,xx,topMask*(1-botMask))
      const sy=lerp(lerp(ya,min(max(yy,a+1),max(a+1,b-.7)),topMask),lowerA,botMask)
      const eyelash=n?6.1:4.1
      const shade=1-.10*topMask*(1-botMask)*blink
      const feather=smooth(eyelash,-.8,r)
      let m=transition*feather+(1-feather)*smooth(.73,.975,blink)
      if(h<1.3)m=transition
      const blendY=lerp(yb,end+min(21,r),smooth(-3,0,r))
      dye(out,i,fade,front,sx,sy,closed,xo,blendY,m,shade+.07*blink*m)
    }
  }
}
function lips(out,front,open,info,p,n){
  const [cx,cy,bx,by,w,w2,idle,up,down]=info
  const aperture=p.lips, round=p.round, spread=p.spread
  const half=w*(1+.084*spread-.19*round+.035*p.smile)
  const forward=(n?-.55:1.25)*round
  for(let x=cx-79;x<=cx+79;x++){
    const lateral=smooth(78,49,abs(x-cx))
    if(lateral<=0)continue
    const dx=x-cx
    const f=(dx-forward)/half
    const u=abs(f), edge=smooth(1.27,.88,u)
    const seam=curve(idle,f),rimA=curve(up,f),rimB=curve(down,f)
    const height=max(0,rimB-rimA), center=smooth(1.04,.34,u)
    const drift=(n?-.9:.7)*f*p.stress-3.9*p.smile*min(1,f*f)+1.4*p.worry*min(1,f*f)
    const shift=drift+1.8*round+.35*p.jaw
    const top=seam-.27*height*aperture+shift
    const base=top+height*aperture
    const colorAmount=smooth(.015,.66,aperture)*.83
    for(let y=cy-40;y<=cy+50;y++){
      const i=(y*W+x)*4
      const band=smooth(39,18,cy-y)*smooth(49,25,y-cy)
      const weight=band*lateral
      if(!weight)continue
      const X=lerp(x,cx+f*w,band*lateral)
      const U=bx+f*w2
      const t=y-top, b=y-base
      let Y,V,m=colorAmount
      if(t<=0){
        Y=y+(seam-top)*smooth(cy-39,top-9,y)
        V=rimA+t*lerp(1,.85,round)
      }else if(b>=0){
        Y=y+(seam-base)*smooth(cy+46,base+10,y)
        V=rimB+b*lerp(1,.89,round)
      }else{
        // Keep the upper incisors still against the maxilla. The lower lip
        // occludes them on rounded sounds. The tongue travels with the jaw.
        const fraction=t/max(.01,base-top)
        Y=seam
        const teeth=lerp(1,.27,round)*smooth(.06,.49,aperture)
        V=lerp(rimA,rimB,fraction)
        V+=min(height*.34,3.2)*(1-teeth)*center*(1-fraction)
        m=lerp(colorAmount,1,smooth(0,1.3,min(t,-b)))
      }
      m*=edge*smooth(39,24,abs(V-by))
      // In the shade of the lips, enamel reflects much less light than skin.
      const occlusion=smooth(-.6,1,min(t,-b))*smooth(0,1.7,base-top)*edge
      const shade=1-.048*round*center-occlusion*(.49*(1-smooth(.17,.66,aperture))+.17*round+.19*smooth(.37,.81,(y-top)/max(.1,base-top)))
      dye(out,i,weight,front,X,Y,open,U,V,m,shade)
    }
  }
}
class Expression {
  constructor(front,second,n){
    this.n=n
    this.rest=front.pixels;this.second=second.pixels
    this.surface={pixels:front.pixels.slice(),width:W,height:front.height}
    this.data=n?NING:XU
  }
  frame(p){
    const out=this.surface.pixels
    for(let i=0;i<2;i++){
      eyelid(out,this.rest,this.second,this.data.eyes[i],p,i,this.n)
    }
    lips(out,this.rest,this.second,this.data.lips,p,this.n)
  }
}
module.exports={Expression,curve}
