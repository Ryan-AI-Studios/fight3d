// Source rules for the public repository. Run: node tools/check-source.mjs
import { execFileSync } from 'node:child_process';
import { existsSync, readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

export const MAX_LINES = 300;
const SIM = 'godot/sim/';
// Models, textures and the folders they are copied into never go into this repository.
const ART_FOLDER = /^godot\/(?:art|private)\//i;
const ART_TYPE = /\.(?:glb|gltf|bin|obj|fbx|blend\d*|png|jpe?g|webp|tga|exr|hdr|bmp|ktx2?|dds)$/i;

export const SECRET = new RegExp([
  '-----BEGIN (?:[A-Z]+ )*PRIVATE KEY-----', 'gh[pousr]_[A-Za-z0-9]{20,}', 'github_pat_[A-Za-z0-9_]{30,}',
  'AIza[A-Za-z0-9_-]{30,}', 'AKIA[A-Z0-9]{16}', '\\bsk-[A-Za-z0-9_-]{24,}', '\\bxox[abprs]-[A-Za-z0-9-]{10,}',
  '\\bhf_[A-Za-z0-9]{30,}', '\\bmsy_[A-Za-z0-9]{20,}'
].join('|'));

// Everything the simulation may not touch, matched against code without comments or text.
const SIM_RULES = [
  ['float literal', /(?<![\w.])(?:\d[\d_]*\.(?:\d[\d_]*)?(?:[eE][+-]?\d+)?|\.\d[\d_]*|\d[\d_]*[eE][+-]?\d+)/],
  ['float type', /\b(?:float|Vector[234]|Transform[23]D|Basis|Quaternion|Rect2|AABB|Plane|Projection|Color8?|PackedColorArray|PackedFloat(?:32|64)Array|PackedVector[234]Array|PI|TAU|INF|NAN)\b/],
  ['float math', /(?<![.\w])(?:a?sinh?|a?cosh?|a?tanh?|atan2|sqrt|pow|exp|log|lerp(?:_angle|f)?|inverse_lerp|remap|smoothstep|ease|move_toward|rotate_toward|angle_difference|pingpong|cubic_interpolate\w*|bezier_\w+|wrapf|absf|signf|clampf|minf|maxf|floor[fi]?|ceil[fi]?|round[fi]?|snapped[fi]?|is_nan|is_inf|is_finite|step_decimals|fmod|fposmod|is_equal_approx|is_zero_approx|linear_to_db|db_to_linear|deg_to_rad|rad_to_deg)\s*\(/],
  // The engine works a power out in decimals, even between whole numbers.
  ['power', /\*\*/],
  ['randomness', /(?<![.\w])(?:randomize|rand[if](?:_range)?|randfn|rand_from_seed|seed)\b|\bRandomNumberGenerator\b|\.(?:shuffle|pick_random)\s*\(/],
  ['engine service', /\b(?:Input|InputMap|Time|OS|Engine|DisplayServer|RenderingServer|PhysicsServer[23]D|AudioServer|ProjectSettings|Performance|ClassDB)\b/],
  ['file access', /\b(?:FileAccess|DirAccess|ResourceLoader|ResourceSaver|ConfigFile)\b|(?<![.\w])load\s*\(/],
  ['scene node', /\$|\bget_(?:node|tree|viewport|parent)\b|\bNode(?:2D|3D)?\b|\bSceneTree\b/]
];

// A backslash takes the next character with it, so \""" does not end a long string.
const TOKENS = /"""(?:\\[\s\S]|(?!""")[^\\])*"""|'''(?:\\[\s\S]|(?!''')[^\\])*'''|"(?:\\(?:\r\n|[\s\S])|[^"\\\n])*"|'(?:\\(?:\r\n|[\s\S])|[^'\\\n])*'|#[^\n]*/g;
const blank = text => text.replace(/[^\n]/g, ' ');
// Both keep every character's position, so offsets and line numbers match the source.
const codeOnly = source => source.replace(TOKENS, blank);
const withoutComments = source => source.replace(TOKENS, text => text.startsWith('#') ? blank(text) : text);

export function checkSim(path, source) {
  const errors = [];
  const stripped = codeOnly(source);
  const code = stripped.split('\n');
  for (const [i, line] of code.entries()) {
    for (const [name, rule] of SIM_RULES) {
      const found = rule.exec(line);
      if (found) errors.push(`${path}:${i + 1}: ${name} in the simulation: ${found[0].trim()}`);
    }
  }
  // The only outside code the simulation may name is other simulation files. The keyword is
  // found in code alone; what follows it keeps its quoted path but not its comments.
  const quoted = withoutComments(source);
  for (const found of stripped.matchAll(/\b(preload|extends)\b/g)) {
    const rest = quoted.slice(found.index + found[0].length);
    const allowed = found[1] === 'preload'
      ? /^\s*\(\s*(["'])res:\/\/sim\/(?![^"'\n]*\.\.)[^"'\n]*\1\s*,?\s*\)/
      : /^[ \t]+(?:RefCounted\b|(["'])res:\/\/sim\/(?![^"'\n]*\.\.)[^"'\n]*\1)/;
    if (!allowed.test(rest)) {
      const line = source.slice(0, found.index).split('\n').length;
      errors.push(`${path}:${line}: simulation may only ${found[1]} res://sim/ files`);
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
    if (ART_FOLDER.test(path) || ART_TYPE.test(path) || source.startsWith('glTF')) {
      errors.push(`${path}: private art must not be committed`);
    }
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
