shader_type canvas_item;
// Le creature nei round del Cieco. Quando l'onda le raggiunge affiorano a puntini, fredde e quasi senza disegno, e poi svaniscono. Tra
// un'onda e l'altra, dentro la luce, resta un'ombra. Il colore con cui si disegnano non è un colore: nel rosso quanto si vedono
// comunque, chi canta o crolla; nel verde quanto sono presenti; nel blu se alla luce fanno ombra.

render_mode unshaded;

uniform vec2 center_px;
uniform float light_px;
uniform float edge_px;
uniform float burning = 1.0;
uniform float wave_s = 1000.0; // da quanto è partita l'onda
uniform float wave_px_s = 240.0; // quanto corre
uniform float reach_px; // fin dove arriva
uniform float rise_s = 0.0; // in quanto affiorano: zero, di colpo
uniform float stay_s = 0.16;
uniform float fade_s = 0.42;
uniform float peak = 1.0;
uniform bool is_soft = false; // le figure che sembrano vere, a più punti per quadretto

const vec3 COLD = vec3(0.60, 0.78, 1.0);
const vec3 SHADOW = vec3(0.035, 0.032, 0.040);
const float SHADOW_SEEN = 0.24;
const float STEPS = 8.0;
const float REACH_EDGE_PX = 10.0;

#include "day.gdshaderinc"

varying vec2 canvas_pos;
varying vec4 told;

void vertex() {
	canvas_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	told = COLOR;
}

float heard(float dist) {
	float since = wave_s - dist / wave_px_s;
	if (since < 0.0) {
		return 0.0;
	}
	float up = rise_s > 0.0 ? smoothstep(0.0, rise_s, since) : 1.0;
	float down = exp(-max(since - rise_s - stay_s, 0.0) / fade_s);
	return peak * up * down * (1.0 - smoothstep(reach_px, reach_px + REACH_EDGE_PX, dist));
}

void fragment() {
	vec4 was = texture(TEXTURE, UV);
	float dist = distance(canvas_pos, center_px);
	// I puntini stanno attaccati al disegno, o camminando brulicherebbero.
	vec2 cell = is_soft ? floor(canvas_pos) : floor(UV / TEXTURE_PIXEL_SIZE);
	float dither = bayer4(mod(cell, 4.0));
	float v = max(heard(dist), told.r);
	v = clamp(floor(v * STEPS + dither) / STEPS, 0.0, 1.0);
	float detail = dot(was.rgb / max(was.a, 0.01), vec3(0.3, 0.59, 0.11));
	vec3 cold = COLD * (0.54 + 0.20 * smoothstep(0.02, 0.5, detail));
	float shadow = told.b * SHADOW_SEEN * burning * (1.0 - smoothstep(light_px - edge_px, light_px, dist));
	COLOR = vec4(mix(SHADOW, cold, v), was.a * told.g * mix(shadow, 1.0, v));
}
