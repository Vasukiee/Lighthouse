shader_type canvas_item;
// Nebbia a tutto schermo: buio freddo fuori dalla luce, bagliore caldo dentro.
// Alfa premoltiplicato: il colore è la luce diffusa, l'alfa quanto si copre sotto.
render_mode unshaded, blend_premul_alpha;

uniform vec2 center_px;
uniform float light_px;
uniform float edge_px;
uniform float time_s;
// Le fasce, nell'ordine Cuore, Centro, Bordo: dove finiscono, 0 se sono spente, e quali sono di chi
// combatte. Poi dove si disegna la linea in fondo a ognuna, e quanto si vede.
uniform vec3 ends_px;
uniform vec3 home;
uniform vec3 lines_px;
uniform vec3 lines;

const vec3 WARM = vec3(0.949, 0.706, 0.361); // #f2b45c
const vec3 NIGHT = vec3(0.016, 0.022, 0.034);
const vec3 MIST = vec3(0.105, 0.130, 0.160);
const float GRAIN_PX = 2.0; // lato dei quadretti, come la pixel art
const float LEVELS = 40.0; // gradini di colore, sfumati dal retino
const vec3 BAND_GLOW = vec3(0.10, 0.01, -0.05); // quanto ogni fascia è più o meno luminosa
const float HOME_GLOW = 0.04;
const float LINE_HALF_PX = GRAIN_PX / 2.0;

varying vec2 canvas_pos;

void vertex() {
	canvas_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

float hash(vec2 cell) {
	vec3 p = fract(vec3(cell.xyx) * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
			mix(hash(cell), hash(cell + vec2(1.0, 0.0)), f.x),
			mix(hash(cell + vec2(0.0, 1.0)), hash(cell + vec2(1.0, 1.0)), f.x),
			f.y);
}

// Retino ordinato 4x4: evita le bande nelle sfumature scure.
float bayer2(vec2 a) {
	a = floor(a);
	return fract(a.x * 0.5 + a.y * a.y * 0.75);
}

float bayer4(vec2 a) {
	return bayer2(a * 0.5) * 0.25 + bayer2(a);
}

// Quanto si aggiunge alla luce in questo punto per far vedere le fasce.
float bands(float dist) {
	float heart = step(dist, ends_px.x);
	float middle = (1.0 - heart) * step(dist, ends_px.y);
	float glow = dot(BAND_GLOW + HOME_GLOW * home, vec3(heart, middle, 1.0 - heart - middle));
	// Il mezzo pixel in meno la tiene larga un quadretto anche dove ne toccherebbe due.
	vec3 away = abs(dist + 0.5 - lines_px);
	return glow + dot(lines * step(vec3(0.5), ends_px), step(away, vec3(LINE_HALF_PX)));
}

void fragment() {
	vec2 grain = floor(canvas_pos / GRAIN_PX);
	vec2 pos = (grain + 0.5) * GRAIN_PX;
	float dist = distance(pos, center_px);
	float lit = 1.0 - smoothstep(light_px - edge_px, light_px, dist);

	// Due strati: banchi larghi e lenti, sfilacci più piccoli in senso opposto.
	// Gli assi ruotati nascondono la griglia del rumore; gli sfilacci piegano i banchi.
	vec2 slant = vec2(pos.x * 0.80 + pos.y * 0.60, pos.y * 0.80 - pos.x * 0.60);
	float wisps = noise(slant * vec2(0.029, 0.040) - time_s * vec2(0.15, -0.04));
	float banks = noise(pos * vec2(0.009, 0.016) + time_s * vec2(0.09, 0.02) + wisps * 0.75);
	float fog = banks * 0.65 + wisps * 0.35;

	vec3 dark = mix(NIGHT, MIST, smoothstep(0.30, 0.90, fog));
	// Il chiarore si spegne nella nebbia appena oltre il bordo.
	float spill = exp(-max(dist - light_px, 0.0) / 20.0) * (0.30 + 0.70 * fog) * 0.13;
	dark += WARM * spill;

	float falloff = max(1.0 - dist / light_px, 0.0);
	float glow = 0.10 + 0.18 * falloff + 0.42 * falloff * falloff + 0.30 * fog * fog;
	if (lit > 0.0) {
		glow += bands(dist);
	}
	vec3 color = mix(dark, WARM * glow, lit);
	color = floor(color * LEVELS + bayer4(grain)) / LEVELS;

	COLOR = vec4(color, mix(1.0, 0.12 + 0.30 * fog, lit));
}
