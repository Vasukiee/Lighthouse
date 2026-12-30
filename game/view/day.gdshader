shader_type canvas_item;
// Ciò che si vede solo quando arriva il giorno: compare insieme alla terra che ha sotto, vedi fog.gdshader.

uniform vec2 center_px;
uniform float day = 0.0;

const float GRAIN_PX = 2.0;
const float NUDGE_PX = 0.01;

#include "day.gdshaderinc"

varying vec2 canvas_pos;

void vertex() {
	canvas_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 cell = floor((canvas_pos - center_px + NUDGE_PX) / GRAIN_PX);
	COLOR.a *= daylight(day, (cell + 0.5) * GRAIN_PX, bayer4(cell));
}
