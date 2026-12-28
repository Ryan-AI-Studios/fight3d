// Anime: two hard tones, a clean rim.
shader_type spatial;
const float STYLE_THRESHOLD = 0.12;
const float STYLE_SOFTNESS = 0.008;
const float STYLE_BRUSH = 0.0;
const vec3 STYLE_SHADOW = vec3(0.34, 0.36, 0.56);
const float STYLE_EXPOSURE = 0.92;
const float STYLE_RIM = 0.66;
const float STYLE_RIM_SOFT = 0.02;
const vec3 STYLE_RIM_COLOR = vec3(0.75, 0.85, 1.0);
const float STYLE_GLOSS = 40.0;
const vec3 STYLE_SHINE_COLOR = vec3(0.9, 0.93, 1.0);
#include "fighter.gdshaderinc"
