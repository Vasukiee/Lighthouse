shader_type canvas_item;
// Il fondo dei titoli di coda: la notte, le stelle, e in basso il mare visto da riva, con le stesse onde del gioco. Per
// l'ultima riga si accende una luce lontana, che si riflette sull'acqua. Niente lampeggia.
render_mode unshaded;

uniform vec2 size_px;
// Dove finisce il cielo.
uniform float horizon_px;
// Dove sta l'ultima riga: lì non ci sono stelle, che accanto alle lettere sembrerebbero punti.
uniform vec2 last_px;
uniform vec3 deep : source_color;
uniform vec3 wave : source_color;
uniform sampler2D sea_pattern : filter_nearest, repeat_enable;
uniform float sea_drift;
// La luce lontana, da 0 a 1.
uniform float glow : hint_range(0.0, 1.0) = 0.0;

const float GRAIN_PX = 2.0;
const float SEA_CELLS = 256.0;
const float SWELL_STEPS = 16.0;
const vec3 NIGHT = vec3(0.020, 0.027, 0.040);
const vec3 HAZE = vec3(0.050, 0.070, 0.092);
const vec3 STAR = vec3(0.30, 0.36, 0.40);
const vec3 WARM = vec3(0.949, 0.706, 0.361);
const float HAZE_CELLS = 70.0;
const float STARS = 0.0009;
// Il chiarore attorno alla luce, e quanto è largo il riflesso all'orizzonte e a riva, in quadretti.
const float HALO_CELLS = 30.0;
const vec2 PATH_CELLS = vec2(3.0, 34.0);

varying vec2 place;

void vertex() {
	place = VERTEX;
}

float hash(vec2 cell) {
	vec3 p = fract(vec3(cell.xyx) * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

// Retino 4×4, da 0 a 1.
float threshold(ivec2 p) {
	const int PATTERN[16] = {0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5};
	return (float(PATTERN[p.y % 4 * 4 + p.x % 4]) + 0.5) / 16.0;
}

void fragment() {
	vec2 cell = floor(place / GRAIN_PX);
	float dots = threshold(ivec2(cell));
	float row = cell.y - floor(horizon_px / GRAIN_PX);
	float aside = cell.x + 0.5 - floor(size_px.x / GRAIN_PX * 0.5);
	vec3 colour;
	if (row < 0.0) {
		float haze = clamp(1.0 + row / HAZE_CELLS, 0.0, 1.0);
		colour = mix(NIGHT, HAZE, floor(haze * haze * 6.0 + dots) / 6.0);
		bool is_clear = place.y < last_px.x || place.y > last_px.y;
		if (is_clear && hash(cell + 17.0) < STARS * (1.0 - haze)) {
			colour = STAR * (0.5 + 0.5 * hash(cell + 5.0));
		}
		float halo = clamp(1.0 - length(vec2(aside, row + 2.0)) / HALO_CELLS, 0.0, 1.0);
		colour += WARM * 0.30 * floor(halo * halo * glow * 6.0 + dots) / 6.0;
		if (abs(aside) < 1.0 && row >= -3.0) {
			colour = mix(colour, WARM, glow);
		}
	} else {
		float rows = floor((size_px.y - horizon_px) / GRAIN_PX);
		float near = row / rows;
		// Lontano le onde sono fitte e deboli, a riva come nel gioco.
		float moved = floor(sea_drift * mix(0.5, 1.5, near) + 2.0 * sin(row * TAU / 70.0));
		vec2 at = vec2(aside * mix(1.3, 0.8, near) + moved, row * 0.75 + 70.0 * (1.0 - exp(-5.0 * near)));
		vec3 waves = texelFetch(sea_pattern, ivec2(mod(floor(at), SEA_CELLS)), 0).rgb;
		float whole = 0.5 + 0.5 * sin(waves.g * 2.0 * TAU + sea_drift * TAU / SWELL_STEPS);
		float crest = waves.r * mix(0.1, 1.4, whole) * mix(0.5, 1.2, waves.b);
		bool is_wave = crest > dots * 0.8 + 0.06;
		colour = is_wave ? mix(HAZE, wave, smoothstep(0.0, 0.25, near)) : deep;
		float path = 1.0 - abs(aside) / mix(PATH_CELLS.x, PATH_CELLS.y, near);
		if (is_wave && path * glow * 1.6 > dots) {
			colour = WARM * mix(0.85, 0.45, near);
		}
	}
	COLOR = vec4(colour, COLOR.a);
}
