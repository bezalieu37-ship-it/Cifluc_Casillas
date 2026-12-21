const sharp = require('sharp');
const path = require('path');

const folder = 'C:\\Users\\bezal\\DevHub\\workspace\\Cifluc_Casillas\\assets';

async function fixAdaptiveIcon() {
  const input = path.join(folder, 'adaptive-icon.png');
  
  // The adaptive icon safe zone is the inner 66% (center circle)
  // We need to scale the content down and place it on a black background
  // so the logo fits within the safe zone
  
  // Create a 1024x1024 black background
  const bg = Buffer.from(
    '<svg width="1024" height="1024"><rect width="1024" height="1024" fill="#000000"/></svg>'
  );
  
  // Read the original icon and scale it to 66% (676px) centered
  const iconSize = 676; // 66% of 1024
  const offset = (1024 - iconSize) / 2; // 174px from each edge
  
  // Resize the icon to fit within the safe zone
  const resizedIcon = await sharp(input)
    .resize(iconSize, iconSize, { fit: 'contain', background: { r: 0, g: 0, b: 0, alpha: 1 } })
    .toBuffer();
  
  // Composite the resized icon onto the black background, centered
  await sharp(bg)
    .composite([{
      input: resizedIcon,
      left: offset,
      top: offset
    }])
    .png()
    .toFile(path.join(folder, 'adaptive-icon.png'));
  
  console.log('Adaptive icon fixed! Logo scaled to 66% and centered.');
  
  // Also fix the main icon.png for Play Store
  const mainIconInput = path.join(folder, 'icon.png');
  const mainIconBg = Buffer.from(
    '<svg width="512" height="512"><rect width="512" height="512" fill="#000000"/></svg>'
  );
  
  const mainIconSize = 338; // 66% of 512
  const mainIconOffset = (512 - mainIconSize) / 2;
  
  const resizedMainIcon = await sharp(mainIconInput)
    .resize(mainIconSize, mainIconSize, { fit: 'contain', background: { r: 0, g: 0, b: 0, alpha: 1 } })
    .toBuffer();
  
  await sharp(mainIconBg)
    .composite([{
      input: resizedMainIcon,
      left: mainIconOffset,
      top: mainIconOffset
    }])
    .png()
    .toFile(path.join(folder, 'icon.png'));
  
  console.log('Main icon fixed! Logo scaled to 66% and centered.');
  
  // Also create the Play Store icon
  const playStoreIcon = await sharp(path.join(folder, 'icon.png'))
    .resize(512, 512)
    .png()
    .toFile('C:\\Users\\bezal\\Desktop\\developer-icon-512.png');
  
  console.log('Play Store icon updated!');
}

fixAdaptiveIcon().catch(e => console.error(e));
