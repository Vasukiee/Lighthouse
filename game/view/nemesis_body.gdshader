shader_type canvas_item;
// Corpo di una Nemesi, o di un Calafato aggrappato al Relitto. Come body.gdshader si vede solo dentro la luce, ma sta sopra il bagliore, se no il nero del disegno
// diventerebbe del colore della terra e occhi e volto non si leggerebbero. Il caldo della luce lo prende da qui.

uniform vec2 center_px;
uniform float light_px;
uniform float edge_px;
uniform float dark_alpha = 0.0; // quanto si vede al buio
uniform float burning = 1.0; // quanto resta della luce del faro, vedi ending.gd

uniform vec3 warm = vec3(1.55, 1.24, 0.86); // quanto la luce tinge il corpo vicino al faro, vedi lamp.gd

varying vec2 canvas_pos;

void vertex() {
	canvas_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	float dist = distance(canvas_pos, center_px);
	COLOR.rgb *= mix(warm, vec3(1.0), smoothstep(0.0, light_px, dist));
	COLOR.a *= burning * mix(1.0, dark_alpha, smoothstep(light_px - edge_px, light_px, dist));
}
