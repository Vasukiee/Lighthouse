shader_type canvas_item;
// Corpo di un nemico: si vede solo dentro la luce del faro. Le mani che lo tengono si vedono un po' anche fuori.

uniform vec2 center_px;
uniform float light_px;
uniform float edge_px;
uniform float dark_alpha = 0.0; // quanto si vede al buio
uniform float burning = 1.0; // quanto resta della luce del faro, vedi ending.gd

// Coordinate del canvas: FRAGCOORD sul telefono è in pixel fisici.
varying vec2 canvas_pos;

void vertex() {
	canvas_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	COLOR.a *= burning * mix(1.0, dark_alpha, smoothstep(light_px - edge_px, light_px, distance(canvas_pos, center_px)));
}
