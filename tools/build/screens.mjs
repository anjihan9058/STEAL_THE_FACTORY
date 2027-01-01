// Draws snapshots of the running client: node tools/build/screens.mjs <folder with *.json> [scale]
// Needs Playwright and three (THREE_DIR=/path/with/node_modules). Writes a PNG beside every JSON file and prints
// every text that is too small, cut off or empty. Development tool, nothing here ships with the game.
import { createRequire } from 'node:module';
import fs from 'node:fs';
import path from 'node:path';
import http from 'node:http';
const require = createRequire(import.meta.url);
let playwright;
for (const name of ['playwright', '/opt/node22/lib/node_modules/playwright']) {
  try { playwright = require(name); break; } catch {}
}
const root = process.env.THREE_DIR || '.';
const folder = process.argv[2] || 'build/screens';
const ratio = Number(process.argv[3] || 1);
const only = process.argv[4];
const fontDir = path.join(root, 'node_modules/@fontsource/noto-sans-kr');
const files = fs.readdirSync(folder).filter((f) => f.endsWith('.json') && (!only || only.split(',').some((part) => f.includes(part))));
const page = `<!doctype html><meta charset=utf-8>
<link rel=stylesheet href="/font/500.css"><link rel=stylesheet href="/font/700.css"><link rel=stylesheet href="/font/800.css">
<style>*{box-sizing:border-box}body{margin:0;overflow:hidden;background:#9fd4e6;font-family:'Noto Sans KR',sans-serif}
#gui{position:absolute;left:0;top:0;transform-origin:0 0}.g{position:absolute}.t{position:absolute;inset:0;display:flex;line-height:1.16;overflow:visible}
.t span{white-space:pre-wrap;overflow-wrap:anywhere;word-break:normal}</style><canvas id=c style="position:absolute;left:0;top:0"></canvas><div id=gui></div>
<script type="importmap">{"imports":{"three":"/three.module.js"}}</script>
<script type=module>
import * as T from 'three';
const wedge=()=>{const g=new T.BufferGeometry();const v=[[-.5,-.5,-.5],[.5,-.5,-.5],[-.5,-.5,.5],[.5,-.5,.5],[-.5,.5,.5],[.5,.5,.5]];
const f=[[0,1,3],[0,3,2],[2,3,5],[2,5,4],[0,4,5],[0,5,1],[0,2,4],[1,5,3]];const p=[];for(const t of f)for(const i of t)p.push(...v[i]);g.setAttribute('position',new T.Float32BufferAttribute(p,3));g.computeVertexNormals();return g;};
const geo={box:new T.BoxGeometry(1,1,1),ball:new T.SphereGeometry(.5,20,14),wedge:wedge()};
const cy=new T.CylinderGeometry(.5,.5,1,26);cy.rotateZ(Math.PI/2);geo.cyl=cy;
const r=new T.WebGLRenderer({canvas:document.getElementById('c'),antialias:true,preserveDrawingBuffer:true});r.outputColorSpace=T.SRGBColorSpace;
r.shadowMap.enabled=true;r.shadowMap.type=T.PCFSoftShadowMap;
const mats=new Map();
function material(p){const k=p.c.join()+p.t+p.a+p.r;let m=mats.get(k);if(!m){const c=new T.Color().setRGB(p.c[0]/255,p.c[1]/255,p.c[2]/255,T.SRGBColorSpace);
m=p.t==='neon'?new T.MeshBasicMaterial({color:c,side:2}):new T.MeshStandardMaterial({color:c,roughness:p.t==='metal'||p.r>0?.4:.8,metalness:p.t==='metal'?.3:0,side:2});
const a=p.t==='forcefield'?Math.max(p.a,.75):p.a;if(a>0){m.transparent=true;m.opacity=1-a;m.depthWrite=false}mats.set(k,m)}return m}
const mat4=(q)=>new T.Matrix4().set(q[3],q[4],q[5],q[0],q[6],q[7],q[8],q[1],q[9],q[10],q[11],q[2],0,0,0,1);
function build(parts,shadows){const s=new T.Scene();for(const p of parts){const mesh=new T.Mesh(geo[p.s],material(p));mesh.matrixAutoUpdate=false;mesh.matrix.copy(mat4(p.m).multiply(new T.Matrix4().makeScale(...p.z)));
if(shadows){mesh.receiveShadow=p.t!=='neon';mesh.castShadow=!!p.k&&p.a<.1}s.add(mesh)}return s}
function camera(c,aspect){const cam=new T.PerspectiveCamera(c.fov,aspect,.2,1500);cam.matrixAutoUpdate=false;cam.matrix.copy(mat4(c.m));cam.updateMatrixWorld(true);return cam}
const rgb=(c,a)=>'rgba('+c.join()+','+(a??1)+')';
let problems=[];
function homography(w,h,q){const s=[[0,0],[w,0],[w,h],[0,h]],A=[],b=[];for(let i=0;i<4;i++){const[x,y]=s[i],[u,v]=q[i];A.push([x,y,1,0,0,0,-u*x,-u*y]);b.push(u);A.push([0,0,0,x,y,1,-v*x,-v*y]);b.push(v)}
for(let i=0;i<8;i++){let p=i;for(let j=i+1;j<8;j++)if(Math.abs(A[j][i])>Math.abs(A[p][i]))p=j;[A[i],A[p]]=[A[p],A[i]];[b[i],b[p]]=[b[p],b[i]];for(let j=i+1;j<8;j++){const f=A[j][i]/A[i][i];for(let k=i;k<8;k++)A[j][k]-=f*A[i][k];b[j]-=f*b[i]}}
const x=Array(8).fill(0);for(let i=7;i>=0;i--){let t=b[i];for(let k=i+1;k<8;k++)t-=A[i][k]*x[k];x[i]=t/A[i][i]}
return 'matrix3d('+[x[0],x[3],0,x[6],x[1],x[4],0,x[7],0,0,1,0,x[2],x[5],0,1].join()+')'}
const weight={BuilderSansExtraBold:800,BuilderSansBold:700,BuilderSansMedium:500};
function draw(n,pics,trail,track){const d=document.createElement('div');d.className='g';const s=d.style;s.left=n.x+'px';s.top=n.y+'px';s.width=n.w+'px';s.height=n.h+'px';
if(n.bg)s.background=rgb(n.bg,n.ba);if(n.r)s.borderRadius=n.r+'px';if(n.rot)s.transform='rotate('+n.rot+'deg)';if(n.clip)s.overflow='hidden';if(n.line)s.boxShadow='0 0 0 '+n.line.w+'px '+rgb(n.line.c,n.line.a);
if(n.pic&&pics[n.pic]){const i=document.createElement('img');i.src=pics[n.pic].url;i.style.cssText='position:absolute;left:0;top:0;width:100%;height:100%;object-fit:contain;opacity:'+n.pa;d.append(i)}
if(n.text){const t=document.createElement('div');t.className='t';const span=document.createElement('span');span.textContent=n.text.t;t.append(span);const q=t.style;q.color=rgb(n.text.c,n.text.a);q.fontWeight=weight[n.text.f]||500;
q.justifyContent={Left:'flex-start',Center:'center',Right:'flex-end'}[n.text.ax];q.textAlign=n.text.ax.toLowerCase();q.alignItems={Top:'flex-start',Center:'center',Bottom:'flex-end'}[n.text.ay];
if(n.text.s)q.textShadow=['-1px 0','1px 0','0 -1px','0 1px'].map(o=>o+' 1px '+rgb(n.text.s,.7)).join();d.append(t);if(track)track.push([n,t,span,trail+'/'+n.n])}
for(const k of n.kids||[])d.append(draw(k,pics,trail+'/'+n.n,track));return d}
// Largest size that keeps the text inside its box without breaking a word, like TextScaled.
function fit(n,t,span){let lo=1,hi=Math.max(1,Math.min(n.text.cap,n.h/1.0));if(!n.text.scaled)lo=hi;
const words=span.textContent.split(/\\s+/);const probe=document.createElement('span');probe.style.cssText='position:absolute;visibility:hidden;white-space:pre';t.append(probe);
const ok=(px)=>{t.style.fontSize=px+'px';if(span.offsetHeight>n.h+1)return false;for(const w of words){if(/[\\uac00-\\ud7a3]/.test(w)&&w.length>6)continue;probe.textContent=w;if(probe.getBoundingClientRect().width>n.w-.5)return false}return true};
if(n.text.scaled){if(ok(hi))lo=hi;else for(let i=0;i<9;i++){const m=(lo+hi)/2;if(ok(m))lo=m;else hi=m}}
t.style.fontSize=lo+'px';probe.remove();return lo}
window.show=async(data)=>{problems=[];const W=data.width,H=data.height;r.setPixelRatio(window.devicePixelRatio);
const pics={};r.setSize(220,220);r.setClearColor(0,0);
for(const[k,p]of Object.entries(data.pictures||{})){const s=build(p.parts);s.add(new T.HemisphereLight(0xffffff,0xb0bcc4,2.3));const l=new T.DirectionalLight(0xfffaf0,1.6);l.position.set(-4,8,-6);s.add(l);
r.setSize(220,Math.round(220/Math.max(.3,Math.min(3,p.aspect))));r.render(s,camera(p.camera,p.aspect));pics[k]={url:r.domElement.toDataURL()}}
r.setSize(W,H);const s=build(data.parts,true);s.background=new T.Color(0xa9dcec);s.fog=new T.Fog(0xb8e0ea,320,900);s.add(new T.HemisphereLight(0xe8f6ff,0x9fb0a8,1.7));
const sun=new T.DirectionalLight(0xfff1d8,2.3);const at=new T.Vector3(data.camera.m[0]*.5,0,data.camera.m[2]*.5);sun.position.copy(at).add(new T.Vector3(-70,130,60));sun.target.position.copy(at);s.add(sun,sun.target);sun.castShadow=true;
const c=sun.shadow.camera;c.left=c.bottom=-150;c.right=c.top=150;c.far=420;sun.shadow.mapSize.set(2048,2048);sun.shadow.bias=-.0006;
r.render(s,camera(data.camera,W/H));
const gui=document.getElementById('gui');gui.textContent='';await document.fonts.ready;const texts=[];
for(const l of data.layers){const h=document.createElement('div');h.className='g';h.style.cssText+='left:'+(l.quad?0:l.x)+'px;top:'+(l.quad?0:l.y)+'px;width:'+l.w+'px;height:'+l.h+'px;'+(l.quad?'transform-origin:0 0;overflow:hidden;transform:'+homography(l.w,l.h,l.quad):'');
const list=[];for(const k of l.kids)h.append(draw(k,pics,l.name,list));gui.append(h);if(l.order>-1000)texts.push(...list);for(const e of list)e.size=fit(e[0],e[1],e[2])}
await new Promise(q=>requestAnimationFrame(()=>requestAnimationFrame(q)));
const report=[];for(const e of texts){const[n,t,span,trail]=e;const box=t.getBoundingClientRect(),own=span.getBoundingClientRect();
const row={trail,text:n.text.t,size:Math.round(e.size*10)/10,w:n.w,h:n.h,px:n.text.px};if(own.width>box.width+1.5||own.height>box.height+2)row.problem='spills';else if(e.size<9)row.problem='small';if(row.problem)report.push(row)}
return report};
window.ready=true;
</script>`;
const types = { '.js': 'text/javascript', '.css': 'text/css', '.woff2': 'font/woff2', '.woff': 'font/woff' };
const server = http.createServer((q, s) => {
  const url = decodeURIComponent(q.url.split('?')[0]);
  if (url === '/') { s.setHeader('content-type', 'text/html'); s.end(page); return; }
  const file = url.startsWith('/font/') ? path.join(fontDir, url.slice(6)) : path.join(root, 'node_modules/three/build', path.basename(url));
  if (!file.startsWith(path.resolve(root)) && !path.resolve(file).startsWith(path.resolve(root)) || !fs.existsSync(file)) { s.statusCode = 404; s.end(); return; }
  s.setHeader('content-type', types[path.extname(file)] || 'application/octet-stream'); s.end(fs.readFileSync(file));
}).listen(0);
const browser = await playwright.chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] });
const context = await browser.newContext({ deviceScaleFactor: ratio });
const tab = await context.newPage();
tab.on('pageerror', (e) => console.error(String(e)));
await tab.goto(`http://127.0.0.1:${server.address().port}/`);
await tab.waitForFunction('window.ready');
const all = {};
for (const file of files) {
  const data = JSON.parse(fs.readFileSync(path.join(folder, file), 'utf8'));
  await tab.setViewportSize({ width: data.width, height: data.height });
  const report = await tab.evaluate((d) => window.show(d), data);
  await tab.screenshot({ path: path.join(folder, file.replace('.json', '.png')) });
  all[file] = report;
  console.log(file, report.length ? '' : 'ok');
  for (const row of report) console.log('  ', row.problem, row.size, `${Math.round(row.w)}x${Math.round(row.h)}`, JSON.stringify(row.text), row.trail);
}
fs.writeFileSync(path.join(folder, 'report.txt'), JSON.stringify(all, null, 1));
await browser.close(); server.close();
