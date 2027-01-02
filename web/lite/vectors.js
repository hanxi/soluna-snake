// Emscripten includes this file in both Canvas modules with --pre-js.
const shadows=["#34486d0c","#34486d16","#34486d1e"]
const noShadows=[]
const softShadows=[2,4,5,7,9,10,12,14].map(alpha=>"rgba(52,72,109,"+alpha/255+")")
let normals=new Float32Array(0)

// Fit a chord to no more than eight steps. Bound both center and radius
// error at each skipped point so the neck, meal and taper keep their shape.
function nextPoint(p,a,end,tolerance) {
  for (let n=Math.min(8,(end-a)/3);n>1;n>>=1) {
    const b=a+3*n
    const dx=(p[b]-p[a])/n,dy=(p[b+1]-p[a+1])/n,dr=(p[b+2]-p[a+2])/n
    let j=1
    for (;j<n;j++) {
      const k=a+3*j
      const error=Math.abs(p[k]-p[a]-dx*j)+Math.abs(p[k+1]-p[a+1]-dy*j)+Math.abs(p[k+2]-p[a+2]-dr*j)
      if (error>tolerance) break
    }
    if (j===n) return b
  }
  return a+3
}

// Sweep each layer along the centerline, splitting at gaps left by
// viewport culling or a wrapped map. Each run gets its own round caps.
function drawTrail(ctx,p,colors,stride=1,shade=shadows) {
  if (normals.length<p.length) normals=new Float32Array(p.length*2)
  let start=0
  while (start<p.length) {
    let end=start
    while (end+3<p.length && Math.abs(p[end+3]-p[end])<12 && Math.abs(p[end+4]-p[end+1])<12) end+=3
    let count=0
    const tolerance=shade===softShadows ? .1 : stride>1 ? .7 : .42
    for (let i=start;i<=end;i=nextPoint(p,i,end,tolerance)) {
      const a=Math.max(start,i-3),b=Math.min(end,i+3)
      const x=p[b]-p[a],y=p[b+1]-p[a+1]
      const length=Math.sqrt(x*x+y*y)||1
      normals[count++]=y/length
      normals[count++]=-x/length
      normals[count++]=i
    }
    const first=Math.atan2(normals[1],normals[0])
    const last=Math.atan2(normals[count-2],normals[count-3])
    // Fade the cast shadow outwards with the same contours. This avoids
    // hundreds of overlapping, scaled, translucent bitmaps on long snakes.
    for (let j=-shade.length;j<colors.length;j+=(j<0 ? 1 : stride)) {
      const t=j/(colors.length-1)
      const k=t*(.5+.5*t)
      const scale=j<0 ? .69-.615*j/shade.length : 1-.67*k
      const ox=j<0 ? -.215 : .26*k,oy=j<0 ? -.265 : .44*k
      ctx.fillStyle=j<0 ? shade[j+shade.length] : colors[j]
      ctx.beginPath()
      for (let n=0;n<count;n+=3) {
        const i=normals[n+2],r=p[i+2]
        ctx.lineTo(p[i]+r*(normals[n]*scale-ox),p[i+1]+r*(normals[n+1]*scale-oy))
      }
      const tail=p[end+2]
      ctx.arc(p[end]-ox*tail,p[end+1]-oy*tail,tail*scale,last,last+Math.PI)
      for (let n=count-6;n>=0;n-=3) {
        const i=normals[n+2],r=p[i+2]
        ctx.lineTo(p[i]-r*(normals[n]*scale+ox),p[i+1]-r*(normals[n+1]*scale+oy))
      }
      const head=p[start+2]
      ctx.arc(p[start]-ox*head,p[start+1]-oy*head,head*scale,first+Math.PI,first+2*Math.PI)
      ctx.fill()
    }
    start=end+3
  }
}

// The VG adapter paints directly into the context returned by begin.
function vectorCache(surface,skins) {
  return {
    begin:surface,
    skin(id,r,g,b) {
      const colors=skins[id] || (skins[id]=[])
      colors.push("rgb("+r+","+g+","+b+")")
    }
  }
}

Module["snakeVectors"]={drawTrail,vectorCache,shadows,noShadows,softShadows}
