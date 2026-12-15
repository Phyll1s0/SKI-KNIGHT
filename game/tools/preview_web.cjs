// node game/tools/preview_web.cjs /tmp/ski-preview TestMap GlacierMaze
// Requires playwright-core and Chrome. Only a headless WebGL context is used.
const { chromium } = require('playwright-core');
const { execFileSync } = require('node:child_process');
const fs = require('node:fs');
const path = require('node:path');
const os = require('node:os');
const http = require('node:http');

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
  const types = { '.js': 'application/javascript', '.html': 'text/html', '.wasm': 'application/wasm', '.png': 'image/png' };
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
    for (const entry of ['assets','scenes','autoload','scripts','tests','export_presets.cfg','image.png','image.png.import']) {
      fs.cpSync(path.join(game, entry), path.join(project, entry), { recursive: true, mode: fs.constants.COPYFILE_FICLONE });
    }
    const run = (...args) => execFileSync('godot', ['--headless', '--path', project, ...args],
      { stdio: ['ignore', 'ignore', 'inherit'] });
    await new Promise((resolve, reject) => server.once('error', reject).listen(0, '127.0.0.1', resolve));
    browser = await chromium.launch({ channel: 'chrome', headless: true, args: ['--use-angle=swiftshader'] });
    for (const map of maps) {
      fs.writeFileSync(path.join(project, 'project.godot'), config.replace(/^run\/main_scene=.*$/m, 'run/main_scene="res://scenes/maps/' + map + '.tscn"'));
      if (map === maps[0]) run('--editor', '--import');
      run('--export-release', 'Web', path.join(build, 'index.html'));
      execFileSync('godot', ['--headless', '--path', build, '--script', path.join(__dirname, 'verify_release.gd'),
        '--', path.join(build, 'index.pck')], { stdio: 'inherit' });
      const page = await browser.newPage({ viewport: { width: 1280, height: 720 } });
      const issues = [];
      page.on('pageerror', e => issues.push(String(e)));
      page.on('console', m => {
        if (process.env.SKI_WEB_DEBUG) console.log(m.text().slice(0, 320));
        if (/SCRIPT ERROR|^ERROR:/.test(m.text())) issues.push(m.text());
      });
      await page.goto('http://127.0.0.1:' + server.address().port + '/index.html?map=' + map);
      await page.waitForFunction(() => !document.querySelector('#status') || document.querySelector('#status-notice')?.textContent, null, { timeout: 60000 });
      const error = await page.evaluate(() => document.querySelector('#status-notice')?.textContent);
      if (error) throw new Error(error);
      // Let the first shader compilation and the chapter fade finish.
      await page.waitForTimeout(4200);
      const file = path.join(output, map + '.png');
      await page.locator('#canvas').screenshot({ path: file });
      await page.close();
      if (issues.length) throw new Error(issues.slice(0, 5).join('\n'));
      console.log(file);
    }
  } finally {
    if (browser) await browser.close();
    server.close();
    fs.rmSync(scratch, { recursive: true, force: true });
  }
}
preview(...process.argv.slice(2)).catch(e => { console.error(e); process.exitCode = 1; });
