// Run after the normal Web export. The player-facing index.html stays unchanged.
const fs = require('node:fs');
const path = require('node:path');
const directory = path.resolve(__dirname, '../build/web');
const source = fs.readFileSync(path.join(directory, 'index.html'), 'utf8');
if (!source.includes('"args":[]')) throw new Error('Unexpected Godot HTML configuration');
const html = source.replace('"args":[]', '"args":["--","--seed","1","--acceptance-log","console"]')
  .replace('<body>', '<body><button id="acceptance-focus" onclick="window.open(\'about:blank\', \'_blank\')" style="position:fixed;z-index:100;left:0;top:0;width:70px;height:28px">切出分頁</button>');
fs.writeFileSync(path.join(directory, 'acceptance.html'), html);
console.log('Prepared build/web/acceptance.html');
