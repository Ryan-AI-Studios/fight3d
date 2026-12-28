// What counts as private art, for the source check and the pre-push hook. The
// hook runs a copy of this file, so it imports nothing.
const FOLDER = /^godot\/(?:art|private)\//i;
const TYPE = /\.(?:glb|gltf|bin|obj|fbx|blend\d*|png|jpe?g|webp|tga|exr|hdr|bmp|ktx2?|dds)$/i;

// start: the first few characters of the file, so that a renamed model is still one.
export function isArt(path, start = '') {
  return FOLDER.test(path) || TYPE.test(path) || start.startsWith('glTF');
}
