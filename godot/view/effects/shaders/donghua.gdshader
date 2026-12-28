// Donghua: soft painterly tones, a silky shine, a soft rim.
shader_type spatial;
#define STYLE_PAINTED
const float STYLE_THRESHOLD = 0.08;
const float STYLE_SOFTNESS = 0.24;
const float STYLE_BRUSH = 0.12;
const vec3 STYLE_SHADOW = vec3(0.34, 0.45, 0.5);
const float STYLE_EXPOSURE = 0.9;
const float STYLE_RIM = 0.7;
const float STYLE_RIM_SOFT = 0.28;
const vec3 STYLE_RIM_COLOR = vec3(1.0, 0.92, 0.72);
const float STYLE_GLOSS = 18.0;
const vec3 STYLE_SHINE_COLOR = vec3(0.95, 0.98, 0.9);
#include "fighter.gdshaderinc"
