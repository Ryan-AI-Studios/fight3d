// Manhwa: inked shadows and sharp contrast.
shader_type spatial;
#define STYLE_INKED
const float STYLE_THRESHOLD = 0.3;
const float STYLE_SOFTNESS = 0.02;
const float STYLE_BRUSH = 0.012;
const vec3 STYLE_SHADOW = vec3(0.2, 0.13, 0.27);
const float STYLE_EXPOSURE = 1.02;
const float STYLE_RIM = 0.6;
const float STYLE_RIM_SOFT = 0.03;
const vec3 STYLE_RIM_COLOR = vec3(0.95, 0.78, 1.0);
const float STYLE_GLOSS = 60.0;
const vec3 STYLE_SHINE_COLOR = vec3(1.0, 0.95, 1.0);
#include "fighter.gdshaderinc"
