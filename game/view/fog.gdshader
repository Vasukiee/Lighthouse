shader_type canvas_item;
// Nebbia a tutto schermo: terra scura fuori dalla luce, bagliore caldo dentro. Oltre la costa dell'isola, il mare.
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
// La costa, vedi coast.gd: di che cosa è fatto ogni quadretto e i colori al buio di ogni materiale.
uniform sampler2D coast_map : filter_nearest, hint_default_black;
uniform vec3 night[10];
// Il mare, vedi sea.gd: i due colori, il disegno delle onde e di quanti quadretti l'ha spostato la corrente.
uniform vec3 sea_deep;
uniform vec3 sea_wave;
uniform sampler2D sea_pattern : filter_nearest;
uniform float sea_drift;
// La fine della partita, vedi ending.gd. Quanto resta della luce del faro, quanto arde la lanterna, e quanto si
// vedono ancora le linee delle fasce e la differenza tra una e l'altra.
uniform float burning = 1.0;
uniform float lamp = 1.0;
uniform float lines_seen = 1.0;
uniform float zones_seen = 1.0;
// Quanto è avanzato il giorno, da 0 a 1, i suoi colori per ogni materiale e per le onde, e quanto è già forte il
// chiaro che viene dal largo.
uniform float day = 0.0;
uniform vec3 day_colours[10];
uniform vec3 day_wave;
uniform float dawn = 0.0;
// Quanto la luce del faro si è aperta su tutta l'isola, da 0 a 1. In gioco è 0, e il mare resta al buio.
uniform float spread = 0.0;
// Il colore della luce, vedi lamp.gd.
uniform vec3 lamp_colour = vec3(0.949, 0.706, 0.361);

const float GRAIN_PX = 2.0; // lato dei quadretti, come la pixel art
const float LEVELS = 40.0; // gradini di colore, sfumati dal retino
const vec3 BAND_GLOW = vec3(0.10, 0.01, -0.05); // quanto ogni fascia è più o meno luminosa
const float HOME_GLOW = 0.04;
const float LINE_HALF_PX = GRAIN_PX / 2.0;

// I materiali di coast.gd che servono qui.
const int SEA = 0;
const int LAND = 1;
const int SPECK = 2;
const int FOAM = 9;
const float COAST_CELLS = 160.0; // lato di coast_map
const float SHORE_STEPS = 8.0;
const float LINE_MORE = 0.25;
const float NUDGE_PX = 0.01;
const float FAR_PX = 1000.0;
const float SEA_CELLS = 256.0; // lato di sea_pattern
const float SWELL_STEPS = 16.0;
// Quanto una riga è avanti o indietro rispetto alle altre, in quadretti, e ogni quante righe si ricomincia.
const float SWAY = 2.0;
const float SWAY_LENGTH = 70.0;
const float SHORE_FADE_PX = 12.0;
const float SPECK_S = 2.0; // ogni quanto un quadretto al buio guarda la nebbia
const float FAINT = 0.012; // sotto, il chiarore non si vede: la terra resta dei suoi colori
const float SURF = 0.8; // quanto è fitta la risacca a riva
const float SURF_PX = 7.0; // in quanti pixel si perde
const vec3 DAWN = vec3(0.827, 0.863, 0.863);
const vec2 DAWN_FROM = vec2(-0.80, -0.60);
const float DAWN_SEEN = 0.42;

// La luce aperta. Il davanti sfuma in tanti pixel; la terra è più chiara al faro e più scura a riva.
const float SPREAD_EDGE_PX = 44.0;
const float ISLAND_PX = 130.0;
const vec2 SPREAD_WARM = vec2(0.20, 0.74); // quanto caldo si aggiunge a riva e al faro
const vec2 SPREAD_COVER = vec2(0.42, 0.10); // quanto si copre il disegno sotto, a riva e al faro
const float RELIEF = 2.2; // quanto i rilievi risaltano sulla terra piana
// I riflessi sull'acqua: da che distanza dal faro calano e dove finiscono, quanto si scaldano la schiuma, le onde e il
// fondo, e quanto più larghe si vedono le creste illuminate.
const vec2 SHEEN_PX = vec2(116.0, 180.0);
const vec3 SHEEN = vec3(0.40, 0.62, 0.045);
const float SHEEN_CRESTS = 1.6;
const float SHEEN_STEPS = 10.0;

#include "day.gdshaderinc"
#include "mirror.gdshaderinc"

// Quanto resta della luce dietro la palla a specchi: le fasce si devono ancora leggere.
const float BEHIND = 0.86;
const float BANDS_BEHIND = 0.45;
// Quanto un riflesso scalda la terra, le onde e il fondo, e quanto scopre chi ci passa sotto.
const vec4 MIRROR = vec4(0.60, 0.62, 0.20, 0.55);

