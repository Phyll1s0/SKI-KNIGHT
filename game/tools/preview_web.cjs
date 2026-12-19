// node game/tools/preview_web.cjs /tmp/ski-preview TestMap GlacierMaze
// Requires playwright-core and Chrome. Only a headless WebGL context is used.
const { chromium } = require('playwright-core');
const { execFileSync } = require('node:child_process');
const fs = require('node:fs');
const path = require('node:path');
const os = require('node:os');
const http = require('node:http');

// These are scenery subtrees, not playable roots. Use the real map's spawn,
// camera and rider, including normal scene-path-based room registration.
const sections = new Map([
  ['GlacierWeighhouse', ['GlacierMaze', 1440, 630, 'glacier_weighhouse']],
  ['EastCirque', ['GlacierMaze', 5120, 940, 'cirque_bivouac']],
  ['SurveyLake', ['BlizzardHighlands', 5340, 860, 'gauge_basin']],
  ['UnderIceWorks', ['IceCave', 1740, 1500, 'buried_river']],
  ['ChainFoundry', ['IceCave', 4930, 1606, 'die_bed']],
]);

async function captureScene(page, issues, map) {
  let failure;
  // A cleared WebGL surface is a valid PNG. Check the composited screenshot,
  // not the WebGL drawing buffer (which can be discarded after presentation).
  for (let attempt = 0; attempt < 6; attempt++) {
    await page.waitForTimeout(attempt === 0 ? 4200 : 1400);
    if (issues.length) throw new Error(issues.slice(0, 5).join('\n'));
    const png = await page.locator('#canvas').screenshot();
    failure = await page.evaluate(async ({ data, map }) => {
      const image = new Image();
      image.src = 'data:image/png;base64,' + data;
      await image.decode();
      const ctx = new OffscreenCanvas(64, 36).getContext('2d');
      ctx.drawImage(image, 0, 0, 64, 36);
      const pixels = new Uint32Array(ctx.getImageData(0, 0, 64, 36).data.buffer);
      if (new Set(pixels).size <= 64) return 'Canvas stayed blank after loading';
      if (map === 'IceCave') {
        // At the western spawn the far right should contain neither scenery
        // nor flakes. Sample the presented frame, not just the shader tint.
        const pool = new Uint32Array(ctx.getImageData(3, 11, 17, 15).data.buffer);
        if (new Set(pool).size < 48) return 'Cave rider and slope are obscured';
        const w = Math.floor(image.width / 6), h = Math.floor(image.height / 2);
        const far = new OffscreenCanvas(w, h).getContext('2d');
        far.drawImage(image, image.width - w, Math.floor(h / 2), w, h, 0, 0, w, h);
        const strip = far.getImageData(0, 0, w, h).data;
        for (let i = 0; i < strip.length; i += 4) {
          if (strip[i] || strip[i + 1] || strip[i + 2]) return 'Light outside the cave entrance';
        }
      }
      return null;
    }, { data: png.toString('base64'), map });
    if (!failure) return png;
  }
  throw new Error(failure);
}

