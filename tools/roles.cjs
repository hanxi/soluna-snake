// Original Pebble artwork, in logical pixels. Run with @resvg/resvg-js 2.6.2.
const {Resvg}=require("@resvg/resvg-js")
const {writeFileSync}=require("node:fs")
const pair=f=>[-1,1].map(f).join("")
const repeat=(n,f)=>Array.from({length:n},(_,i)=>f(i)).join("")
const path=(d,fill,stroke="none",width=1)=>`<path d="${d}" fill="${fill}" stroke="${stroke}" stroke-width="${width}"/>`
const circle=(x,y,r,fill,stroke="none",width=1)=>`<circle cx="${x}" cy="${y}" r="${r}" fill="${fill}" stroke="${stroke}" stroke-width="${width}"/>`
const group=(transform,body)=>`<g transform="${transform}">${body}</g>`
const line=(d,color="#415979",w=3)=>path(d,"none",color,w)
const gradient=(name,a,b)=>`<linearGradient id="${name}" x2=".24" y2="1"><stop stop-color="${a}"/><stop offset="1" stop-color="${b}"/></linearGradient>`
function sprite(name,size,body,dpi=3) {
  const svg=`<svg xmlns="http://www.w3.org/2000/svg" width="${size*dpi}" height="${size*dpi}" viewBox="${-size/2} ${-size/2} ${size} ${size}" stroke-linejoin="round" stroke-linecap="round">
  <defs>
    ${gradient("gold","#fff692","#ffa51f")}
    ${gradient("hot","#ffad48","#f44529")}
    ${gradient("mint","#99fff1","#13aaa8")}
    ${gradient("steel","#758bb1","#203a62")}
    ${gradient("ice","#ffffff","#98e2ff")}
    ${gradient("violet","#dfb2ff","#7546f5")}
    <radialGradient id="sea" cx=".32" cy=".23" r=".81"><stop stop-color="#a1eee9"/><stop offset=".35" stop-color="#62c5d2"/><stop offset=".85" stop-color="#3d8eaf"/><stop offset="1" stop-color="#285781"/></radialGradient>
    <radialGradient id="glass" cx=".35" cy=".25" r=".82"><stop stop-color="white" stop-opacity=".6"/><stop offset=".48" stop-color="#bbf7ff" stop-opacity=".1"/><stop offset="1" stop-color="#85b0dc" stop-opacity=".65"/></radialGradient>
  </defs>${body}</svg>`
  writeFileSync("art/"+name+".png",new Resvg(svg).render().asPng())
}
const gold="url(#gold)",hot="url(#hot)",mint="url(#mint)",steel="url(#steel)",ice="url(#ice)",violet="url(#violet)"
const star=path("M0 -10 Q1 -1 9 0 Q1 1 0 10 Q-1 1 -9 0 Q-1 -1 0 -10","#fff")
const snake=line("M-6 -10 H6 A5 5 0 0 1 6 0 H-5 A5 5 0 0 0 -5 10 H7","#bc6915",5)+circle(-8,-10,4.7,"#bc6915")+circle(-9.5,-11,1.35,"white")
sprite("coin",56,circle(0,2,24,"#d58521","#b77022",1.4)+circle(0,-1,24,gold,"#f89d2a",1.5)+
  circle(0,-1,19.7,"#d3861e","#fff4a1",1.3)+circle(0,.6,18.9,gold)+group("translate(0 1.6)",snake.replaceAll("#bc6915","#fff595"))+snake+
  group("translate(16 -17) scale(.63)",star)+line("M-21 3 A21 21 0 0 1 -13 -17","#fffce7",2))
