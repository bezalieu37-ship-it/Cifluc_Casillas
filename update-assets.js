const sharp = require('sharp');
const fs = require('fs');
const path = require('path');

const folder = 'C:\\Users\\bezal\\Desktop\\play-store-screenshots';
const input = path.join(folder, 'current-screen.png');

async function processAll() {
  // Process current screenshot
  const out1 = path.join(folder, '01-dashboard.png');
  await sharp(input)
    .resize(1080, null, { fit: 'contain', background: { r: 0, g: 0, b: 0, alpha: 1 } })
    .png()
    .toFile(out1);
  const m1 = await sharp(out1).metadata();
  console.log('01-dashboard:', m1.width + 'x' + m1.height);

  // Regenerate developer icon from app icon
  const iconInput = 'C:\\Users\\bezal\\DevHub\\workspace\\Cifluc_Casillas\\assets\\icon.png';
  if (fs.existsSync(iconInput)) {
    const outIcon = 'C:\\Users\\bezal\\Desktop\\developer-icon-512.png';
    await sharp(iconInput)
      .resize(512, 512, { fit: 'cover' })
      .png()
      .toFile(outIcon);
    const mi = await sharp(outIcon).metadata();
    const sizeKB = Math.round(fs.statSync(outIcon).size / 1024);
    console.log('Icon:', mi.width + 'x' + mi.height, sizeKB + 'KB');
  } else {
    console.log('Icon source not found:', iconInput);
  }

  // Regenerate feature graphic from header
  const headerInput = 'C:\\APPs CIFLUC\\IMAGENS DO CIFLUC\\header-original.png.png';
  if (fs.existsSync(headerInput)) {
    const outFG = 'C:\\Users\\bezal\\Desktop\\feature-graphic-1024x500.png';
    await sharp(headerInput)
      .resize(1024, 500, { fit: 'cover', position: 'centre' })
      .png({ compressionLevel: 9 })
      .toFile(outFG);
    const mfg = await sharp(outFG).metadata();
    const sizeKB = Math.round(fs.statSync(outFG).size / 1024);
    console.log('Feature Graphic:', mfg.width + 'x' + mfg.height, sizeKB + 'KB');
  } else {
    console.log('Header source not found');
  }

  // Regenerate header
  if (fs.existsSync(headerInput)) {
    const outH = 'C:\\Users\\bezal\\Desktop\\developer-header-4096x2304.png';
    await sharp(headerInput)
      .resize(4096, 2304, { fit: 'fill' })
      .png({ compressionLevel: 9, palette: true, colours: 128 })
      .toFile(outH);
    const mh = await sharp(outH).metadata();
    const sizeKB = Math.round(fs.statSync(outH).size / 1024);
    console.log('Header:', mh.width + 'x' + mh.height, sizeKB + 'KB');
  }

  console.log('ALL DONE');
}

processAll().catch(e => console.error(e));
