#!/usr/bin/env node
// Performance checks for the exported web build in headless Chrome on a real GPU. Run them on the
// media server (it renders on DISPLAY=:0) before a deploy; desktop and headless Godot runs miss
// WebGL shader compiles and browser input stalls.
//
//   node tools/web/browser_bench.mjs scavenge [--chapters=1,2,14]  field preparation and frame pacing
//   node tools/web/browser_bench.mjs nav                           every screen, with NAV_CHECKs
//   node tools/web/browser_bench.mjs input                         camp, Set Out, pointer lock, walk and turn
//
// Options: --site=https://vanillak.games tests the live site instead of serving export/site;
// --cpu=4 throttles the CPU; --size=1280,720; --trace-shaders logs each WebGL program link over 6 ms
// with its defines. Use a fresh profile each run (the default): caches hide first-run stalls.
// Exits 0 when the mode completes without script errors or failed checks; the input mode also
// fails on any frame over 100 ms or long task once the survivor is walking.
import {spawn} from 'node:child_process';
import {createReadStream, existsSync, mkdtempSync, readFileSync, rmSync} from 'node:fs';
import {createServer} from 'node:http';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {setTimeout as wait} from 'node:timers/promises';

const ROOT = new URL('../..', import.meta.url).pathname;
const args = Object.fromEntries(process.argv.slice(3).map((a) => {
  const [k, v] = a.replace(/^--/, '').split('=');
  return [k, v ?? true];
}));
const mode = process.argv[2];
if (!['scavenge', 'nav', 'input'].includes(mode)) {
  console.error('usage: browser_bench.mjs scavenge|nav|input [--chapters=1,2,14] [--site=URL] [--cpu=N] [--size=W,H] [--trace-shaders]');
  process.exit(2);
}
const size = String(args.size || '1280,720');
const [width, height] = size.split(',').map(Number);
const gameArgs = {
  scavenge: ['--scavenge-performance', `--perf-chapters=${args.chapters || '2,14'}`],
  nav: ['--navigation-performance'],
  input: ['--screen=hub', '--squad=Li,Na,Ne', '--trace-performance'],
}[mode];

// Logs WebGL program links slower than 6 ms (or any during field play) with the shader's defines.
const SHADER_TRACE = `(()=>{
const orig=console.log.bind(console);let phase='boot';
console.log=(...a)=>{const line=a.join(' ');if(line.startsWith('TIMING ')){try{const d=JSON.parse(line.slice(7));if(d.phase!=='frame.long')phase=d.phase}catch{}}orig(...a)};
const src=new WeakMap(),prg=new WeakMap(),gl=WebGL2RenderingContext.prototype;
const ss=gl.shaderSource;gl.shaderSource=function(s,t){src.set(s,t);return ss.call(this,s,t)};
const at=gl.attachShader;gl.attachShader=function(p,s){prg.set(p,(prg.get(p)||'')+src.get(s));return at.call(this,p,s)};
const gp=gl.getProgramParameter;gl.getProgramParameter=function(p,n){const t=performance.now();const v=gp.call(this,p,n);const dt=performance.now()-t;
if(n===this.LINK_STATUS&&(phase==='scavenge.ready'||dt>6)){const defs=(prg.get(p)||'').split('\\n').filter(l=>/^#define (USE_|DISABLE_|MODE_|SHADOW_|LIGHT|MAX_LIGHT|FOG)/.test(l)&&l.length<75).slice(0,40).join(',').replaceAll('#define ','');orig('SHADER '+phase+' link_ms='+Math.round(dt)+' '+defs)}
return v};})();`;
const LONG_TASKS = 'window.busy=[];new PerformanceObserver(l=>l.getEntries().forEach(e=>busy.push([Math.round(e.startTime),Math.round(e.duration)]))).observe({type:"longtask",buffered:true});';

function serveExport() {
  const prefix = join(ROOT, 'export');
  const site = join(prefix, 'site');
  const downloads = JSON.parse(readFileSync(join(prefix, 'downloads.json')));
  const server = createServer((req, res) => {
    const path = new URL(req.url, 'http://localhost').pathname;
    const entry = downloads[path];
    if (entry) {
      // Large files are stored as gzip chunks; the Worker joins them the same way.
      res.writeHead(200, {'Content-Type': entry.contentType, 'Content-Length': entry.encodedSize, 'Content-Encoding': 'gzip'});
      for (const part of entry.chunks) res.write(readFileSync(join(site, part)));
      return res.end();
    }
    if (path === '/chemicality/') {
      const html = readFileSync(join(site, 'chemicality/index.html'), 'utf8');
      res.writeHead(200, {'Content-Type': 'text/html'});
      return res.end(html);
    }
    if (path.startsWith('/api/')) {
      res.writeHead(401, {'Content-Type': 'application/json'});
      return res.end('{}');
    }
    const file = join(site, path);
    if (!existsSync(file)) {
      res.writeHead(404);
      return res.end();
    }
    const mime = {js: 'application/javascript', mjs: 'application/javascript', webp: 'image/webp', svg: 'image/svg+xml',
      png: 'image/png', css: 'text/css', html: 'text/html'}[path.split('.').pop()] || 'application/octet-stream';
    res.writeHead(200, {'Content-Type': mime});
    createReadStream(file).pipe(res);
  });
  return new Promise((resolve) => server.listen(0, '127.0.0.1', () => resolve(server)));
}

