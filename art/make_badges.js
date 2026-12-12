// Renders art/badges.html into mobile/assets/badges/<id>.webp (288 px, transparent; drawn as PNG, then turned into a
// lossless WebP by art/png_to_webp.py) and art/badges-preview.png (the
// sheet to look at). Run: node art/make_badges.js  (Playwright's Chromium; the brush font comes from Google Fonts)
const {chromium} = require('playwright');
const path = require('path');
const fs = require('fs');
(async () => {
  const src = 'file://' + path.join(__dirname, 'badges.html');
  const out = path.join(__dirname, '..', 'mobile', 'assets', 'badges');
  fs.mkdirSync(out, {recursive: true});
  const b = await chromium.launch();
  const p = await b.newPage({viewport: {width: 288, height: 288}});
  await p.goto(src + '?id=start');
  await p.waitForTimeout(800);
  const ids = await p.evaluate(() => window.IDS);
  for (const id of ids) {
    await p.goto(`${src}?id=${id}&px=288`);
    await p.evaluate(() => document.fonts.ready);
    await p.waitForTimeout(120);
    await p.screenshot({path: path.join(out, id + '.png'), omitBackground: true, clip: {x: 0, y: 0, width: 288, height: 288}});
  }
  const s = await b.newPage({viewport: {width: 1400, height: 1200}});
  await s.goto(src + '?sheet=1');
  await s.evaluate(() => document.fonts.ready);
  await s.waitForTimeout(300);
  await s.screenshot({path: path.join(__dirname, 'badges-preview.png'), fullPage: true});
  await b.close();
  require('child_process').execFileSync('python3', [path.join(__dirname, 'png_to_webp.py'), out], {stdio: 'inherit'});
  console.log(ids.length, 'badges written');
})();