sprite("spark",28,star.replace("#fff","#ffad41"))
sprite("plus",60,circle(0,1.5,26,"#d95f30")+circle(0,-1,26,hot)+line("M0 -12 V10 M-11 -1 H11","white",5))
sprite("chev",56,line("M-5 -12 L7 0 -5 12","#405979",5))
sprite("book",56,path("M-21 -15 Q-9 -19 0 -13 Q10 -19 21 -15 V15 Q10 11 0 17 Q-9 11 -21 15Z",mint,"#227c91",2.5)+line("M0 -12 V16 M-15 -6 L-7 -4 M-15 1 L-7 3 M7 -4 L15 -6 M7 3 L15 1","white",2.5))
sprite("cup",56,line("M-11 -12 H-21 Q-22 1 -11 3 M11 -12 H21 Q22 1 11 3 M0 8 V15 M-9 17 H9","#d37a18",4)+path("M-14 -17 H14 V-6 C14 14 -14 14 -14 -6Z",gold,"#e39220",2.5)+group("translate(0 -5) scale(.8)",star))
sprite("padIcon",56,path("M-14 -13 Q-20 -11 -22 10 Q-20 21 -12 13 L-7 8 H7 L12 13 Q20 21 22 10 Q20 -11 14 -13Z",steel,"#475f81",2)+line("M-14 -3 H-4 M-9 -8 V2","white",3.5)+circle(7,-1,2.6,"#70e6d9")+circle(13,-6,2.6,"#ffc15c"))
sprite("vs",56,pair(side=>group("scale("+side+" 1)",path("M-22 11 L10 -19 L20 -20 L18 -10 L-13 19 Z","white","#de522b",2)+line("M-18 1 L-3 16","#ffd36d",5)+line("M-14 12 L-21 19","#ffecaa",5))))
sprite("classic",56,circle(0,0,19,"none","#1e9eab",3.4)+line("M-19 0 H19 M0 -19 C-13 -10 -13 10 0 19 C13 10 13 -10 0 -19","#1e9eab",3.4))
sprite("boost",56,path("M3 -23 L-17 3 H-3 L-8 22 L17 -6 H4 L11 -23Z",gold,"#de8523",2.5))
sprite("shield",72,path("M0 -31 Q10 -23 26 -22 V-6 Q26 17 0 31 Q-26 17 -26 -6 V-22 Q-10 -23 0 -31Z","#55dcd5","white",3)+line("M-11 -1 L-3 7 13 -10","white",6))
const snow=repeat(6,i=>group("rotate("+(60*i)+")",line("M0 0 V-19 M-5 -14 L0 -9 5 -14","#2c99cf",3)))
const fire=path("M-15 12 C-23 -4 -4 -9 -7 -23 C0 -21 7 -15 7 -7 L12 -12 C26 7 12 21 0 21 Q-11 21 -15 12Z",hot,"#dc4a27",2)+path("M-8 13 Q-10 4 1 -5 Q2 4 7 6 Q13 19 0 19 Q-6 19 -8 13",gold)
const bomb=line("M6 -9 L8 -16 Q10 -24 17 -17","#d27522",3)+path("M-1 -11 L2 -19 L13 -15 L10 -6Z",steel)+circle(-2,3,16,steel,"#21354f",2)+line("M-12 1 Q-11 -5 -5 -6","#adc8e7",3)+group("translate(17 -16) scale(.8)",star.replace("#fff","#ffab37"))
const portal=circle(0,0,18,violet,"#673dcc",2)+circle(0,0,12,"#293156")+group("rotate(-24)",`<ellipse rx="24" ry="6" fill="none" stroke="#d99bff" stroke-width="3"/>`)+group("translate(-12 -13) scale(.7)",star)
const crystal=path("M-21 -3 L-11 -15 H11 L21 -3 L0 19Z",ice,"#4fa2c2",2.4)+line("M-20 -3 H20 M0 17 L-8 -3 0 -14 8 -3 0 17","white",2)+group("translate(13 -13) scale(.76)",star)
const tire=x=>circle(x,11,6.2,"#324865")+circle(x,11,2.8,"#d3e8f0")
const truck=path("M-21 -13 H4 V8 H-21Z",gold,"#c78124",2)+path("M4 -7 H14 L21 0 V10 H4Z",hot,"#b54d2d",2)+path("M7 -4 H13 L17 1 H7Z","#bcf7ff")+line("M-14 -8 V2 M-6 -8 V2","#fff8b4",3)+tire(-12)+tire(12)
const symbols=[circle(0,0,19,mint)+snake.replaceAll("#bc6915","#fff"),truck,portal,fire,bomb,circle(0,0,21,ice,"#5ec5e8",2)+snow,crystal]
symbols.push(circle(0,0,20,"#96ed46","#257754",2.5)+path("M-17 4 Q0 23 18 -4 A18 18 0 0 1 -17 4","#4db641")+circle(-6,-8,5,"#efffc1")+circle(4,-12,2,"white"))
const straw=line("M-6 9 L5 -18 H19","#833464",9)+line("M-6 9 L5 -18 H19","#ff6991",6)+line("M0 -9 L5 -7 M10 -21 V-15","white",3)
symbols.push(straw+pair(i=>circle(i*8,5,10,violet,"#653baf",2))+circle(0,15,10,violet,"#653baf",2)+circle(-3,12,3,"white"))
sprite("mole",64,pair(i=>circle(i*18,-14,8,"#f3ad99","#674235",4))+
  circle(0,0,24,"#89583e","#503444",2)+circle(0,9,15,"#ffddb0")+
  pair(i=>circle(i*11,-5,5,"#281f33")+circle(i*11-1,-7,1.8,"white")+
    line("M"+(i*14)+" 6 l12 -4 M"+(i*14)+" 10 l12 3","#503444",2))+
  path("M-5 12 H5 V20 H-5Z","white","#503444",1.5)+line("M0 12 V20","#503444",1)+
  circle(0,5,8,"#ff8194","#843e54",2)+circle(-2,2,2,"white"))