const server = args.site ? null : await serveExport();
const url = args.site ? `${String(args.site).replace(/\/$/, '')}/chemicality/` : `http://127.0.0.1:${server.address().port}/chemicality/`;
const profile = mkdtempSync(join(tmpdir(), 'browser-bench-'));
const chrome = spawn('google-chrome', ['--headless=new', '--remote-debugging-port=0', `--user-data-dir=${profile}`,
  `--window-size=${size}`, '--enable-gpu', '--ignore-gpu-blocklist', `--use-angle=${process.env.RENDER || 'gl'}`,
  '--enable-unsafe-swiftshader', '--disable-background-networking', '--disable-component-update', '--no-first-run',
  '--disable-dev-shm-usage', '--disable-background-timer-throttling', '--no-default-browser-check', '--mute-audio', 'about:blank'],
{env: {...process.env, DISPLAY: process.env.DISPLAY || ':0'}, stdio: ['ignore', 'ignore', 'ignore']});

let failures = 0;
let finished = false;
let worstSettled = 0;
const fail = (why) => {
  failures++;
  console.log('FAIL ' + why);
};
const timeout = setTimeout(() => {
  console.log('FAIL timed out');
  chrome.kill();
  process.exit(4);
}, Number(args.timeout || 300) * 1000);

try {
  for (let i = 0; i < 150 && !existsSync(join(profile, 'DevToolsActivePort')); i++) await wait(100);
  const port = readFileSync(join(profile, 'DevToolsActivePort'), 'utf8').split('\n')[0];
  const tabs = await (await fetch(`http://127.0.0.1:${port}/json/list`)).json();
  const ws = new WebSocket(tabs.find((t) => t.type === 'page').webSocketDebuggerUrl);
  await new Promise((r) => (ws.onopen = r));
  let id = 0;
  const pending = new Map();
  const call = (method, params = {}) => new Promise((r) => {
    pending.set(++id, r);
    ws.send(JSON.stringify({id, method, params}));
  });
  const evaluate = async (expression) => (await call('Runtime.evaluate', {expression, returnByValue: true})).result?.value;
  let hubReady = false;
  let fieldReady = false;
  let settled = false;
  ws.onmessage = ({data}) => {
    const msg = JSON.parse(data);
    if (msg.id) {
      pending.get(msg.id)?.(msg.result);
      pending.delete(msg.id);
      return;
    }
    if (msg.method === 'Fetch.requestPaused') {
      // Never let a benchmark write to the live site's API (run logs, saves, daily scores).
      call('Fetch.fulfillRequest', {requestId: msg.params.requestId, responseCode: 401, body: btoa('{}')});
      return;
    }
    if (msg.method === 'Runtime.exceptionThrown') {
      const text = msg.params.exceptionDetails.exception?.description || msg.params.exceptionDetails.text;
      // The scavenge and nav modes quit the game once they finish, and Godot's audio shutdown nulls
      // its AudioContext while a sample can still be pausing. Players never quit the web build.
      if (finished) console.log('ignored after the game quit: ' + text.split('\n')[0]);
      // Headless Chrome refuses pointer lock outside a user gesture; the input mode checks it directly.
      else if (!/pointer lock/i.test(text)) fail('exception ' + text);
      return;
    }
    if (msg.method !== 'Runtime.consoleAPICalled') return;
    const line = msg.params.args.map((a) => a.value ?? a.description).join(' ');
    if (line.startsWith('TIMING ')) {
      const t = JSON.parse(line.slice(7));
      if (t.phase === 'navigation.interactive' && t.screen === 'hub') hubReady = true;
      if (t.phase === 'scavenge.ready') fieldReady = true;
      if (t.phase === 'frame.long' && settled) worstSettled = Math.max(worstSettled, t.duration_ms);
      if (/frame.long|scavenge.ready|deploy_ready|navigation.interactive|sample|warm_/.test(t.phase)) console.log(line.slice(0, 300));
    } else if (/^(PERF|COMBAT|HITCH|NAV_CHECK|NAVIGATION|SHADER)/.test(line)) {
      console.log(line.slice(0, 300));
      if (line.startsWith('NAV_CHECK FAIL')) fail(line);
    } else if (/SCRIPT ERROR|^ERROR/.test(line)) {
      fail(line.slice(0, 300));
    }
    if (/PERF complete|NAVIGATION complete/.test(line)) finished = true;
  };
  await call('Runtime.enable');
  await call('Page.enable');
  await call('Fetch.enable', {patterns: [{urlPattern: '*/api/*'}]});
  await call('Emulation.setDeviceMetricsOverride', {width, height, deviceScaleFactor: 1, mobile: false});
  await call('Emulation.setCPUThrottlingRate', {rate: Number(args.cpu || 1)});
  console.log('GPU', await evaluate('(()=>{const gl=document.createElement("canvas").getContext("webgl2");return gl?.getParameter(gl.getExtension("WEBGL_debug_renderer_info").UNMASKED_RENDERER_WEBGL)})()'),
    'CPU throttle', args.cpu || 1, 'size', size, 'url', url);
  // Pass the mode's arguments to the game by rewriting its config tag before the loader reads it,
  // and stop run logs from uploading.
  const config = `new MutationObserver((_, o)=>{const tag=document.getElementById('godot-config');if(!tag?.textContent)return;o.disconnect();
const cfg=JSON.parse(tag.textContent);cfg.args=${JSON.stringify(['--', ...gameArgs])};tag.textContent=JSON.stringify(cfg);
Object.defineProperty(window,'VanillaKRunLogs',{configurable:true,set(v){v.record=()=>{};Object.defineProperty(window,'VanillaKRunLogs',{value:v,writable:true})}});
}).observe(document,{subtree:true,childList:true});`;
  await call('Page.addScriptToEvaluateOnNewDocument', {source: (args['trace-shaders'] ? SHADER_TRACE : '') + LONG_TASKS + config});
  await call('Page.navigate', {url});

  if (mode === 'input') {
    await call('Page.bringToFront');
    await call('Emulation.setFocusEmulationEnabled', {enabled: true});
    const scale = width / 640;
    const click = async (x, y) => {
      for (const type of ['mouseMoved', 'mousePressed', 'mouseReleased']) {
        await call('Input.dispatchMouseEvent', {type, x: x * scale, y: y * scale, button: type === 'mouseMoved' ? 'none' : 'left', clickCount: 1});
      }
    };
    const key = (k, code, keyCode, down) => call('Input.dispatchKeyEvent', {type: down ? 'keyDown' : 'keyUp', key: k, code, windowsVirtualKeyCode: keyCode, nativeVirtualKeyCode: keyCode});
    for (let i = 0; i < 400 && !hubReady; i++) await wait(150);
    if (!hubReady) throw new Error('camp never became interactive');
    await wait(450);
    await click(300, 55); // Set Out
    for (let i = 0; i < 400 && !fieldReady; i++) await wait(150);
    if (!fieldReady) throw new Error('the field never finished preparing');
    await wait(1500);
    await evaluate('window.clickTime=performance.now();document.addEventListener("pointerlockchange",()=>console.log("LOCK after "+Math.round(performance.now()-clickTime)+" ms"));window.pre=[];window.prev=null;requestAnimationFrame(function f(t){if(prev!==null)pre.push(t-prev);prev=t;if(pre.length<100)requestAnimationFrame(f);else console.log("ENTRY worst frame "+Math.round(Math.max(...pre))+" ms over the first 100 frames")})');
    await click(502, 313); // the armory's deploy button
    await wait(500);
    console.log('pointer lock', await evaluate('document.pointerLockElement?.id || "none"'));
    settled = true;
    await evaluate('window.beginMove=performance.now();window.intervals=[];window.old=null;requestAnimationFrame(function f(t){if(old!==null)intervals.push(t-old);old=t;requestAnimationFrame(f)})');
    await key('w', 'KeyW', 87, true);
    await key('ArrowRight', 'ArrowRight', 39, true);
    await wait(2800);
    await key('ArrowRight', 'ArrowRight', 39, false);
    await key('w', 'KeyW', 87, false);
    await key('a', 'KeyA', 65, true);
    await evaluate('window.moves=0;requestAnimationFrame(function f(){document.querySelector("canvas").dispatchEvent(new MouseEvent("mousemove",{movementX:(moves%120)<60?12:-12,movementY:0,bubbles:true}));if(++moves<360)requestAnimationFrame(f)})');
    await wait(6500);
    await key('a', 'KeyA', 65, false);
    const turning = await evaluate('(()=>{const t=intervals.slice().sort((a,b)=>a-b);return {frames:t.length,fps:Math.round(t.length*1000/t.reduce((s,v)=>s+v,0)*10)/10,p95_ms:Math.round(t[Math.floor(t.length*.95)]*10)/10,max_ms:Math.round(t.at(-1)*10)/10,long_tasks:busy.filter(([s])=>s>beginMove)}})()');
    console.log('TURNING ' + JSON.stringify(turning));
    worstSettled = Math.max(worstSettled, turning.max_ms);
    if (turning.long_tasks.length) fail(`${turning.long_tasks.length} long tasks while walking and turning`);
    finished = true;
  } else {
    for (let i = 0; i < 560 && !finished; i++) await wait(500);
  }
  console.log('long tasks (start ms, duration ms), last 18:', await evaluate('JSON.stringify(busy.slice(-18))'));
  if (!finished) fail(`${mode} did not complete`);
  if (worstSettled > 100) fail(`a ${worstSettled} ms frame while walking and turning`);
  ws.close();
} catch (e) {
  fail(e.message);
} finally {
  clearTimeout(timeout);
  chrome.kill();
  server?.close();
  await wait(300);
  rmSync(profile, {recursive: true, force: true});
}
console.log(failures ? `BROWSER BENCH ${mode}: ${failures} failure(s)` : `BROWSER BENCH ${mode}: ok`);
process.exit(failures ? 1 : 0);
