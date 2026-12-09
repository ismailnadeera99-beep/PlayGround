#!/usr/bin/env bash
set -euo pipefail
PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$PROJECT_DIR"
: "${CAPTURE_URL:?Set CAPTURE_URL to the exact preview URL}"
: "${CAPTURE_DIR:?Set CAPTURE_DIR to the evidence output directory}"
/usr/bin/time -p mkdir -p "$CAPTURE_DIR"
exec /usr/bin/time -p node --input-type=module - "$PROJECT_DIR" "$CAPTURE_URL" "$CAPTURE_DIR" <<'NODE'
import { createRequire } from 'node:module';
import { readFileSync } from 'node:fs';
import { join } from 'node:path';
const [project, url, output] = process.argv.slice(2);
const runtime = join(process.env.HOME, '.local/share/omgithub-playwright');
const require = createRequire(join(runtime, 'package.json'));
let browser;
let exitCode = 1;
const temporary = error => Object.assign(error, { exitCode: 75 });
try {
  const { chromium } = require('playwright');
  const captures = require(join(project, '.omgithub/scripts/wip-screenshots.cjs'));
  captures.instrument({ chromium });
  const config = JSON.parse(readFileSync(join(runtime, process.platform === 'darwin' ? 'metal.json' : 'linux.json'), 'utf8'));
  if (process.platform === 'linux') process.env.DISPLAY ||= ':' + readFileSync(join(runtime, 'display'), 'utf8').trim();
  browser = await chromium.launch({ ...config.browser.launchOptions, timeout: 30000 }).catch(temporary);
  for (const [name, width, height] of [['desktop', 1280, 900], ['mobile', 390, 844]]) {
    const page = await browser.newPage({ viewport: { width, height }, deviceScaleFactor: 1, isMobile: name === 'mobile', hasTouch: name === 'mobile' }).catch(temporary);
    page.setDefaultTimeout(30000);
    const defects = [];
    page.on('pageerror', error => defects.push(`JavaScript error: ${error.message}`));
    page.on('response', response => {
      if (response.status() >= 400 && new URL(response.url()).origin === new URL(url).origin) defects.push(`HTTP ${response.status()} for ${response.url()}`);
    });
    const response = await page.goto(url, { waitUntil: 'load', timeout: 45000 }).catch(temporary);
    if (!response?.ok()) {
      const status = response?.status();
      throw Object.assign(new Error(`Preview returned HTTP ${status ?? 'no response'}: ${url}`), {
        exitCode: !response || [408, 429, 500, 502, 503, 504].includes(status) ? 75 : 1,
      });
    }
    await page.locator('#game-shell').waitFor({ state: 'visible' });
    await page.locator('#game-canvas').waitFor({ state: 'visible' });
    await page.waitForFunction(() => {
      const canvas = document.querySelector('#game-canvas');
      if (!canvas || canvas.width < 100 || canvas.height < 100) return false;
      try { return canvas.getContext('2d').getImageData(12, 12, 1, 1).data[3] > 0; } catch { return false; }
    });
    await page.waitForFunction(() => document.fonts.status === 'loaded');
    const start = page.locator('#startBtn');
    if (await start.isVisible()) await start.click();
    await page.waitForTimeout(500);
    if (defects.length) throw new Error(`Rendered app defects: ${defects.join('; ')}`);
    try {
      await page.screenshot({ path: join(output, `final-${name}.png`), timeout: 30000 });
    } catch (error) {
      if (error.name === 'TimeoutError' || !browser.isConnected()) throw temporary(error);
      throw error;
    }
    console.log(`Captured ${name} (${width}x${height}) at ${url} -> ${join(output, `final-${name}.png`)}`);
    await page.close();
  }
  exitCode = 0;
} catch (error) {
  console.error(error);
  exitCode = error.exitCode || (error.name === 'TimeoutError' ? 1 : 1);
} finally {
  if (browser) {
    try { await browser.close(); }
    catch (error) { console.error(`Browser cleanup failed: ${error.message}`); if (exitCode === 0) exitCode = 75; }
  }
}
process.exitCode = exitCode;
NODE
