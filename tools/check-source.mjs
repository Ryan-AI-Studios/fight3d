// Source rules for the public repository. Run: node tools/check-source.mjs
import { execFileSync } from 'node:child_process';
import { existsSync, readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

export const MAX_LINES = 300;
const SIM = 'godot/sim/';

export const SECRET = new RegExp([
  '-----BEGIN (?:[A-Z]+ )*PRIVATE KEY-----', 'gh[pousr]_[A-Za-z0-9]{20,}', 'github_pat_[A-Za-z0-9_]{30,}',
  'AIza[A-Za-z0-9_-]{30,}', 'AKIA[A-Z0-9]{16}', '\\bsk-[A-Za-z0-9_-]{24,}', '\\bxox[abprs]-[A-Za-z0-9-]{10,}',
  '\\bhf_[A-Za-z0-9]{30,}', '\\bmsy_[A-Za-z0-9]{20,}'
].join('|'));

// Everything the simulation may not touch, matched against code without comments or text.
const SIM_RULES = [
  ['float literal', /(?<![\w.])(?:\d[\d_]*\.(?:\d[\d_]*)?(?:[eE][+-]?\d+)?|\.\d[\d_]*|\d[\d_]*[eE][+-]?\d+)/],
  ['float type', /\b(?:float|Vector[234]|Transform[23]D|Basis|Quaternion|Rect2|AABB|Plane|Projection|Color|PackedFloat(?:32|64)Array|PackedVector[234]Array|PI|TAU|INF|NAN)\b/],
  ['float math', /(?<![.\w])(?:sinh?|cosh?|tanh?|asin|acos|atan2?|sqrt|pow|exp|log|lerp(?:_angle)?|fmod|fposmod|deg_to_rad|rad_to_deg)\s*\(/],
  ['randomness', /\b(?:rand\w*|seed|RandomNumberGenerator)\s*(?:\(|\.|$)|\.(?:shuffle|pick_random)\s*\(/],
  ['engine service', /\b(?:Input|InputMap|Time|OS|Engine|DisplayServer|RenderingServer|PhysicsServer[23]D|AudioServer|ProjectSettings|Performance)\b/],
  ['file access', /\b(?:FileAccess|DirAccess|ResourceLoader|ResourceSaver|ConfigFile)\b|(?<![.\w])load\s*\(/],
  ['scene node', /\$|\bget_(?:node|tree|viewport|parent)\b|\bNode(?:2D|3D)?\b|\bSceneTree\b|^\s*(?:class\s+\w+\s+)?extends\s+(?!RefCounted\b)[A-Za-z]/]
];

// Comments and quoted text become spaces, so line numbers stay true.
function codeOnly(source) {
  return source.replace(/"""[\s\S]*?"""|'''[\s\S]*?'''|"(?:\\.|[^"\\\n])*"|'(?:\\.|[^'\\\n])*'|#[^\n]*/g,
    text => text.replace(/[^\n]/g, ' '));
}

export function checkSim(path, source) {
  const errors = [];
  const code = codeOnly(source).split('\n');
  const raw = source.split('\n');
  for (const [i, line] of code.entries()) {
    for (const [name, rule] of SIM_RULES) {
      const found = rule.exec(line);
      if (found) errors.push(`${path}:${i + 1}: ${name} in the simulation: ${found[0].trim()}`);
    }
    // The only outside code the simulation may name is other simulation files.
    if (/\b(?:preload|extends)\b/.test(line)) {
      for (const [, target] of raw[i].matchAll(/(?:preload\s*\(\s*|extends\s+)["']([^"']*)["']/g)) {
        if (!target.startsWith('res://sim/') || target.includes('..')) {
          errors.push(`${path}:${i + 1}: simulation may only load res://sim/ files: ${target}`);
        }
      }
    }
  }
  return errors;
}

export function lineCount(source) {
  return source ? source.split('\n').length - (source.endsWith('\n') ? 1 : 0) : 0;
}

// files: Map of repository path to text.
export function checkFiles(files) {
  const errors = [];
  for (const [path, source] of files) {
    if (/\.(?:glb|fbx|blend\d*)$/i.test(path)) errors.push(`${path}: private art type must not be committed`);
    if (SECRET.test(source)) errors.push(`${path}: looks like a token or private key`);
    if (/\.(?:gd|mjs)$/.test(path) && lineCount(source) > MAX_LINES) {
      errors.push(`${path}: ${lineCount(source)} lines; split by responsibility below ${MAX_LINES}`);
    }
    if (path.startsWith(SIM)) {
      if (path.endsWith('.gd')) errors.push(...checkSim(path, source));
      else if (!path.endsWith('.gd.uid')) errors.push(`${path}: only GDScript belongs in the simulation`);
    }
  }
  return errors;
}

// Committed files plus new ones that are not ignored.
export function repositoryFiles(root) {
  const names = execFileSync('git', ['ls-files', '-z', '--cached', '--others', '--exclude-standard'],
    {cwd: root, encoding: 'utf8'}).split('\0').filter(Boolean);
  return new Map(names.filter(name => existsSync(resolve(root, name)))
    .map(name => [name, readFileSync(resolve(root, name), 'utf8')]));
}

if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  const files = repositoryFiles(fileURLToPath(new URL('../', import.meta.url)));
  const errors = checkFiles(files);
  for (const error of errors) console.error('FAIL ' + error);
  console.log(`Source checks: ${files.size} files, ${errors.length} failures`);
  process.exitCode = errors.length ? 1 : 0;
}
