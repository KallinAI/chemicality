#!/usr/bin/env node
// Performance checks for the exported web build in headless Chrome on a real GPU. Run them on the
// media server (it renders on DISPLAY=:0) before a deploy; desktop and headless Godot runs miss
// WebGL shader compiles and browser input stalls.
//
//   node tools/web/browser_bench.mjs scavenge [--chapters=1,2,14]  field preparation and frame pacing
//   node tools/web/browser_bench.mjs stages                        default crossing, pointer lock, recruit and reload
//   node tools/web/browser_bench.mjs wilds                         explore, pause, return, reload and switch modes
//   node tools/web/browser_bench.mjs split                         start both games and verify their guest saves
//   node tools/web/browser_bench.mjs input                         camp, Set Out, pointer lock, walk and turn
//
// Add --combat to stages to measure walking and firing after a fresh reload.
// --captures=DIR saves PNGs. Add --webp for smaller DevTools messages at large viewport sizes.
// Options: --site=https://vanillak.games tests the live site instead of serving export/site;
// --cpu=4 throttles the CPU; --size=1280,720; --trace-shaders logs each WebGL program link over 6 ms
// with its defines. Use a fresh profile each run (the default): caches hide first-run stalls.
// Exits 0 when the mode completes without script errors or failed checks; the input mode also
// fails on any frame over 100 ms or long task once the survivor is walking.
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
if (!['scavenge', 'split', 'input', 'wilds', 'stages'].includes(mode)) {
  console.error('usage: browser_bench.mjs scavenge|split|input|wilds|stages [--chapters=1,2,14] [--site=URL] [--cpu=N] [--size=W,H] [--trace-shaders] [--combat] [--captures=DIR] [--webp]');
  process.exit(2);
}
const size = String(args.size || '1280,720');
const [width, height] = size.split(',').map(Number);
const gameArgs = {
  scavenge: ['--scavenge-performance', `--perf-chapters=${args.chapters || '2,14'}`],
  split: [],
  wilds: ['--wilds'],
  stages: [],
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
      // The scavenge mode quits the game once they finish, and Godot's audio shutdown nulls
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
    } else if (/^(PERF|COMBAT|HITCH|SHADER|WILDS|CROSSING)/.test(line)) {
      console.log(line.slice(0, 300));
    } else if (/SCRIPT ERROR|^ERROR/.test(line)) {
      fail(line.slice(0, 300));
    }
    if (/PERF complete/.test(line)) finished = true;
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
  await call('Page.addScriptToEvaluateOnNewDocument', {source: (args['trace-shaders'] ? SHADER_TRACE : '') + LONG_TASKS + (['split', 'stages'].includes(mode) ? '' : config)});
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
  if (mode === 'stages') {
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
    const toggle = async (open, k, code, n) => {
      await key(k, code, n, true);
      await wait(70);
      await key(k, code, n, false);
      await wait(350);
      const cursor = await evaluate('getComputedStyle(document.querySelector("#canvas")).cursor');
      if ((!(await locked()) && cursor !== 'none') !== open) throw new Error('Map toggle failed for ' + k);
    };
    await call('Page.navigate', {url});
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
            if (!path || keys.result.some(k => k.endsWith('/chemicality.json') || k.endsWith('/wilds-v3.json'))) {
              db.close();
              return resolve({keys: keys.result});
            }
            const read = files.get(path);
            read.onsuccess = () => {
              db.close();
              resolve(JSON.parse(new TextDecoder().decode(read.result.contents)));
            };
          };
        };
      })`});
    const save = result.result?.value;
    console.log('CROSSING WEB SAVE', save);
    if (save?.team?.join() !== 'Li' || save?.found?.join() !== 'Li' || save?.clears !== 0)
      throw new Error('Solo stage recruitment did not save');
    await call('Page.reload');
    await wait(800);
    await ready();
    await click(110, 262);
    await wait(650);
    await capture('stage-reload');
    if (!(await locked())) throw new Error('Crossing did not reload');
    if (args.combat) {
      // Keep screenshot readbacks out of the frame timing window.
      await evaluate(`window.sample = {start:performance.now(), frames:[], active:true};
        requestAnimationFrame(function record(t) {
          if (!sample.active) return;
          if (sample.prev) sample.frames.push(t - sample.prev);
          sample.prev = t;
          requestAnimationFrame(record);
        })`);
      await key('w', 'KeyW', 87, true);
      await wait(1850);
      const fire = (down) => call('Input.dispatchMouseEvent', {
        type: down ? 'mousePressed' : 'mouseReleased', button:'left', buttons: down ? 1 : 0,
        x: width / 2, y: height / 2, clickCount: 1});
      await fire(true);
      await wait(1590);
      await key('w', 'KeyW', 87, false);
      await wait(1010);
      await fire(false);
      const combat = await evaluate(`(() => {
        sample.active = false;
        const times = sample.frames.sort((a,b) => a-b);
        const n = times.length;
        return {frames:n, p50_ms:times[Math.floor(n*.5)], p95_ms:times[Math.floor(n*.95)],
          max_ms:times[n-1], long_tasks:busy.filter(([start]) => start > sample.start)};
      })()`);
      console.log('CROSSING COMBAT ' + JSON.stringify(combat));
      if (combat.frames < 1 || !(await locked())) fail('Combat sample did not finish in the field');
      await capture('stage-combat');
    }
    finished = true;
  } else if (mode === 'wilds') {
    const ready = async () => {
      for (let i = 0; i < 450 && !(await evaluate('!!window.chemicalityWildsReady')); i++) await wait(200);
      await capture('wilds-camp');
      if (!(await evaluate('!!window.chemicalityWildsReady'))) throw new Error('The Wilds never opened');
    };
    const key = (key, code, n, down) => call('Input.dispatchKeyEvent', {type: down ? 'keyDown' : 'keyUp', key, code, windowsVirtualKeyCode: n, nativeVirtualKeyCode: n});
    const locked = () => evaluate('document.pointerLockElement?.id === "canvas"');
    const tap = async (name, code, n) => {
      await key(name, code, n, true);
      await wait(55);
      await key(name, code, n, false);
    };
    const escape = () => tap('Escape', 'Escape', 27);
    const expectMap = async (open) => {
      // The map shows the cursor. Resumed play hides it even when the
      // browser can't yet recapture it after an Escape gesture.
      const cursor = await evaluate('getComputedStyle(document.querySelector("#canvas")).cursor');
      const visible = !(await locked()) && cursor !== 'none';
      if (visible !== open) throw new Error('Expected ' + (open ? 'map' : 'field') + ', cursor ' + cursor);
    };
    await call('Page.navigate', {url});
    await ready();
    await evaluate(`document.addEventListener("pointerlockerror",()=>console.log("WILDS LOCK REJECTED"));
      document.addEventListener("pointerlockchange",()=>console.log("WILDS LOCK",!!document.pointerLockElement))`);
    await click(201, 269); // Sanctuary
    await wait(250);
    await capture('wilds-journal');
    await click(552, 300); // Open the suggested species
    await wait(400);
    await capture('wilds-wildlife');
    await click(322, 30); // Habitat rewards
    await click(92, 186); // Preview Ember Basin
    await wait(250);
    await capture('wilds-habitats');
    await click(417, 301); // Back to camp
    await click(227, 196); // Choose Chalkshell
    await wait(1200);
    await click(89, 267); // Explore
    await wait(1000);
    await capture('wilds-field');
    if (!await locked()) throw new Error('Explore did not capture the pointer');
    await escape();
    await wait(200);
    await expectMap(true);
    await capture('wilds-map');
    await escape();
    await wait(800); // Longer than the old 480 ms lock timeout that reopened the map.
    await expectMap(false);
    await capture('wilds-resume');
    // The map must also toggle before any click or movement has granted capture.
    await escape();
    await wait(200);
    await expectMap(true);
    await click(405, 302);
    await wait(900);
    if (!await locked()) throw new Error('Resume did not capture the pointer');
    await tap('m', 'KeyM', 77);
    await wait(250);
    await expectMap(true);
    await tap('m', 'KeyM', 77);
    await wait(1700);
    await expectMap(false);
    if (!await locked()) throw new Error('M did not resume gameplay');
    // Some browsers consume keydown for their own pointer banner but
    // deliver the release while still holding the pointer.
    await key('Escape', 'Escape', 27, false);
    await wait(250);
    await expectMap(true);
    await escape();
    await wait(800);
    await expectMap(false);
    await escape();
    await wait(1700);
    await expectMap(true);
    await escape();
    await wait(800);
    await expectMap(false);
    // The return beam is eight metres directly behind the pilot.
    await key('s', 'KeyS', 83, true);
    await wait(1760);
    await key('s', 'KeyS', 83, false);
    await wait(2900);
    await capture('wilds-return');
    if (await locked()) throw new Error('The pilot did not return to camp');
    const journal = async () => (await call('Runtime.evaluate', {awaitPromise: true, returnByValue: true, expression: `
      new Promise((resolve, reject) => {
        const open = indexedDB.open('vanillak.chemicality.v2:/userfs');
        open.onerror = () => reject(open.error);
        open.onsuccess = () => {
          const db = open.result;
          const files = db.transaction("FILE_DATA").objectStore("FILE_DATA");
          const keys = files.getAllKeys();
          keys.onsuccess = () => {
            const path = keys.result.find(k => k.endsWith('/wilds-v3.json'));
            if (!path || keys.result.some(k => k.endsWith('/chemicality.json'))) { db.close(); return resolve({keys: keys.result}); }
            const read = files.get(path);
            read.onsuccess = () => {
              db.close();
              const save = JSON.parse(new TextDecoder().decode(read.result.contents));
              resolve({visits: save.visits, lead: save.lead, safe: save.history.at(-1)?.safe, version: save.version, won: save.won,
                reserve: save.history.at(-1)?.species, previous: keys.result.some(k => k.endsWith("/wilds-v2.json"))});
            };
          };
        };
      })`})).result?.value;
    const saved = await journal();
    console.log('WILDS WEB SAVE', saved);
    if (saved?.visits !== 1 || saved.lead !== 1 || !saved.safe || saved.version !== 3 || saved.won !== false) fail('Missing or incorrect journal after a return');
    await call('Page.reload');
    await wait(750);
    await ready();
    await capture('wilds-reload');
    if (server) {
      // This is the disposable local profile on the loopback test server.
      // Recreate a v2 player who brought home the first pearl. The v2 file
      // must still exist after the first reserve trip writes the new format.
      const fixture = await call('Runtime.evaluate', {awaitPromise: true, returnByValue: true, expression: `
        new Promise((resolve, reject) => {
          const open = indexedDB.open('vanillak.chemicality.v2:/userfs');
          open.onerror = () => reject(open.error);
          open.onsuccess = () => {
            const db = open.result;
            const tx = db.transaction("FILE_DATA", "readwrite");
            tx.oncomplete = () => { db.close(); resolve(true); };
            tx.onabort = () => reject(tx.error);
            const files = tx.objectStore("FILE_DATA");
            const keys = files.getAllKeys();
            keys.onsuccess = () => {
              const path = keys.result.find(k => k.endsWith('/wilds-v3.json'));
              if (!path) { tx.abort(); return; }
              const file = files.get(path);
              file.onsuccess = () => {
                const data = {version: 2, visits: 1, lead: 1, notes: {Mg: 1}, shelf: {'Moon pearl': 1}};
                files.put({...file.result, contents: new TextEncoder().encode(JSON.stringify(data))},
                  path.replace('wilds-v3.json', 'wilds-v2.json'));
                files.delete(path);
              };
            };
          };
        })`});
      if (!fixture.result?.value) throw new Error('Could not stage the local v2 journal');
      await call('Page.reload');
      await wait(800);
      await ready();
      await click(201, 269);
      await wait(250);
      await click(550, 300);
      await wait(350);
      await capture('wilds-reserve-guide');
      await evaluate('window.chemicalityWildsReady = false');
      await click(550, 300);
      await ready();
      await capture('wilds-reserve');
      await click(89, 267);
      await wait(1400);
      if (!await locked()) throw new Error('Reserve did not capture the pointer');
      await capture('wilds-reserve-field');
      await escape();
      await wait(200);
      await expectMap(true);
      await click(362, 113);
      await wait(250);
      await expectMap(true);
      await capture('wilds-marked-trail');
      await escape();
      await wait(850);
      await expectMap(false);
      await capture('wilds-moth-trail');
      await key('s', 'KeyS', 83, true);
      await wait(1760);
      await key('s', 'KeyS', 83, false);
      await wait(3200);
      const after = await journal();
      console.log('WILDS RESERVE SAVE', after);
      if (after?.reserve !== 'Mg' || !after.safe || !after.previous || after.visits !== 2) fail('Reserve migration or save failed');
      await capture('wilds-reserve-return');
    }
    await evaluate('window.chemicalityWildsReady = false');
    await click(575, 333); // Switch to the existing campaign
    await wait(2200);
    await capture('wilds-story');
    await click(320, 24); // Leave the campaign
    await ready();
    finished = true;
  } else if (mode === 'split') {
    // Load the real release pages in the same fresh profile without dev flags.
    const origin = new URL(url).origin;
    for (const game of ['chain-reaction', 'chemicality']) {
      await call('Page.navigate', {url: origin + '/' + game + '/'});
      let ready = false;
      for (let i = 0; i < 600 && !ready; i++) {
        await wait(200);
        ready = await evaluate(`location.pathname === '/${game}/' && !!window.VanillaKCloudSave?.available &&
          !!document.querySelector('canvas') && !document.getElementById('loading')`);
      }
      if (!ready) throw new Error(game + ' startup failed ' + await evaluate('document.body.innerText'));
      await wait(1600);
      if (game === 'chemicality') {
        for (let i = 0; i < 300 && !(await evaluate('!!window.chemicalityStagesReady')); i++) await wait(200);
        if (!(await evaluate('!!window.chemicalityStagesReady'))) throw new Error('Crossing did not load');
        await capture('chemicality-stages');
        await click(575, 333); // Story has its own guest save.
        await wait(1800);
      }
      await capture(game + '-title');
      await click(320, 219); // Play as guest
      await wait(800);
      await capture(game + '-names');
      await click(499, 302); // BEGIN
      await wait(5400);
      await capture(game + '-start');
      const readSave = async (id) => (await call('Runtime.evaluate', {returnByValue: true, awaitPromise: true, expression: `
        (async () => {
          const dbName = 'vanillak.${id}.v2:/userfs';
          const dbs = await indexedDB.databases();
          if (!dbs.some(db => db.name === dbName)) return {missing: dbs.map(db => db.name)};
          return new Promise(resolve => {
            const open = indexedDB.open(dbName);
            open.onsuccess = () => {
              const db = open.result;
              const files = db.transaction("FILE_DATA").objectStore("FILE_DATA");
              const keys = files.getAllKeys();
              keys.onsuccess = () => {
                const path = keys.result.find(k => k.endsWith('/${id}.json'));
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
      for (const id of (game === 'chemicality' ? ['chain-reaction', 'chemicality'] : [game])) {
        const save = await readSave(id);
        console.log('After starting', game, 'checking', id, save);
        if (save?.game !== id || save.squad !== 3 || save.route !== 0) fail('unexpected guest save in ' + id);
      }
    }
    finished = true;
  } else if (mode === 'input') {
    await call('Page.navigate', {url});
    const key = (k, code, keyCode, down) => call('Input.dispatchKeyEvent', {type: down ? 'keyDown' : 'keyUp', key: k, code, windowsVirtualKeyCode: keyCode, nativeVirtualKeyCode: keyCode});
    for (let i = 0; i < 400 && !hubReady; i++) await wait(150);
    if (!hubReady) throw new Error('camp never became interactive');
    await wait(450);
    await capture('camp');
    await click(325, 22); // Train
    await wait(1200);
    await capture('training');
    await click(536, 45); // Camp
    await wait(1200);
    await click(544, 330); // Survey
    await wait(500);
    await capture('survey');
    await click(499, 280); // Choose the highlighted region
    for (let i = 0; i < 400 && !fieldReady; i++) await wait(150);
    if (!fieldReady) throw new Error('the field never finished preparing');
    await wait(1500);
    await evaluate('window.clickTime=performance.now();document.addEventListener("pointerlockchange",()=>console.log("LOCK after "+Math.round(performance.now()-clickTime)+" ms"));window.pre=[];window.prev=null;requestAnimationFrame(function f(t){if(prev!==null)pre.push(t-prev);prev=t;if(pre.length<100)requestAnimationFrame(f);else console.log("ENTRY worst frame "+Math.round(Math.max(...pre))+" ms over the first 100 frames")})');
    await capture("mission");
    await click(502, 313); // the armory's deploy button
    await wait(500);
    if (await evaluate('document.pointerLockElement?.id') !== 'canvas') fail('deploy did not capture the pointer');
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
    await call('Page.navigate', {url});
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
