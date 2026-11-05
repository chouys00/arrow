const fs = require('node:fs');
const path = require('node:path');
const crypto = require('node:crypto');
const root = path.resolve(__dirname, '..');
const files = ['project.godot', 'main.tscn', 'export_presets.cfg',
  ...fs.readdirSync(path.join(root, 'game')).filter(x => x.endsWith('.gd')).map(x => 'game/' + x),
  'build/windows/Windstring.exe', 'build/web/index.pck', 'build/web/index.js', 'build/web/index.wasm'];
const manifest = {createdAt: new Date().toISOString(), engine:'4.7.1.stable.official.a13da4feb', files:files.map(file => {
  const bytes = fs.readFileSync(path.join(root, file));
  return {file, bytes:bytes.length, sha256:crypto.createHash('sha256').update(bytes).digest('hex')};
})};
const evidence = path.join(root, 'docs/evidence');
fs.mkdirSync(evidence, {recursive:true});
fs.writeFileSync(path.join(evidence, 'artifact-manifest.json'), JSON.stringify(manifest, null, 2) + '\n');
for (const file of ['build/rules-verification.log','build/scene-verification.log',
  'build/windows/packed-scene-verification.log','build/web/packed-scene-verification.log']) {
  fs.copyFileSync(path.join(root,file),path.join(evidence,file.replaceAll('/','-')));
}
// Keep state transitions in durable evidence rather than thousands of identical frames.
for (const file of ['normal-win.jsonl','focus-and-resize.jsonl']) {
  const full = path.join(evidence,'windows-20261105',file);
  if (!fs.existsSync(full)) continue;
  const rows = fs.readFileSync(full,'utf8').trim().split('\n').map(JSON.parse);
  let previous;
  const transitions = rows.filter(row => {
    const key = JSON.stringify([row.phase,row.level,row.score,row.focused,row.archer_y,row.axis,row.selected,row.quiver,row.shot]);
    if (key === previous) return false;
    previous = key;
    return true;
  });
  fs.writeFileSync(full, transitions.map(x=>JSON.stringify(x)).join('\n')+'\n');
}
console.log('Recorded source and artifact hashes, verification logs, and state transitions.');
