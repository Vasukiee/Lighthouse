shader_type canvas_item;
// Corpo di una Nemesi. Come body.gdshader si vede solo dentro la luce, ma sta sopra il bagliore, se no il nero del disegno
// diventerebbe del colore della terra e occhi e volto non si leggerebbero. Il caldo della luce lo prende da qui.

uniform vec2 center_px;
uniform float light_px;
uniform float edge_px;
uniform float burning = 1.0; // quanto resta della luce del faro, vedi ending.gd

const vec3 WARM = vec3(1.55, 1.24, 0.86);

varying vec2 canvas_pos;

void vertex() {
	canvas_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	float dist = distance(canvas_pos, center_px);
	COLOR.rgb *= mix(WARM, vec3(1.0), smoothstep(0.0, light_px, dist));
	COLOR.a *= burning * (1.0 - smoothstep(light_px - edge_px, light_px, dist));
}
