// Verify recorded binaries still match the sources/evidence used for acceptance.
const fs = require('node:fs');
const path = require('node:path');
const crypto = require('node:crypto');
const root = path.resolve(__dirname, '..');
const read = file => fs.readFileSync(path.join(root, file));
const json = file => JSON.parse(read(file));
const failures = [];
const check = (condition, message) => { if (!condition) failures.push(message); };
const manifest = json('docs/evidence/artifact-manifest.json');
for (const entry of manifest.files) {
  const bytes = read(entry.file);
  check(bytes.length === entry.bytes, `${entry.file}: size changed`);
  check(crypto.createHash('sha256').update(bytes).digest('hex') === entry.sha256,
    `${entry.file}: hash changed since acceptance`);
}
for (const platform of ['windows', 'chrome']) {
  const prefix = `docs/evidence/${platform}-20261105/`;
  const win = json(prefix + (platform === 'windows' ? 'normal-win-final.json' : 'normal-win.json'));
  check(win.phase === 3 && win.level === 2 && win.results.length === 3,
    `${platform}: no complete three-level win`);
  check(win.results.every((score, i) => score >= [30, 55, 80][i]),
    `${platform}: a level did not meet its goal`);
  const restart = json(prefix + (platform === 'windows' ? 'restart-final.json' : 'restart.json'));
  check(restart.phase === 1 && restart.level === 0 && restart.score === 0 &&
    restart.results.length === 0 && restart.quiver.every(arrow => arrow === 0),
    `${platform}: restart did not reset run`);
}
for (const name of ['rules', 'scene', 'windows-packed-scene', 'web-packed-scene']) {
  const file = `docs/evidence/build-${name}-verification.log`;
  check(/verification failures: 0/i.test(read(file).toString()), `${name}: missing passing verification`);
}
if (failures.length) {
  console.error(failures.join('\n'));
  process.exitCode = 1;
} else {
  console.log('Artifact hashes, both normal-speed campaigns, both restarts, and four verification logs match.');
  console.log('Windows sustained held-key focus remains open. First-player testing is optional under plan revision 3.');
}