symbols.push(path("M0 -23 L21 -15 Q22 12 0 24 Q-22 12 -21 -15Z",gold,"#a8611a",2)+
  path("M0 -17 L16 -11 Q16 8 0 18 Q-16 8 -16 -11Z",violet)+
  line("M0 0 C-15 -20 -15 17 0 0 C15 -20 15 17 0 0Z","white",3))
const jet=path("M0 -24 Q5 -24 6 -7 L23 5 V11 L5 6 L4 14 L10 19 V23 L0 20 L-10 23 V19 L-4 14 L-5 6 L-23 11 V5 L-6 -7 Q-5 -24 0 -24Z",ice,"#25559b",2)+path("M-3 -8 Q0 -17 3 -8 V-4 H-3Z",steel)+line("M0 11 V19","#ff703e",3)
symbols.push(jet)
symbols.forEach((body,i)=>sprite("power"+(i+1),56,body))
// Hats sit above the menu face. In a match the face looks to the right.
const hats=[
  path("M-24 1 V-4 A23 21 0 0 1 22 -4 V1Z",gold,"#c87b29",1.8)+line("M-3 -23 V-8 M6 -22 V-8","#fff5ad",4)+line("M-25 0 H26","#ed832c",5),
  group("translate(0 -6) scale(.85 .52)",portal),
  pair(side=>group("scale("+side+" 1)",path("M8 -1 Q21 -4 21 -23 Q34 -5 19 5 Z",gold,"#d05a27",1.6)))+path("M-8 -2 L0 -14 8 -2 0 1Z",hot),
  group("translate(0 -5) scale(.9)",bomb),
  group("rotate(10)",path("M-14 0 V-21 H14 V0Z",steel,"#253b58",1.8)+line("M-13 -6 H13","#fd7050",5)+line("M-21 0 H21","#2f476b",5)),
  group("translate(0 -6) scale(.68)",crystal)
]
hats.push(path("M-19 0 Q-13 -20 10 -29 L14 -19 L8 -21 L19 0Z",violet,"#543099",2)+line("M-23 1 Q0 -5 23 1","#543099",6)+line("M-15 -5 H15","#96ed46",4)+group("translate(2 -14) scale(.6)",star))
hats.push(group("translate(0 -5)",straw))
hats.push(path("M-19 1 L-24 -20 L-10 -11 L0 -26 L10 -11 L24 -20 L19 1 Q0 -4 -19 1Z",gold,"#a8611a",2)+
  circle(0,-11,5,violet,"white",1.5)+pair(i=>circle(i*24,-20,3,gold,"#a8611a",1)))
hats.push(group("translate(0 -6) scale(.92)",jet))
hats.forEach((body,i)=>sprite("hat"+(i+2),64,body))
sprite("bubble",56,circle(0,0,24,"url(#glass)","#8ed8e7",1.8)+line("M-18 -7 Q-14 -18 -4 -19","white",2.7))
sprite("frost",70,circle(0,0,29,"#b1f5ff88","white",2)+group("translate(16 -20) scale(.72)",snow))
sprite("warning",320,circle(0,0,149,"#ff672724","#e25541",3)+`<circle r="139" fill="none" stroke="#ff752f" stroke-width="5" stroke-dasharray="16 9"/>`,1)
sprite("nova",320,circle(0,0,148,"#ff8a4150","#ffa14c",7)+repeat(14,i=>group("rotate("+(360*i/14)+")",path("M0 -146 L-9 -63 L9 -65Z","#ffe46c")))+circle(0,0,68,gold),1)
sprite("aura",80,circle(0,0,34,"#73eacc30","#27c9b2",2)+circle(0,0,31,"none","#fff",2))
sprite("globe",220,circle(2,6,101,"#405b7e35")+circle(0,0,101,"#f5fbff","#b2ccde",2)+circle(0,0,94,"url(#sea)")+
  `<g opacity=".43" stroke="#efffff" stroke-width="1.6" fill="none">
  <circle r="91"/><ellipse rx="42" ry="92"/><ellipse rx="76" ry="92"/>
  <path d="M0 -92V92 M-92 0H92 M-81 -44 Q0 -20 81 -44 M-81 44 Q0 20 81 44 M-54 -74 Q0 -55 54 -74 M-54 74 Q0 55 54 74"/>
  </g><path d="M-72 -38 Q-39 -93 14 -79" fill="none" stroke="white" stroke-opacity=".32" stroke-width="8"/>`+
  repeat(4,i=>group("rotate("+(90*i)+")",path("M-4 -99 H4 L0 -88Z","#426788"))),2)
sprite("enemy",20,circle(0,1,8,"#a42c4f")+circle(0,0,8,"#ff5561","white",2))
sprite("morsel",12,circle(0,0,4.3,"#ffe38b","#fff5d6",1))
sprite("pointer",32,path("M14 0 L-11 -10 -7 0 -11 10Z","#233f61","white",3))
