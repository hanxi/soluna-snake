// Original sprite artwork. Regenerate with Node and @resvg/resvg-js 2.6.2.
// Coordinates are world pixels, nose pointing right. Ship the small raster
// sprites so both renderers can draw the same face without per-frame paths.
const {Resvg}=require("@resvg/resvg-js")
const {writeFileSync}=require("node:fs")

function sprite(name,w,h,art) {
  const svg=`<svg xmlns="http://www.w3.org/2000/svg" width="${3*w}" height="${3*h}"
    viewBox="${-w/2} ${-h/2} ${w} ${h}" stroke-linejoin="round" stroke-linecap="round">${art}</svg>`
  writeFileSync("art/"+name+".png",new Resvg(svg).render().asPng())
}

function pair(draw) {
  return [-1,1].map(draw).join("")
}

const gradients=`
  <defs>
    <linearGradient id="iris" x2="0" y2="1">
      <stop stop-color="#223553"/><stop offset=".56" stop-color="#12223e"/>
      <stop offset="1" stop-color="#356786"/>
    </linearGradient>
    <linearGradient id="rim" x2="0" y2="1">
      <stop stop-color="white"/><stop offset="1" stop-color="#eafaff"/>
    </linearGradient>
  </defs>`

function eye(x,y,scale=1) {
  return `<g transform="translate(${x} ${y}) scale(${scale})">
    <circle cy=".9" r="9.8" fill="#31567a" opacity=".22"/>
    <circle r="9.5" fill="url(#rim)" stroke="#6c91ab" stroke-opacity=".47" stroke-width=".8"/>
    <circle cx="1.1" r="7.5" fill="url(#iris)"/>
    <circle cx="1.6" cy="-.3" r="5.3" fill="#12213c"/>
    <circle cx="-.65" cy="-2.65" r="2.6" fill="white"/>
    <circle cx="4.2" cy=".6" r="1.15" fill="#e0fbff"/>
  </g>`
}

const face=gradients+pair(side=>`
  <ellipse cx="-7.3" cy="${side*15.5}" rx="2.55" ry="4" fill="#ff8192" opacity=".83"/>
  <ellipse cx="16" cy="${side*3.5}" rx="2" ry="1.4" fill="#324668"/>
`)
sprite("face",44,46,face+pair(side=>eye(3,side*10.9)))
sprite("blink",44,46,face+pair(side=>`
  <path transform="scale(1 ${side})" d="M5 5 Q0 11 5 17" fill="none" stroke="#203657" stroke-width="3.3"/>
`))

// Turn towards the viewer on the title screen.
const smile=gradients+`
  <circle cx="-11" cy="-15.6" r="2.3" fill="#57cace"/>
  <circle cx="-15.9" cy="-12.5" r="1.5" fill="#89dfd9"/>
  <ellipse cx="-13.5" cy="4.7" rx="4.7" ry="2.6" fill="#ff8192" opacity=".83"/>
  <ellipse cx="19" cy="3.2" rx="3.2" ry="2.25" fill="#ff8192" opacity=".83"/>
  <path d="M-2 4 Q7 8 15 3 Q13 13 7 13 Q1 13 -2 4" fill="#213350" stroke="#213350" stroke-width="1.65"/>
  <path d="M2.1 10.4 Q7 7.4 11.6 10.1 Q7.2 15.7 2.1 10.4" fill="#ff7182"/>
`
sprite("grin",48,42,smile+eye(-4.4,-5.6,1.01)+eye(14,-6.6,.77))
sprite("wink",48,42,smile+`
  <path d="M-10 -4 Q-5 -12 1 -4 M10 -6 Q14 -12 18 -6" fill="none" stroke="#203657" stroke-width="3.2"/>
`)

sprite("tongue",22,14,`
  <path d="M-9 0 C-3 -2 2 2 8.6 -4.6 M0 .2 Q4 .2 8.4 4.5" fill="none" stroke="#db3b60" stroke-width="3.3"/>
  <path d="M-9 -.5 C-3 -2.5 2 1.5 8.6 -5" fill="none" stroke="#ff7281" stroke-width="1.8"/>
`)

sprite("scarf",34,48,`
  <defs>
    <linearGradient id="silk" x2="0" y2="1">
      <stop stop-color="#ed5428"/><stop offset=".23" stop-color="#ffad47"/>
      <stop offset=".48" stop-color="#ff8738"/><stop offset="1" stop-color="#e04830"/>
    </linearGradient>
  </defs>
  <path d="M2 -16 Q-9 -23 -16 -13 Q-7 -15 -4 -9 Q-14 -6 -15 -2 Q-3 0 5 -10Z" fill="#ff753b" stroke="#da5033" stroke-width="1.3"/>
  <path d="M-3 -17 C-7 -9 -7 12 -2 19 Q2 23 8 18 Q0 0 8 -18 Q3 -23 -3 -17" fill="#8a3e37" opacity=".3"/>
  <path d="M-2 -18 Q-8 -.5 -2 18 Q3 22 8 18 Q1 0 8 -18 Q3 -22 -2 -18" fill="url(#silk)" stroke="#de482e" stroke-width="1.25"/>
  <path d="M.1 -13 Q-1 -9 -1 -5" fill="none" stroke="#ffdb88" stroke-width="2.6"/>
`)

sprite("lagoon",32,26,`
  <defs>
    <linearGradient id="blue" x1=".25" y1="0" x2=".6" y2="1">
      <stop stop-color="#77e8da"/><stop offset="1" stop-color="#259ebb"/>
    </linearGradient>
  </defs>
  <path d="M-5 -1 C-6 -8 0 -12 6 -9 C12 -6 12 3 7 6 C3 9 -4 6 -5 -1" fill="url(#blue)"/>
  <ellipse cy="-5.6" cx=".8" rx="2.7" ry="1.5" transform="rotate(-23)" fill="#d1fff6"/>
  <circle cx="-10.4" cy="5.6" r="3.65" fill="#60c8d1"/>
`)
sprite("spots",32,26,`
  <ellipse cx="2" cy="-2" rx="7" ry="8.2" transform="rotate(22)" fill="#fffdf5" opacity=".74"/>
  <circle cx="-10.5" cy="5.6" r="3.6" fill="white" opacity=".7"/>
`)
