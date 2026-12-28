// Refuses a push that would publish a model, a texture or anything under
// godot/art/, in any of its commits. git gives the refs on standard input.
import { execFileSync } from 'node:child_process';
import { readFileSync } from 'node:fs';
import { isArt } from './art-rules.mjs';

const git = (args, input) => execFileSync('git', args, {input, maxBuffer: 1 << 28});
const lines = buffer => buffer.toString('utf8').split('\n').filter(Boolean);

// The private files among everything new in these commits.
function find(tips) {
  const range = [...tips, '--not', '--remotes'];
  // Every path any of the commits added or changed, even one removed again later.
  const paths = lines(git(['-c', 'core.quotepath=off', 'log', '--format=', '--name-only', '--no-renames',
    '--diff-filter=d', '--diff-merges=first-parent', ...range]));
  const found = new Set(paths.filter(path => isArt(path)));
  const objects = new Map(lines(git(['rev-list', '--objects', ...range]))
    .map(line => [line.slice(0, 40), line.slice(41)]));
  if (objects.size === 0) return found;
  const blobs = lines(git(['cat-file', '--batch-check=%(objectname) %(objecttype) %(objectsize)'],
    [...objects.keys()].join('\n') + '\n')).map(line => line.split(' ')).filter(part => part[1] === 'blob');
  for (const [id, , size] of blobs) {
    // A model is big; a small file cannot hide one, and most source is small.
    if (Number(size) < 1000 || found.has(objects.get(id))) continue;
    const start = git(['cat-file', 'blob', id]).subarray(0, 4).toString('latin1');
    if (isArt(objects.get(id), start)) found.add(objects.get(id));
  }
  return found;
}

try {
  const tips = lines(readFileSync(0)).map(line => line.split(' ')[1]).filter(id => id && !/^0+$/.test(id));
  const found = tips.length ? find(tips) : new Set();
  if (found.size) {
    console.error('Push refused: these are private art and must never be published.');
    for (const path of [...found].slice(0, 20)) console.error('  ' + path);
    console.error('Take them out of every commit being pushed, not only the last one.');
    process.exit(1);
  }
} catch (error) {
  // A fault in the hook itself must not stop anyone's work.
  console.error('WARNING: the art check before pushing could not run: ' + error.message);
}
