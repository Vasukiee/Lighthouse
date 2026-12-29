shader_type canvas_item;
// Nebbia a tutto schermo: buio freddo fuori dalla luce, bagliore caldo dentro. Oltre la costa dell'isola, il mare.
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
// Il mare, vedi sea.gd: la costa in COAST_POINTS direzioni, gli scogli, i due colori, il disegno delle onde e
// di quanti quadretti l'ha spostato la corrente.
uniform float coast_px[128];
uniform vec3 rocks_px[5];
uniform float rock_half_px;
uniform vec3 sea_deep;
uniform vec3 sea_wave;
uniform sampler2D sea_pattern : filter_nearest;
uniform float sea_drift;

const vec3 WARM = vec3(0.949, 0.706, 0.361); // #f2b45c
const vec3 NIGHT = vec3(0.016, 0.022, 0.034);
const vec3 MIST = vec3(0.105, 0.130, 0.160);
const float GRAIN_PX = 2.0; // lato dei quadretti, come la pixel art
const float LEVELS = 40.0; // gradini di colore, sfumati dal retino
const vec3 BAND_GLOW = vec3(0.10, 0.01, -0.05); // quanto ogni fascia è più o meno luminosa
const float HOME_GLOW = 0.04;
const float LINE_HALF_PX = GRAIN_PX / 2.0;

const float COAST_POINTS = 128.0;
const float SEA_CELLS = 256.0; // lato di sea_pattern
const float SWELL_STEPS = 16.0;
// Quanto una riga è avanti o indietro rispetto alle altre, in quadretti, e ogni quante righe si ricomincia.
const float SWAY = 2.0;
const float SWAY_LENGTH = 70.0;
const float SHORE_FADE_PX = 12.0;
const float ROCKS_WITHIN_PX = 14.0; // più in là dalla riva non ci sono scogli
const float SURF = 0.8; // quanto è fitta la risacca a riva
const float SURF_PX = 7.0; // in quanti pixel si perde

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

// Dove comincia il mare in questa direzione.
float coast(vec2 way) {
	float turn = fract(atan(way.y, way.x) / TAU) * COAST_POINTS;
	int i = int(turn);
	return mix(coast_px[i % 128], coast_px[(i + 1) % 128], fract(turn));
}

// 2 su uno scoglio, 1 nell'acqua scura che lo stacca dalla risacca, 0 altrove.
int rock(vec2 way) {
	int found = 0;
	for (int i = 0; i < 5; i++) {
		vec2 out_way = normalize(rocks_px[i].xy);
		vec2 aside = way - rocks_px[i].xy;
		float across = abs(dot(aside, out_way));
		float along = abs(dot(aside, vec2(-out_way.y, out_way.x)));
		// Le punte sono smussate.
		float corner = max(along + 0.6 * across - rocks_px[i].z, across - rock_half_px);
		found = max(found, corner < 0.0 ? 2 : corner < GRAIN_PX ? 1 : 0);
	}
	return found;
}

// Solo due colori. Ogni riga avanza di un quadretto intero al momento suo, sempre nello stesso verso, e le
// creste cambiano solo in quel momento: un quadretto resta com'è almeno finché la sua riga non avanza ancora.
// `out_px` è la distanza dalla riva: lì la risacca, a tratti, è più fitta.
vec3 sea(vec2 cell, vec2 way, float out_px, float dither) {
	float moved = floor(sea_drift + SWAY * sin(cell.y * TAU / SWAY_LENGTH));
	vec3 waves = texelFetch(sea_pattern, ivec2(mod(cell - vec2(moved, 0.0), SEA_CELLS)), 0).rgb;
	float whole = 0.5 + 0.5 * sin(waves.g * 2.0 * TAU + moved * TAU / SWELL_STEPS);
	float crest = waves.r * mix(0.05, 1.3, whole) * mix(0.45, 1.1, waves.b);
	float surf = SURF * exp(-out_px / SURF_PX) * whole;
	bool light = crest + surf > dither + 0.05;
	if (out_px < ROCKS_WITHIN_PX) {
		int stone = rock(way);
		light = stone == 0 ? light : stone == 2;
	}
	return light ? sea_wave : sea_deep;
}

void fragment() {
	vec2 grain = floor(canvas_pos / GRAIN_PX);
	vec2 pos = (grain + 0.5) * GRAIN_PX;
	float dist = distance(pos, center_px);
	float dither = bayer4(grain);
	vec2 way = pos - center_px;
	float shore = coast(way);
	if (dist > max(light_px, shore)) {
		COLOR = vec4(sea(grain - floor(center_px / GRAIN_PX), way, dist - shore, dither), 1.0);
	} else {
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
		// Verso la riva si perde del tutto: un gradino sembrerebbe un'altra fascia.
		dark += WARM * spill * smoothstep(shore, shore - SHORE_FADE_PX, dist);

		float falloff = max(1.0 - dist / light_px, 0.0);
		float glow = 0.10 + 0.18 * falloff + 0.42 * falloff * falloff + 0.30 * fog * fog;
		if (lit > 0.0) {
			glow += bands(dist);
		}
		vec3 color = mix(dark, WARM * glow, lit);
		color = floor(color * LEVELS + dither) / LEVELS;

		COLOR = vec4(color, mix(1.0, 0.12 + 0.30 * fog, lit));
	}
}
