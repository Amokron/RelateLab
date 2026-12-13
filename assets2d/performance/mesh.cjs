// Software stage for the offline film only. No game dependency. 2D sheets are
// textured, jointed surfaces in camera space. Project each vertex once. The
// source painting is immutable, including the grain and reflected lighting.
'use strict'
const path = require('node:path')
const lib = require(require.resolve('@napi-rs/canvas', { paths: [path.resolve(__dirname,'../../verification/local/open2d'),__dirname] }))
const {createCanvas,Path2D,loadImage} = lib
const W=1672, H=941, rad=Math.PI/180
const {min,max,abs,floor,ceil,sin,cos,exp}=Math
const clamp=x=>min(1,max(0,x))
const lerp=(a,b,k)=>a+(b-a)*k
function smooth(a,b,x) { const f=clamp((x-a)/(b-a)); return f*f*(3-2*f) }
function bell(x,y,rx,ry) {x/=rx; y/=ry;return exp(-x*x-y*y)}
function fall(x,center,half){const u=(x-center)/half;return exp(-u*u)}
function xy(x,y,l=1){return {x,y,l}}
function blend(a,b,k){return xy(lerp(a.x,b.x,k),lerp(a.y,b.y,k),lerp(a.l,b.l,k))}
function place(x,y,dx,dy,roll=0,yaw=0,pitch=0,zoom=1) {
  // Pivot, z rotation in the picture plane and out-of-plane turns. Depth is
  // signed distance from the bone; the nose and the ears take different arcs.
  const a=cos(roll*rad)*zoom,b=sin(roll*rad)*zoom
  const v=cos(yaw*rad), w=sin(yaw*rad), u=cos(pitch*rad), h=sin(pitch*rad)
  return (px,py,z=0,l=1)=>{
    const X=(px-x)*v+z*w,Y=(py-y)*u+(z*v-(px-x)*w)*h
    return xy(x+dx+a*X-b*Y,y+dy+b*X+a*Y,l)
  }
}
async function painting(file){
  const img=await loadImage(path.resolve(__dirname,'..',file+'.png'))
  const cx=createCanvas(W,H).getContext('2d')
  cx.drawImage(img,0,0,W,H)
  return {pixels:cx.getImageData(0,0,W,H).data, width:W, height:H, img}
}
// Every drawable has explicit silhouette / seam paths. Evaluate occlusion at
// texture resolution, independently of the deformation tessellation.
function part(source, pathData, feather=0, edit=null){
  const path=new Path2D(pathData)
  const [left,top,right,bottom]=path.computeTightBounds()
  const x=max(0,floor(left)-6),y=max(0,floor(top)-6)
  const w=min(W,ceil(right)+6)-x,h=min(H,ceil(bottom)+6)-y
  if(!(w>0&&h>0))throw new Error('Empty silhouette')
  const c=createCanvas(w,h).getContext('2d')
  c.translate(-x,-y)
  c.fillStyle='white'
  if(feather>0)c.filter='blur('+feather+'px)'
  c.fill(path)
  const alpha=c.getImageData(0,0,w,h).data, mask=new Uint8Array(W*H)
  for(let j=0;j<h;j++)for(let i=0;i<w;i++){
    const dst=(j+y)*W+i+x
    const a=alpha[(j*w+i)*4+3]
    mask[dst]=edit?edit(x+i,y+j,a,source.pixels,4*dst):a
  }
  return {source,mask,x,y,w,h}
}
// Half-open scanline coverage. Adjacent triangles do not share any fragments.
// Interpolate UV and diffuse illumination, then sample the original pigment.
class Stage {
  constructor(context){
    this.ctx=context
    const m=context.getTransform()
    this.sx=m.a;this.sy=m.d;this.x=m.e;this.y=m.f
    this.w=context.canvas.width;this.h=context.canvas.height
    this.frame=context.getImageData(0,0,this.w,this.h)
    this.bytes=this.frame.data
  }
  finish(){
    this.ctx.save();this.ctx.resetTransform()
    this.ctx.putImageData(this.frame,0,0)
    this.ctx.restore()
  }
  raster(sheet,skin,step=12,region=null){
    const x0=region?region[0]:sheet.x, y0=region?region[1]:sheet.y
    const w=region?region[2]:sheet.w,h=region?region[3]:sheet.h
    const cols=ceil(w/step),rows=ceil(h/step)
    let previous=new Array(cols+1),row=new Array(cols+1)
    const bytes=sheet.source.pixels,mask=sheet.mask
    for(let j=0;j<=rows;j++){
      const y=y0+j*h/rows
      for(let i=0;i<=cols;i++){
        const x=x0+i*w/cols
        const world=skin(x,y)
        if(!Number.isFinite(world.x+world.y+world.l))throw new Error('Non-finite bone at '+x+','+y)
        const pt={x:world.x*this.sx+this.x-.5,y:world.y*this.sy+this.y-.5,
                  u:x-.5,v:y-.5,l:world.l}
        row[i]=pt
        if(j===0||i===0)continue
        const a=previous[i-1],b=previous[i],c=row[i-1]
        if(max(pt.x,c.x,b.x,a.x)<0||min(pt.x,c.x,b.x,a.x)>=this.w||
           max(pt.y,c.y,b.y,a.y)<0||min(pt.y,c.y,b.y,a.y)>=this.h)continue
        this.tri(a,b,c,bytes,mask);this.tri(c,b,pt,bytes,mask)
      }
      const t=previous;previous=row;row=t
    }
  }
  tri(a,b,c,bytes,mask){
    if(a.y>b.y){const t=a;a=b;b=t}
    if(b.y>c.y){const t=b;b=c;c=t}
    if(a.y>b.y){const t=a;a=b;b=t}
    const y0=max(0,ceil(a.y)), y1=min(this.h,ceil(c.y))
    if(y0>=y1)return
    const xAB=b.x-a.x,xAC=c.x-a.x,yAB=b.y-a.y,yAC=c.y-a.y
    const det=xAB*yAC-yAB*xAC
    if(abs(det)<1e-7)return
    const inv=1/det, gx=yAC*inv, gy=-xAC*inv, kx=-yAB*inv, ky=xAB*inv
    const uX=(b.u-a.u)*gx+(c.u-a.u)*kx,uY=(b.u-a.u)*gy+(c.u-a.u)*ky
    const vX=(b.v-a.v)*gx+(c.v-a.v)*kx,vY=(b.v-a.v)*gy+(c.v-a.v)*ky
    const lX=(b.l-a.l)*gx+(c.l-a.l)*kx,lY=(b.l-a.l)*gy+(c.l-a.l)*ky
    const base=xAC/yAC, left=yAB>0?xAB/yAB:0, right=c.y>b.y?(c.x-b.x)/(c.y-b.y):0
    const dest=this.bytes
    for(let y=y0;y<y1;y++){
      const dy=y-a.y
      const ax=a.x+base*dy, bx=y<b.y?a.x+left*dy:b.x+right*(y-b.y)
      const begin=max(0,ceil(min(ax,bx))),end=min(this.w,ceil(max(ax,bx)))
      const dx=begin-a.x
      let u=a.u+dx*uX+dy*uY,v=a.v+dx*vX+dy*vY,l=a.l+dx*lX+dy*lY
      let di=(y*this.w+begin)*4
      for(let x=begin;x<end;x++,di+=4,u+=uX,v+=vX,l+=lX){
        const fx=min(W-1.001,max(0,u)),fy=min(H-1.001,max(0,v))
        const ix=fx|0, iy=fy|0, i=iy*W+ix
        const U=fx-ix,V=fy-iy
        const a=(1-U)*(1-V),b=U*(1-V),c=(1-U)*V,d=U*V
        const alpha=(mask[i]*a+mask[i+1]*b+mask[i+W]*c+mask[i+W+1]*d)/255
        if(alpha<.002)continue
        const g=l*alpha,old=1-alpha,k=i*4,o=k+W*4
        dest[di]=(bytes[k]*a+bytes[k+4]*b+bytes[o]*c+bytes[o+4]*d)*g+dest[di]*old
        dest[di+1]=(bytes[k+1]*a+bytes[k+5]*b+bytes[o+1]*c+bytes[o+5]*d)*g+dest[di+1]*old
        dest[di+2]=(bytes[k+2]*a+bytes[k+6]*b+bytes[o+2]*c+bytes[o+6]*d)*g+dest[di+2]*old
        dest[di+3]=255
      }
    }
  }
}
module.exports={W,H,lib,rad,lerp,clamp,smooth,bell,fall,place,xy,blend,painting,part,Stage}