// Il Relitto. L'ombra dietro di lui è una striscia: da che parte va, a quanti pixel dal faro comincia e quanto è larga a
// metà; 0 se non c'è. Lo scafo ne resta fuori, e oltre la luce si intravede: quanto, lo dice `faint`.
uniform vec4 shade = vec4(0.0);
uniform float shade_power = 0.0; // 1 quando c'è, 0 quando è svanita
uniform sampler2D hull : filter_nearest, hint_default_transparent;
uniform vec4 hull_part; // quale pezzo del disegno: angolo e misura
uniform vec2 hull_px; // dove sta il suo angolo in alto, dal faro
uniform bool hull_turned = false;
uniform float faint = 0.0;
const vec2 SHADE_SIDE_PX = vec2(4.0, 2.0); // quanto sfuma ai lati, dentro e fuori
const vec2 SHADE_START_PX = vec2(2.0, 6.0);
const float SHADED_SEA = 0.35;

float on_hull(vec2 way) {
	vec2 on = way - hull_px;
	if (any(lessThan(on, vec2(0.0))) || any(greaterThanEqual(on, hull_part.zw))) {
		return 0.0;
	}
	on.x = hull_turned ? hull_part.z - on.x : on.x;
	return step(0.5, texelFetch(hull, ivec2(hull_part.xy + on), 0).a);
}

float shaded(vec2 way) {
	float along = dot(way, shade.xy);
	float across = abs(dot(way, vec2(-shade.y, shade.x)));
	return (1.0 - smoothstep(shade.w - SHADE_SIDE_PX.x, shade.w + SHADE_SIDE_PX.y, across))
			* smoothstep(shade.z - SHADE_START_PX.x, shade.z + SHADE_START_PX.y, along);
}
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

// Quanto si aggiunge alla luce in questo punto per far vedere le fasce. `line_more`: quanto le linee sono più
// forti del solito.
float bands(float dist, float line_more) {
	float heart = step(dist, ends_px.x);
	float middle = (1.0 - heart) * step(dist, ends_px.y);
	float glow = dot(BAND_GLOW + HOME_GLOW * home, vec3(heart, middle, 1.0 - heart - middle));
	// Il mezzo pixel in meno la tiene larga un quadretto anche dove ne toccherebbe due.
	vec3 away = abs(dist + 0.5 - lines_px);
	return glow * zones_seen
			+ lines_seen * dot((lines + line_more) * step(vec3(0.5), ends_px), step(away, vec3(LINE_HALF_PX)));
}

// Vero dove c'è un'onda: i colori sono solo due. Ogni riga avanza di un quadretto intero al momento suo, sempre
// nello stesso verso, e le creste cambiano solo in quel momento: un quadretto resta com'è almeno finché la sua riga
// non avanza ancora.
// `out_px` è la distanza dalla riva: lì la risacca, a tratti, è più fitta. `sheen`: quanto riflette la luce aperta.
bool is_wave(vec2 cell, float out_px, float sheen, float dither) {
	float moved = floor(sea_drift + SWAY * sin(cell.y * TAU / SWAY_LENGTH));
	vec3 waves = texelFetch(sea_pattern, ivec2(mod(cell - vec2(moved, 0.0), SEA_CELLS)), 0).rgb;
	float whole = 0.5 + 0.5 * sin(waves.g * 2.0 * TAU + moved * TAU / SWELL_STEPS);
	float crest = waves.r * mix(0.05, 1.3, whole) * mix(0.45, 1.1, waves.b) * (1.0 + SHEEN_CRESTS * sheen);
	float surf = SURF * exp(-out_px / SURF_PX) * whole;
	return crest + surf > dither + 0.05;
}

