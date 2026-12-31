#!/usr/bin/env node
// Performance checks for the exported web build in headless Chrome on a real GPU. Run them on the
// media server (it renders on DISPLAY=:0) before a deploy; desktop and headless Godot runs miss
// WebGL shader compiles and browser input stalls.
//
//   node tools/web/browser_bench.mjs stages                        default crossing, pointer lock, recruit and reload
//   node tools/web/browser_bench.mjs split                         start both games and verify their guest saves
//
// Add --combat to stages to measure walking, aiming and firing after a fresh reload.
// Add --squad to stages --combat for a Skyfall checkpoint in the disposable Chrome profile.
// Use --squad=16 for the final stage and both pages of the expanded roster.
// --captures=DIR saves PNGs. Add --webp for smaller DevTools messages at large viewport sizes.
// Options: --site=https://vanillak.games tests the live site instead of serving export/site;
// --cpu=4 throttles the CPU; --size=1280,720; --trace-shaders logs each WebGL program link over 6 ms
// with its defines. Use a fresh profile each run (the default): caches hide first-run stalls.
import {spawn} from 'node:child_process';
import {createReadStream, existsSync, mkdtempSync, readFileSync, rmSync, writeFileSync} from 'node:fs';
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
const squadStage = args.squad === '16' ? 16 : 8;
if (!['split', 'stages'].includes(mode) || (args.squad && (mode !== 'stages' || !args.combat || ![true, '8', '16'].includes(args.squad)))) {
  console.error('usage: browser_bench.mjs split|stages [--site=URL] [--cpu=N] [--size=W,H] [--trace-shaders] [--combat [--squad[=8|16]]] [--captures=DIR] [--webp]');
  process.exit(2);
}
const size = String(args.size || '1280,720');
const [width, height] = size.split(',').map(Number);
// Logs WebGL program links slower than 6 ms (or any during field play) with the shader's defines.
const SHADER_TRACE = `(()=>{
const orig=console.log.bind(console);let phase='boot';
console.log=(...a)=>{const line=a.join(' ');if(line.startsWith('CROSSING READY'))phase='crossing.ready';if(line.startsWith('TIMING ')){try{const d=JSON.parse(line.slice(7));if(d.phase!=='frame.long')phase=d.phase}catch{}}orig(...a)};
const src=new WeakMap(),prg=new WeakMap(),gl=WebGL2RenderingContext.prototype;
const ss=gl.shaderSource;gl.shaderSource=function(s,t){src.set(s,t);return ss.call(this,s,t)};
const at=gl.attachShader;gl.attachShader=function(p,s){prg.set(p,(prg.get(p)||'')+src.get(s));return at.call(this,p,s)};
const gp=gl.getProgramParameter;gl.getProgramParameter=function(p,n){const t=performance.now();const v=gp.call(this,p,n);const dt=performance.now()-t;
if(n===this.LINK_STATUS&&window.sample?.active)sample.links.push(Math.round(dt));
if(n===this.LINK_STATUS&&(phase.endsWith('.ready')||dt>6)){const defs=(prg.get(p)||'').split('\\n').filter(l=>/^#define (USE_|DISABLE_|MODE_|SHADOW_|LIGHT|MAX_LIGHT|FOG)/.test(l)&&l.length<75).slice(0,40).join(',').replaceAll('#define ','');const names=[...new Set((prg.get(p)||'').match(/m_[a-zA-Z_0-9]+/g))].slice(-12);orig('SHADER link_ms='+Math.round(dt)+' t='+Math.round(t)+' '+names.join(',')+' '+defs)}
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
    if (path === '/chemicality/' || path === '/chain-reaction/') {
      const html = readFileSync(join(site, path, 'index.html'), 'utf8');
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
  let shopReadyAt = 0;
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
      // Pointer lock is checked directly at the expected points in gameplay.
      if (!/pointer lock/i.test(text)) fail('exception ' + text);
      return;
    }
    if (msg.method !== 'Runtime.consoleAPICalled') return;
    const line = msg.params.args.map((a) => a.value ?? a.description).join(' ');
    if (/^(PERF|COMBAT|HITCH|SHADER|CROSSING)/.test(line)) {
      if (line.startsWith(`CROSSING READY ${squadStage} shop`)) shopReadyAt = performance.now();
      console.log(line.slice(0, 300));
    } else if (/SCRIPT ERROR|^ERROR/.test(line)) {
      fail(line.slice(0, 300));
    }
  };
  await call('Runtime.enable');
  await call('Page.enable');
  await call('Fetch.enable', {patterns: [{urlPattern: '*/api/*'}]});
  await call('Emulation.setDeviceMetricsOverride', {width, height, deviceScaleFactor: 1, mobile: false});
  await call('Emulation.setCPUThrottlingRate', {rate: Number(args.cpu || 1)});
  console.log('GPU', await evaluate('(()=>{const gl=document.createElement("canvas").getContext("webgl2");return gl?.getParameter(gl.getExtension("WEBGL_debug_renderer_info").UNMASKED_RENDERER_WEBGL)})()'),
    'CPU throttle', args.cpu || 1, 'size', size, 'url', url);
  await call('Page.addScriptToEvaluateOnNewDocument', {source: 'window.chemicalityBench = {};\n' + (args['trace-shaders'] ? SHADER_TRACE : '') + LONG_TASKS});
  const scale = width / 640;
  const click = async (x, y) => {
    for (const type of ['mouseMoved', 'mousePressed', 'mouseReleased']) {
      await call('Input.dispatchMouseEvent', {type, x: x * scale, y: y * scale, button: type === 'mouseMoved' ? 'none' : 'left', clickCount: 1});
      await wait(55);
    }
  };
  const capture = async (name) => {
    if (!args.captures) return;
    const encoding = args.webp ? {format: 'webp', quality: 97} : {format: 'png'};
    const {data} = await call('Page.captureScreenshot', encoding);
    writeFileSync(join(args.captures, name + '.' + encoding.format), Buffer.from(data, 'base64'));
  };
  await call('Page.bringToFront');
  await call('Emulation.setFocusEmulationEnabled', {enabled: true});
  const playCrossing = async () => {
    const ready = async () => {
      for (let i = 0; i < 450; i++) {
        if (await evaluate('!!window.chemicalityStagesReady')) return;
        await wait(200);
      }
      throw new Error('Crossing did not load');
    };
    const key = (key, code, n, down) => call('Input.dispatchKeyEvent',
      {type: down ? 'keyDown' : 'keyUp', key, code, windowsVirtualKeyCode: n, nativeVirtualKeyCode: n});
    const locked = () => evaluate('document.pointerLockElement?.id === "canvas"');
    const fieldState = () => evaluate(`(() => {
      const probe = window.chemicalityBench;
      probe.sample();
      const {mode, elapsed, travel, shot, zoom} = probe;
      return {mode, elapsed, travel, shot, zoom};
    })()`);
    const toggle = async (open, k, code, n) => {
      await key(k, code, n, true);
      await wait(70);
      await key(k, code, n, false);
      await wait(350);
      const cursor = await evaluate('getComputedStyle(document.querySelector("#canvas")).cursor');
      if ((!(await locked()) && cursor !== 'none') !== open) throw new Error('Map toggle failed for ' + k);
    };
    await ready();
    await capture('stage-start');
    await click(110, 262);
    await wait(500);
    if (!(await locked())) throw new Error('Stage did not capture the pointer');
    await toggle(true, 'Escape', 'Escape', 27);
    await capture('stage-map');
    await toggle(false, 'Escape', 'Escape', 27);
    await toggle(true, 'm', 'KeyM', 77);
    await toggle(false, 'm', 'KeyM', 77);
    await key('w', 'KeyW', 87, true);
    await wait(3000);
    await key('w', 'KeyW', 87, false);
    await toggle(true, 'm', 'KeyM', 77);
    await capture('stage-discovery');
    await wait(1600);
    const result = await call('Runtime.evaluate', {awaitPromise: true, returnByValue: true, expression: `
      new Promise((resolve, reject) => {
        const open = indexedDB.open('vanillak.chemicality.v2:/userfs');
        open.onerror = () => reject(open.error);
        open.onsuccess = () => {
          const db = open.result;
          const files = db.transaction('FILE_DATA').objectStore('FILE_DATA');
          const keys = files.getAllKeys();
          keys.onsuccess = () => {
            const path = keys.result.find(k => k.endsWith('/chemicality-crossing-v1.json'));
            if (!path || keys.result.some(k => k.endsWith('.json') && k !== path)) {
              db.close();
              return resolve({keys: keys.result});
            }
            const read = files.get(path);
            read.onsuccess = () => {
              db.close();
              resolve({path, save: JSON.parse(new TextDecoder().decode(read.result.contents))});
            };
          };
        };
      })`});
    const {path, save} = result.result?.value ?? {};
    console.log('CROSSING WEB SAVE', save);
    if (save?.team?.join() !== 'Li' || save?.found?.join() !== 'Li' || save?.clears !== 0)
      throw new Error('Solo stage recruitment did not save');
    if (mode === 'split') return;
    if (args.squad) {
      // Preserve the IDBFS file metadata. Only replace the verified Crossing checkpoint
      // in this run's temporary --user-data-dir, after the normal recruitment check.
      const checkpoint = squadStage === 16 ? {
        clears: 15, cells: 139, gun: 0, owned: [0, 1, 2, 3], levels: [4, 4, 3, 4, 3, 3],
        found: ['Li', 'Mg', 'Ca', 'Ge', 'Ne', 'Ti', 'Pu', 'Tc', 'Rb', 'Re', 'F', 'Tb', 'Xe', 'O', 'Sr'],
        team: ['Rb', 'Re', 'Sr', 'Xe'],
        last: {stage: 14, time: 171, bonus: 166, earned: 291, kills: 51},
      } : {
        clears: 7, cells: 38, gun: 1, owned: [0, 1], levels: [3, 2, 1, 2, 1, 1],
        found: ['Li', 'Mg', 'Ca', 'Ge', 'Ne', 'Ti', 'Pu'], team: ['Ge', 'Mg', 'Ca', 'Ne'],
        last: {stage: 6, time: 145, bonus: 105, earned: 190, kills: 31},
      };
      const seeded = await call('Runtime.evaluate', {awaitPromise: true, returnByValue: true, expression: `
        new Promise((resolve, reject) => {
          const open = indexedDB.open('vanillak.chemicality.v2:/userfs');
          open.onerror = () => reject(open.error);
          open.onsuccess = () => {
            const db = open.result;
            const tx = db.transaction('FILE_DATA', 'readwrite');
            tx.oncomplete = () => { db.close(); resolve(true); };
            tx.onabort = () => { db.close(); reject(tx.error); };
            const files = tx.objectStore('FILE_DATA');
            const path = ${JSON.stringify(path)};
            const read = files.get(path);
            read.onsuccess = () => {
              if (!read.result) return tx.abort();
              const contents = new TextEncoder().encode(JSON.stringify(${JSON.stringify(checkpoint)}));
              files.put({...read.result, contents, timestamp: new Date()}, path);
            };
          };
        })`});
      if (!seeded.result?.value) throw new Error('Could not seed the squad checkpoint');
    }
    const reloadStart = performance.now();
    await call('Page.reload');
    await wait(800);
    await ready();
    if (args.squad) {
      if (shopReadyAt <= reloadStart) throw new Error(`Expected the stage ${squadStage} shop after reload`);
      console.log(`CROSSING STAGE ${squadStage} load_ms=` + Math.round(shopReadyAt - reloadStart));
      await capture(squadStage === 16 ? 'stage-glowfall-shop' : 'stage-skyfall-shop');
      if (squadStage === 16) {
        await click(546, 71);
        await capture('stage-ground');
        await click(518, 101);
        await capture('stage-flying');
      }
      await click(116, 307); // Continue from the stage shop.
    } else {
      await click(110, 262);
    }
    await wait(650);
    await capture('stage-reload');
    if (!(await locked()) || (await fieldState()).mode !== 'field') throw new Error('Crossing did not reload into play');
    if (args.combat) {
      // Keep screenshot readbacks out of the frame timing window.
      await evaluate(`window.sample = {start:performance.now(), frames:[], links:[], active:true, previousX:0};
        requestAnimationFrame(function record(t) {
          if (!sample.active) return;
          if (sample.prev) sample.frames.push(t - sample.prev);
          sample.prev = t;
          if (${!!args.squad}) {
            const x = Math.round(150 * Math.sin((t - sample.start) * Math.PI / 1000));
            document.getElementById('canvas').dispatchEvent(new MouseEvent('mousemove',
              {movementX: x - sample.previousX, bubbles: true}));
            sample.previousX = x;
          }
          requestAnimationFrame(record);
        })`);
      await key('w', 'KeyW', 87, true);
      // Skyfall's first pack is 45 m away. Run into range before aiming.
      await wait(args.squad ? 4550 : 1850);
      const mouse = (button, down, buttons) => call('Input.dispatchMouseEvent', {
        type: down ? 'mousePressed' : 'mouseReleased', button, buttons,
        x: width / 2, y: height / 2, clickCount: 1});
      await evaluate('sample.zoomFrame = sample.frames.length');
      await mouse('right', true, 2);
      await wait(250); // Let the camera zoom in before firing.
      await mouse('left', true, 3);
      await wait(1590);
      await key('w', 'KeyW', 87, false);
      if (args.squad) await key('a', 'KeyA', 65, true);
      await wait(1010);
      if (args.squad) await key('a', 'KeyA', 65, false);
      const state = await fieldState();
      console.log('CROSSING FIELD ' + JSON.stringify(state));
      if (state.mode !== 'field' || state.zoom < .95 || state.shot <= 0 || state.travel < 3 || state.elapsed < 2)
        fail('Combat sample did not include live movement and aimed fire');
      await mouse('left', false, 2);
      await mouse('right', false, 0);
      const combat = await evaluate(`(() => {
        sample.active = false;
        const aimed = sample.frames.slice(sample.zoomFrame).sort((a,b) => a-b);
        const times = sample.frames.sort((a,b) => a-b);
        const n = times.length;
        return {frames:n, p50_ms:times[Math.floor(n*.5)], p95_ms:times[Math.floor(n*.95)],
          max_ms:times[n-1], aimed_p95_ms:aimed[Math.floor(aimed.length*.95)], aimed_max_ms:aimed.at(-1),
          shader_links_ms:${!!args['trace-shaders']} ? sample.links : undefined,
          long_tasks:busy.filter(([start]) => start > sample.start)};
      })()`);
      console.log('CROSSING COMBAT ' + JSON.stringify(combat));
      if (!combat.aimed_max_ms || !(await locked())) fail('Combat sample did not finish in the field');
      if (combat.shader_links_ms?.some(t => t > 50)) fail('Slow shader link during combat');
      await capture('stage-combat');
    }
  };
  if (mode === 'stages') {
    await call('Page.navigate', {url});
    await playCrossing();
  } else {
    // Load the real release pages in the same fresh profile without dev flags.
    const origin = new URL(url).origin;
    for (const game of ['chain-reaction', 'chemicality']) {
      await call('Page.navigate', {url: origin + '/' + game + '/'});
      let ready = false;
      for (let i = 0; i < 600 && !ready; i++) {
        await wait(200);
        ready = await evaluate(`location.pathname === '/${game}/' &&
          ('${game}' === 'chemicality' ? !window.VanillaKCloudSave : !!window.VanillaKCloudSave?.available) &&
          !!document.querySelector('canvas') && !document.getElementById('loading')`);
      }
      if (!ready) throw new Error(game + ' startup failed ' + await evaluate('document.body.innerText'));
      await wait(1600);
      if (game === 'chemicality') {
        await playCrossing();
      } else {
        await capture(game + '-title');
        await click(320, 219); // Play as guest
        await wait(800);
        await capture(game + '-names');
        await click(499, 302); // BEGIN
        await wait(5400);
        await capture(game + '-start');
      }
      // Chain Reaction's guest save must survive Chemicality writing to its own database.
      const save = (await call('Runtime.evaluate', {returnByValue: true, awaitPromise: true, expression: `
        (async () => {
          const dbName = 'vanillak.chain-reaction.v2:/userfs';
          const dbs = await indexedDB.databases();
          if (!dbs.some(db => db.name === dbName)) return {missing: dbs.map(db => db.name)};
          return new Promise(resolve => {
            const open = indexedDB.open(dbName);
            open.onsuccess = () => {
              const db = open.result;
              const files = db.transaction("FILE_DATA").objectStore("FILE_DATA");
              const keys = files.getAllKeys();
              keys.onsuccess = () => {
                const path = keys.result.find(k => k.endsWith('/chain-reaction.json'));
                if (!path) { db.close(); return resolve({keys: keys.result.slice(-8)}); }
                const read = files.get(path);
                read.onsuccess = () => {
                  db.close();
                  if (!read.result) return resolve({empty: true});
                  const save = JSON.parse(new TextDecoder().decode(read.result.contents));
                  resolve({path, game: save.game, squad: save.machines?.length, route: save.route?.length});
                };
              };
            };
          });
        })()`})).result?.value;
      console.log('After starting', game, 'checking Chain Reaction', save);
      if (save?.game !== 'chain-reaction' || save.squad !== 3 || save.route !== 0)
        fail('unexpected guest save in Chain Reaction');
    }
  }
  console.log('long tasks (start ms, duration ms), last 18:', await evaluate('JSON.stringify(busy.slice(-18))'));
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