async function preview(output, ...maps) {
  if (!output || !maps.length || maps.some(m => !/^[A-Za-z0-9_]+$/.test(m))) {
    throw new Error('Expected an output directory and map names');
  }
  const game = path.resolve(__dirname, '..');
  for (const map of maps) fs.accessSync(path.join(game, 'scenes/maps', map + '.tscn'));
  fs.mkdirSync(output, { recursive: true });
  const scratch = fs.mkdtempSync(path.join(os.tmpdir(), 'ski-web-'));
  const build = path.join(scratch, 'web');
  const project = path.join(scratch, 'game');
  const types = { '.js': 'application/javascript', '.html': 'text/html', '.wasm': 'application/wasm', '.png': 'image/png', '.json': 'application/manifest+json' };
  const server = http.createServer((req, res) => {
    const url = new URL(req.url, 'http://localhost');
    const name = path.basename(url.pathname);
    const file = path.join(build, name);
    if (!/^index[.][a-z0-9.-]+$/i.test(name) || !fs.existsSync(file)) {
      res.writeHead(404).end();
      return;
    }
    res.setHeader('Content-Type', types[path.extname(name)] || 'application/octet-stream');
    res.setHeader('Content-Length', fs.statSync(file).size);
    fs.createReadStream(file).pipe(res);
  });
  let browser;
  try {
    // Official Web templates reject command-line scene overrides. Isolate
    // the main-scene change, imports and exported files from the worktree.
    fs.mkdirSync(build);
    fs.mkdirSync(project);
    const config = fs.readFileSync(path.join(game, 'project.godot'), 'utf8');
    for (const entry of ['assets','scenes','autoload','scripts','tests','tools/export','export_presets.cfg','image.png','image.png.import']) {
      fs.cpSync(path.join(game, entry), path.join(project, entry), { recursive: true, mode: fs.constants.COPYFILE_FICLONE });
    }
    if (maps.some(m => sections.has(m))) {
      fs.writeFileSync(path.join(project, 'PreviewSpawn.gd'), `extends Node
func _enter_tree() -> void:
    get_tree().node_added.connect(_place)

func _place(node: Node) -> void:
    if node is Marker2D and node.name == &"DefaultSpawn" and node.get_parent().get_parent() == get_tree().root:
        node.position = ProjectSettings.get_setting("application/preview_spawn")
        # The player records its starting height in _ready, before BaseMap places it.
        node.get_parent().get_node("Player").position = node.position
        get_tree().node_added.disconnect(_place)

# Freeze on contact, before a downhill slide can change the room or the map.
func _physics_process(_delta: float) -> void:
    var scene := get_tree().current_scene
    if not scene: return
    var rider := scene.get_node_or_null("Player") as CharacterBody2D
    if not rider or not rider.is_on_floor(): return
    var camera := rider.get_node("Camera2D") as Camera2D
    camera.reset_smoothing()
    camera.force_update_scroll()
    set_physics_process(false)
    # Allow the cave light and other screen-space effects to see the new camera.
    await RenderingServer.frame_post_draw
    scene.process_mode = Node.PROCESS_MODE_DISABLED
    print("PREVIEW_ROOM:", get_node("/root/GameManager").current_room_id)
`);
    }
    const run = (...args) => execFileSync('godot', ['--headless', '--path', project, ...args],
      { stdio: ['ignore', 'ignore', 'inherit'] });
    await new Promise((resolve, reject) => server.once('error', reject).listen(0, '127.0.0.1', resolve));
    browser = await chromium.launch({ channel: 'chrome', headless: true, args: ['--use-angle=swiftshader'] });
    for (const [i, map] of maps.entries()) {
      const [host, x, y, room] = sections.get(map) || [map];
      let settings = config.replace(/^run\/main_scene=.*$/m, 'run/main_scene="res://scenes/maps/' + host + '.tscn"');
      if (host !== map) {
        settings = settings.replace('[autoload]', `preview_spawn=Vector2(${x}, ${y})\n\n[autoload]\nPreviewSpawn="*res://PreviewSpawn.gd"`);
      }
      fs.writeFileSync(path.join(project, 'project.godot'), settings);
      if (i === 0) run('--editor', '--import');
      run('--export-release', 'Web', path.join(build, 'index.html'));
      execFileSync('godot', ['--headless', '--path', build, '--script', path.join(__dirname, 'verify_release.gd'),
        '--', path.join(build, 'index.pck')], { stdio: 'inherit' });
      const page = await browser.newPage({ viewport: { width: 1280, height: 720 } });
      const issues = [];
      let reached;
      page.on('pageerror', e => issues.push(String(e)));
      page.on('console', m => {
        if (m.text().startsWith('PREVIEW_ROOM:')) reached = m.text().slice('PREVIEW_ROOM:'.length);
        if (room && m.text().startsWith('[PlayerDamage]')) issues.push(m.text());
        if (process.env.SKI_WEB_DEBUG) console.log(m.text().slice(0, 320));
        if (/SCRIPT ERROR|^ERROR:|Web sample rack unavailable/.test(m.text())) issues.push(m.text());
      });
      await page.goto('http://127.0.0.1:' + server.address().port + '/index.html?map=' + map);
      await page.waitForFunction(() => !document.querySelector('#status') || document.querySelector('#status-notice')?.textContent, null, { timeout: 120000 });
      const error = await page.evaluate(() => document.querySelector('#status-notice')?.textContent);
      if (error) throw new Error(error);
      await page.waitForFunction(() => window.installTrailMix?.installed?.context.state !== 'closed'
        && !!window.installTrailMix?.installed, null, { timeout: 10000 });
      if (i === 0) {
        const icons = await page.evaluate(async () => {
          const manifest = document.querySelector('link[rel="manifest"]');
          const { icons } = await (await fetch(manifest.href)).json();
          return Promise.all(icons.map(async icon => {
            const image = new Image();
            image.src = icon.src;
            await image.decode();
            const size = image.naturalWidth + 'x' + image.naturalHeight;
            if (size !== icon.sizes) throw new Error('Unexpected icon dimensions: ' + size);
            return size;
          }));
        });
        for (const size of ['144x144', '180x180', '512x512']) {
          if (!icons.includes(size)) throw new Error('Missing web icon: ' + size);
        }
      }
      const file = path.join(output, map + '.png');
      const png = await captureScene(page, issues, map);
      await page.close();
      if (room && room !== reached) throw new Error(`${map}: expected ${room}, got ${reached || 'no landing'}`);
      if (issues.length) throw new Error(issues.slice(0, 5).join('\n'));
      fs.writeFileSync(file, png);
      console.log(file);
    }
  } finally {
    if (browser) await browser.close();
    server.close();
    fs.rmSync(scratch, { recursive: true, force: true });
  }
}
preview(...process.argv.slice(2)).catch(e => { console.error(e); process.exitCode = 1; });
