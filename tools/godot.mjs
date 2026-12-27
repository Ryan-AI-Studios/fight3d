// The pinned Godot editor: download, checksum and unpack into .local/godot.
import { createHash } from 'node:crypto';
import { chmodSync, existsSync, mkdirSync, readFileSync, renameSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';
import { run } from './process.mjs';

export const VERSION = '4.8-stable';
const TARGETS = {
  'win32-x64': ['win64.exe', 'a7e86c1dcbf8a1846f5f26c3d35a2bdd222459b5fc74c52f13f4422941e38001'],
  'linux-x64': ['linux.x86_64', 'df6cc1aa1dab73ae61bfe9607a4cbcd8e9d8312f1c2792bc7234c2c3bb3b8893']
};
const hash = file => createHash('sha256').update(readFileSync(file)).digest('hex');

export async function findGodot(root, setup) {
  const target = TARGETS[process.platform + '-' + process.arch];
  if (!target) throw Error('The pinned editor is available for Windows and Linux x64 only.');
  const [suffix, digest] = target;
  const folder = join(root, '.local', 'godot', VERSION);
  const name = `Godot_v${VERSION}_${suffix}`;
  const archive = join(folder, name + '.zip');
  const windows = process.platform === 'win32';
  const godot = join(folder, windows ? name.replace('.exe', '_console.exe') : name);
  if (setup) {
    mkdirSync(folder, {recursive: true});
    if (!existsSync(archive) || hash(archive) !== digest) {
      const url = `https://github.com/godotengine/godot-builds/releases/download/${VERSION}/${name}.zip`;
      console.log('Downloading ' + url);
      const response = await fetch(url, {signal: AbortSignal.timeout(600000)});
      if (!response.ok) throw Error('Godot download failed: HTTP ' + response.status);
      writeFileSync(archive + '.part', Buffer.from(await response.arrayBuffer()));
      const got = hash(archive + '.part');
      if (got !== digest) throw Error('Godot download checksum mismatch: ' + got);
      renameSync(archive + '.part', archive);
    }
    console.log('Archive SHA-256 verified');
    // Windows ships a tar that reads zip files; the one in Git Bash does not.
    const [bin, args] = windows
      ? [join(process.env.SystemRoot, 'System32', 'tar.exe'), ['-xf', archive, '-C', folder]]
      : ['unzip', ['-qo', archive, '-d', folder]];
    const unpacked = await run(bin, args, {cwd: root});
    if (unpacked.code !== 0) throw Error('Could not unpack Godot: ' + unpacked.output);
    if (!windows) chmodSync(godot, 0o755);
  }
  if (!existsSync(godot)) throw Error('Run node tools/verify.mjs --setup first.');
  return godot;
}
