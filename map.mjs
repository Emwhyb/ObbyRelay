import { LuauState } from 'luau-web'
import { read } from './build.mjs'
import { writeFileSync } from 'node:fs'
const lanes = []
const vm = await LuauState.createAsync({gate: (i,name,r,g,b,x,z,w,d) => {
    const lane = lanes[i-1] ??= {name, color:'rgb('+[r,g,b].join(',')+')', points:[]}
    lane.points.push({x,z,w,d})
  }})
try {
  await vm.loadstring('local config=(function()\n'+read('Courses.luau')+'\nend)()\n'+
    'for i,c in ipairs(config.courses) do for j,p in ipairs(c.route) do '+
    'gate(i,c.title,c.accent[1],c.accent[2],c.accent[3],p[1],(j-1)*c.stride,c.width,c.depth) end end',
    'map',true)()
} finally { vm.destroy() }
const escape = s=>s.replaceAll('&','&amp;').replaceAll('<','&lt;').replaceAll('>','&gt;')
const max = Math.max(...lanes.map(l=>l.points.at(-1).z))
const scale = Math.min(5,770/max)
const height = 52+lanes.length*144
const svg = ['<svg xmlns="http://www.w3.org/2000/svg" width="1100" height="'+height+'" viewBox="0 0 1100 '+height+'">',
  '<rect width="100%" height="100%" rx="20" fill="#101827"/>',
  '<g font-family="Verdana,sans-serif" fill="#f1f5fa">',
  '<text x="32" y="34" font-size="16" letter-spacing="3">OBBYRELAY  /  COURSE MAPS</text>',
  '<text x="1054" y="34" text-anchor="end" font-size="15" fill="#afc3da">START &#8594; FINISH</text>']
for (const [idx,lane] of lanes.entries()){
  const y = 120+idx*144
  const sideways = Math.min(scale,55/Math.max(...lane.points.map(p=>Math.abs(p.x)+p.w/2)))
  const pts = lane.points.map(p=>({x:245+p.z*scale,y:y+p.x*sideways,w:p.d*scale,h:p.w*sideways}))
  svg.push('<path d="M32 '+(y-64)+'H1068" stroke="#2a394f"/>',
    '<text x="32" y="'+(y-6)+'" font-size="24" font-weight="bold" fill="'+lane.color+'">'+escape(lane.name)+'</text>',
    '<text x="32" y="'+(y+22)+'" font-size="17" fill="#c2d1e5">'+pts.length+' gates</text>',
    '<polyline points="'+pts.map(p=>[p.x,p.y].join(',')).join(' ')+'" stroke="#839ab9" stroke-width="3" fill="none"/>')
  for (const [j,p] of pts.entries()) {
    const last=j===pts.length-1
    svg.push('<rect x="'+(p.x-p.w/2)+'" y="'+(p.y-p.h/2)+'" width="'+p.w+'" height="'+p.h+
      '" rx="4" fill="'+(last?'#f7f9fc':lane.color)+'"/>')
    if(p.w>=22 && p.h>=17)svg.push('<text x="'+p.x+'" y="'+(p.y+5)+'" font-weight="bold" fill="#101827" text-anchor="middle" font-size="14">'+(j+1)+'</text>')
  }
}
svg.push('</g></svg>')
const out=svg.join('\n')+'\n'
if(process.argv.includes('--check')) {
  if(read('Courses.svg')!==out) throw Error('Run node map.mjs and commit Courses.svg')
} else writeFileSync(new URL('Courses.svg',import.meta.url),out)
