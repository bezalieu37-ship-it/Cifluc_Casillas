const sharp = require('sharp');
const fs = require('fs');
const folder = 'C:\\Users\\bezal\\Desktop\\play-store-screenshots';

async function process() {
  const files = fs.readdirSync(folder).filter(f => f.match(/^\d+-/));
  const nextNum = String(files.length + 1).padStart(2, '0');
  
  const out = folder + '\\' + nextNum + '-screenshot.png';
  await sharp(folder + '\\current-screen.png')
    .resize(1080, null, { fit: 'contain', background: { r: 0, g: 0, b: 0, alpha: 1 } })
    .png()
    .toFile(out);
  
  const m = await sharp(out).metadata();
  const kb = Math.round(fs.statSync(out).size / 1024);
  console.log('Saved: ' + nextNum + '-screenshot.png (' + m.width + 'x' + m.height + ') ' + kb + 'KB');
}
process();
