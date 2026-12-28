// Refuses a push that would publish a model, a texture or anything under
// godot/art/, in any of its commits. git gives the refs on standard input.
import { execFileSync, spawnSync } from 'node:child_process';
import { readFileSync } from 'node:fs';
import { isArt } from './art-rules.mjs';

const git = (args, input) => execFileSync('git', args, {input, maxBuffer: 1 << 28});
const lines = buffer => buffer.toString('utf8').split('\n').filter(Boolean);
// Blobs up to this size are read many to a call; a larger one only for its start.
const MOST = 1 << 26;

// The first four bytes of each [id, size] blob, by id. A blob that cannot be read
// is warned of and left out: it must not lose what was found in the others.
function starts(blobs) {
  const read = new Map();
  const small = blobs.filter(([, size]) => size <= MOST);
  for (let i = 0; i < small.length;) {
    const group = [];
    for (let total = 0; i < small.length && total + small[i][1] <= MOST; i += 1) {
      group.push(small[i][0]);
      total += small[i][1] + 100;
    }
    if (group.length === 0) group.push(small[i++][0]);
    try {
      const out = git(['cat-file', '--batch'], group.join('\n') + '\n');
      // Each answer is a line "id type size", the bytes and a newline.
      for (let at = 0; at < out.length;) {
        const end = out.indexOf(10, at);
        const [id, type, size] = out.toString('latin1', at, end).split(' ');
        if (end < 0 || type !== 'blob') break;
        read.set(id, out.toString('latin1', end + 1, end + 1 + Math.min(4, Number(size))));
        at = end + 1 + Number(size) + 1;
      }
    } catch {
      // Each of them is read by itself below.
    }
  }
  // The large ones, and any that a failed call left unread.
  for (const [id, size] of blobs.filter(([id]) => !read.has(id))) {
    // Cut off once the buffer is full: what has arrived by then holds the start.
    const out = spawnSync('git', ['cat-file', 'blob', id], {maxBuffer: 1 << 16}).stdout;
    if (out?.length || size === 0) read.set(id, out?.toString('latin1', 0, 4) ?? '');
    else console.error('WARNING: a file could not be checked for art: ' + id);
  }
  return read;
}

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
  try {
    for (const [id, start] of starts(blobs.filter(([id]) => !found.has(objects.get(id)))
      .map(([id, , size]) => [id, Number(size)]))) {
      if (isArt(objects.get(id), start)) found.add(objects.get(id));
    }
  } catch (error) {
    console.error('WARNING: the contents could not be checked for art: ' + error.message);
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