void fragment() {
	// I quadretti si contano dal faro: l'isola è la stessa dovunque stia.
	vec2 cell = floor((canvas_pos - center_px + NUDGE_PX) / GRAIN_PX);
	vec2 way = (cell + 0.5) * GRAIN_PX;
	vec2 pos = center_px + way;
	float dist = length(way);
	float dither = bayer4(cell);
	int land = SEA;
	float shore_px = FAR_PX;
	float line_more = 0.0;
	if (max(abs(way.x), abs(way.y)) < COAST_CELLS * GRAIN_PX / 2.0) {
		vec3 found = texelFetch(coast_map, ivec2(cell + COAST_CELLS / 2.0), 0).rgb;
		land = int(found.r * 255.0 + 0.5);
		shore_px = found.g * 255.0 / SHORE_STEPS;
		line_more = found.b * LINE_MORE;
	}
	float edge = mix(edge_px, SPREAD_EDGE_PX, spread);
	// La sagoma si legge nel pixel vero: nel quadretto, che è il doppio, perderebbe i bordi.
	float ship = faint > 0.0 ? on_hull(canvas_pos - center_px) : 0.0;
	float shadow = shade_power > 0.0 ? shade_power * shaded(way) * (1.0 - ship) * burning : 0.0;
	float open_air = 1.0 - shadow;
	float lit = open_air * burning * (1.0 - smoothstep(light_px - edge, light_px, dist));
	vec2 mirror = vec2(0.0);
	if (balls > 0) {
		mirror = mirror_at(canvas_pos - center_px);
	}
	float blocked = BEHIND * mirror.x;
	// Quanto l'acqua qui riflette: niente in gioco, e niente al largo.
	float sheen = spread * lit * (1.0 - smoothstep(SHEEN_PX.x, SHEEN_PX.y, dist));
	float warm = floor(sheen * SHEEN_STEPS + dither) / SHEEN_STEPS;
	vec3 by_day;
	bool wave = false;
	if (land == SEA) {
		wave = is_wave(cell, shore_px, sheen, dither) && shadow < 0.5;
		COLOR = vec4(wave ? sea_wave : sea_deep * mix(1.0, SHADED_SEA, shadow), 1.0);
		COLOR.rgb = mix(COLOR.rgb, lamp_colour, (wave ? SHEEN.y : SHEEN.z) * warm);
		by_day = wave ? day_wave : day_colours[SEA];
	} else if (land == FOAM) {
		COLOR = vec4(night[land], 1.0);
		COLOR.rgb = mix(COLOR.rgb, lamp_colour, SHEEN.x * warm);
		by_day = day_colours[land];
	} else {
		// Com'è la terra senza i granelli della nebbia, che alla luce si muovono di continuo.
		float relief = 1.0 + RELIEF * (day_colours[land].g - day_colours[LAND].g);
		// Al buio ogni quadretto guarda la nebbia solo ogni tanto, al momento suo: nessun granello va e viene.
		float now = dist < light_px ? time_s : (floor(time_s / SPECK_S + dither) - dither) * SPECK_S;
		// Due strati: banchi larghi e lenti, sfilacci più piccoli in senso opposto.
		// Gli assi ruotati nascondono la griglia del rumore; gli sfilacci piegano i banchi.
		vec2 slant = vec2(pos.x * 0.80 + pos.y * 0.60, pos.y * 0.80 - pos.x * 0.60);
		float wisps = noise(slant * vec2(0.029, 0.040) - now * vec2(0.15, -0.04));
		float banks = noise(pos * vec2(0.009, 0.016) + now * vec2(0.09, 0.02) + wisps * 0.75);
		float fog = banks * 0.65 + wisps * 0.35;

		// Al buio la nebbia sulla terra sono granelli in più, con lo stesso retino del mare.
		if (land == LAND && fog * 1.15 - 0.42 > dither * 0.85) {
			land = SPECK;
		}
		vec3 color = night[land];
		float cover = 0.12 + 0.30 * fog;
		// Il chiarore si spegne nella nebbia appena oltre il bordo. Verso la riva si perde del tutto: un gradino
		// sembrerebbe un'altra fascia.
		float spill = exp(-max(dist - light_px, 0.0) / 20.0) * (0.30 + 0.70 * fog) * 0.13 * lamp * burning;
		spill *= open_air * (1.0 - blocked) * smoothstep(0.0, SHORE_FADE_PX, shore_px);
		if (dist < light_px || spill > FAINT) {
			float falloff = max(1.0 - dist / max(light_px, 0.01), 0.0);
			float glow = 0.10 + 0.18 * falloff + 0.42 * falloff * falloff + 0.30 * fog * fog;
			if (lit > 0.0) {
				glow += bands(dist, line_more);
			}
			glow *= mix(0.55, 1.0, lamp);
			if (spread > 0.0) {
				// Il caldo segue il disegno, così rilievi e crepe si leggono, e la nebbia quasi non lo macchia.
				float near = max(1.0 - dist / ISLAND_PX, 0.0);
				float open = relief * mix(SPREAD_WARM.x, SPREAD_WARM.y, near * sqrt(near)) * (0.85 + 0.3 * fog);
				glow = mix(glow, open, spread);
				cover = mix(cover, mix(SPREAD_COVER.x, SPREAD_COVER.y, near), spread);
			}
			color = mix(color + lamp_colour * spill, lamp_colour * glow, lit * (1.0 - blocked));
			if (blocked > 0.0) {
				color += lamp_colour * BANDS_BEHIND * blocked * lit * max(bands(dist, line_more), 0.0);
			}
			color = floor(color * LEVELS + dither) / LEVELS;
		}
		COLOR = vec4(color, mix(1.0, cover, lit));
		by_day = day_colours[land];
	}
	if (balls > 0) {
		float back = floor(mirror.y * burning * 8.0 + dither) / 8.0;
		float warmed = land != SEA ? MIRROR.x * (1.0 + RELIEF * (day_colours[land].g - day_colours[LAND].g)) : wave ? MIRROR.y : MIRROR.z;
		COLOR.rgb = mix(COLOR.rgb, lamp_colour, back * warmed);
		COLOR.a = min(COLOR.a, 1.0 - MIRROR.w * back);
	}
	if (day > 0.0) {
		COLOR = mix(COLOR, vec4(by_day, 1.0), daylight(day, way, dither));
		float from_sea = clamp((dot(way, DAWN_FROM) + 30.0) / 260.0, 0.0, 1.0);
		COLOR.rgb = mix(COLOR.rgb, DAWN, floor(from_sea * 6.0 + dither) / 6.0 * DAWN_SEEN * dawn);
	}
	COLOR *= 1.0 - faint * burning * ship * smoothstep(light_px - edge_px, light_px, dist);
}
