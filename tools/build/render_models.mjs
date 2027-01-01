// Contact sheets of every model for a visual check.
//   THREE_DIR=/path/with/node_modules node tools/build/render_models.mjs [group] [out.png] [ids,comma]
// Reads build/models.json (lune run tools/build/export_models). Nothing here ships with the game.
import { createRequire } from 'node:module';
import fs from 'node:fs';
import path from 'node:path';
import http from 'node:http';
const require = createRequire(import.meta.url);
let playwright;
for (const name of ['playwright', '/opt/node22/lib/node_modules/playwright']) {
  try { playwright = require(name); break; } catch {}
}
const threeDir = path.join(process.env.THREE_DIR || '.', 'node_modules/three/build');
const group = process.argv[2] || 'producers';
const out = process.argv[3] || `build/${group}.png`;
const only = process.argv[4] ? process.argv[4].split(',') : null;
const columns = Number(process.env.COLUMNS_PER_SHEET || 9);
const cell = Number(process.env.CELL || 210);
const yaw = Number(process.env.YAW || 32), pitch = Number(process.env.PITCH || 18);
const data = JSON.parse(fs.readFileSync(process.env.MODELS || 'build/models.json', 'utf8'));
let list = data[group];
if (only) list = list.filter((m) => only.includes(m.id));
const page = `<!doctype html><body style="margin:0;background:#cfe6e6"><canvas id=c></canvas><script type="importmap">{"imports":{"three":"/three.module.js"}}</script>
<script type=module>
import * as T from 'three';
const list = ${JSON.stringify(list)}; const cols=${columns}, cell=${cell};
const rows=Math.ceil(list.length/cols), W=cols*cell, H=rows*cell;
const r=new T.WebGLRenderer({canvas:document.getElementById('c'),antialias:true,preserveDrawingBuffer:true});
r.setPixelRatio(1); r.setSize(W,H); r.setScissorTest(true); r.outputColorSpace=T.SRGBColorSpace;
const wedge=()=>{const g=new T.BufferGeometry();const v=[[-.5,-.5,-.5],[.5,-.5,-.5],[-.5,-.5,.5],[.5,-.5,.5],[-.5,.5,.5],[.5,.5,.5]];
const f=[[0,1,3],[0,3,2],[2,3,5],[2,5,4],[0,4,5],[0,5,1],[0,2,4],[1,5,3]];const p=[];for(const t of f)for(const i of t)p.push(...v[i]);g.setAttribute('position',new T.Float32BufferAttribute(p,3));g.computeVertexNormals();return g;};
const geo={box:new T.BoxGeometry(1,1,1),ball:new T.SphereGeometry(.5,22,16),wedge:wedge()};
const c=new T.CylinderGeometry(.5,.5,1,26);c.rotateZ(Math.PI/2);geo.cyl=c;
list.forEach((m,i)=>{const s=new T.Scene();s.background=new T.Color(0xd6ebea);
s.add(new T.HemisphereLight(0xffffff,0x8aa0a8,1.9));const d=new T.DirectionalLight(0xfff3dd,2.2);d.position.set(-4,9,-7);s.add(d);
for(const p of m.parts){const col=new T.Color().setRGB(p.c[0]/255,p.c[1]/255,p.c[2]/255,T.SRGBColorSpace);
const mat=p.t==='neon'?new T.MeshBasicMaterial({color:col,side:2}):new T.MeshStandardMaterial({color:col,roughness:p.t==='metal'?.35:.75,metalness:p.t==='metal'?.35:0,side:2});
if(p.a>0){mat.transparent=true;mat.opacity=1-p.a;mat.depthWrite=false}
const mesh=new T.Mesh(geo[p.s],mat);const q=p.m;const M=new T.Matrix4().set(q[3],q[4],q[5],q[0],q[6],q[7],q[8],q[1],q[9],q[10],q[11],q[2],0,0,0,1);
M.multiply(new T.Matrix4().makeScale(...p.z));mesh.matrixAutoUpdate=false;mesh.matrix.copy(M);s.add(mesh);}
const lo=new T.Vector3(...m.low),hi=new T.Vector3(...m.high),mid=lo.clone().add(hi).multiplyScalar(.5),size=hi.clone().sub(lo).length();
const cam=new T.PerspectiveCamera(26,1,.1,500);const y=${yaw}*Math.PI/180,pi=${pitch}*Math.PI/180,dist=size*${Number(process.env.REACH || 1.95)};
cam.position.set(mid.x+Math.sin(y)*Math.cos(pi)*dist,mid.y+Math.sin(pi)*dist,mid.z-Math.cos(y)*Math.cos(pi)*dist);cam.lookAt(mid);
const x=(i%cols)*cell,yy=H-(Math.floor(i/cols)+1)*cell;r.setViewport(x,yy,cell,cell);r.setScissor(x,yy,cell,cell);r.render(s,cam);
if(${process.env.LABELS === '0'})return;const e=document.createElement('div');e.textContent=m.id;e.style.cssText='position:absolute;font:bold 14px sans-serif;color:#17283b;left:'+(x+6)+'px;top:'+(Math.floor(i/cols)*cell+4)+'px';document.body.append(e);});
window.done=true;
</script>`;
const server = http.createServer((q, s) => {
  if (q.url === '/') { s.setHeader('content-type', 'text/html'); s.end(page); return; }
  const file = path.join(threeDir, path.basename(q.url));
  if (!fs.existsSync(file)) { s.statusCode = 404; s.end(); return; }
  s.setHeader('content-type', 'text/javascript'); s.end(fs.readFileSync(file));
}).listen(0);
const browser = await playwright.chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] });
const rows = Math.ceil(list.length / columns);
const tab = await browser.newPage({ viewport: { width: columns * cell, height: rows * cell } });
tab.on('pageerror', (e) => console.error(String(e)));
await tab.goto(`http://127.0.0.1:${server.address().port}/`);
await tab.waitForFunction('window.done', null, { timeout: 60000 });
await tab.screenshot({ path: out });
await browser.close(); server.close();
console.log(out, list.length);
