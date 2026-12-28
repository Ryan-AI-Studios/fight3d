// Refuses a push that would publish a model, a texture or anything under
// godot/art/, in any of its commits. git gives the refs on standard input.
import { execFileSync, spawnSync } from 'node:child_process';
import { readFileSync } from 'node:fs';
import { isArt } from './art-rules.mjs';

const git = (args, input) => execFileSync('git', args, {input, maxBuffer: 1 << 28});
const lines = buffer => buffer.toString('utf8').split('\n').filter(Boolean);
// Blobs up to this size are read many to a call; a larger one only for its start.
const MOST = 1 << 26;

// The first four bytes of each [id, size] blob, by id. One that cannot be read
// that far is left out, and reading goes on to the others.
function starts(blobs) {
  const read = new Map();
  const enough = (start, size) => start.length >= Math.min(4, size);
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
        const start = out.toString('latin1', end + 1, end + 1 + Math.min(4, Number(size)));
        if (enough(start, Number(size))) read.set(id, start);
        at = end + 1 + Number(size) + 1;
      }
    } catch {
      // Each of them is read by itself below.
    }
  }
  // The large ones, and any that a call for many left unread.
  for (const [id, size] of blobs.filter(([id]) => !read.has(id))) {
    // Cut off once the buffer is full: what has arrived by then holds the start.
    const out = spawnSync('git', ['cat-file', 'blob', id], {maxBuffer: 1 << 16}).stdout;
    const start = out?.toString('latin1', 0, 4) ?? '';
    if (enough(start, size)) read.set(id, start);
  }
  return read;
}

// [id, type, size] of each object. A type that cannot be told is "unreadable".
function kinds(ids) {
  try {
    return lines(git(['cat-file', '--batch-check=%(objectname) %(objecttype) %(objectsize)'],
      ids.join('\n') + '\n')).map(line => line.split(' '));
  } catch {
    // One broken object ends the call for all of them, so ask for each.
    const ask = (flag, id) => {
      const out = spawnSync('git', ['cat-file', flag, id]);
      return out.status === 0 ? out.stdout.toString('utf8').trim() : '';
    };
    return ids.map(id => {
      const [type, size] = [ask('-t', id), ask('-s', id)];
      return type && size ? [id, type, size] : [id, 'unreadable'];
    });
  }
}

// The private files among everything new in these commits, and the files that
// could not be checked.
function find(tips) {
  const range = [...tips, '--not', '--remotes'];
  // Every path any of the commits added or changed, even one removed again later.
  const paths = lines(git(['-c', 'core.quotepath=off', 'log', '--format=', '--name-only', '--no-renames',
    '--diff-filter=d', '--diff-merges=first-parent', ...range]));
  const found = new Set(paths.filter(path => isArt(path)));
  const unchecked = new Set();
  const objects = new Map(lines(git(['rev-list', '--objects', ...range]))
    .map(line => [line.slice(0, 40), line.slice(41)]));
  if (objects.size === 0) return {found, unchecked};
  const named = id => objects.get(id) || id;
  const all = kinds([...objects.keys()]);
  for (const [id, type] of all) {
    if (type === 'unreadable' || type === 'missing') unchecked.add(named(id));
  }
  const blobs = all.filter(([id, type]) => type === 'blob' && !found.has(objects.get(id)))
    .map(([id, , size]) => [id, Number(size)]);
  const read = starts(blobs);
  for (const [id] of blobs) {
    if (!read.has(id)) unchecked.add(named(id));
    else if (isArt(objects.get(id), read.get(id))) found.add(objects.get(id));
  }
  return {found, unchecked};
}

function list(title, paths) {
  if (paths.size === 0) return;
  console.error(title);
  for (const path of [...paths].slice(0, 20)) console.error('  ' + path);
}

// Whatever cannot be checked is refused: published art cannot be taken back.
const HOW = 'Mend the repository (git fsck names broken objects) and push again. Only after\n'
  + 'looking at every file being pushed and finding no art: git push --no-verify.';
try {
  const tips = lines(readFileSync(0)).map(line => line.split(' ')[1]).filter(id => id && !/^0+$/.test(id));
  if (tips.length) {
    const {found, unchecked} = find(tips);
    list('Push refused: these are private art and must never be published.', found);
    if (found.size) console.error('Take them out of every commit being pushed, not only the last one.');
    list('Push refused: these could not be checked for art.', unchecked);
    if (unchecked.size) console.error(HOW);
    if (found.size || unchecked.size) process.exit(1);
  }
} catch (error) {
  console.error('Push refused: the art check could not run: ' + error.message);
  console.error(HOW);
  process.exit(1);
}
