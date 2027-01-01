shader_type canvas_item;
// Il titolo del menu: ogni punto dell'immagine è un materiale (rosso = materiale × 16), con un colore al buio e uno
// alla luce. Il fascio della lanterna passa piano sulle lettere, a gradini sfumati con un retino.

const int MATERIALS = 9;
const float STEPS = 5.0;
// Il vetro della lanterna, e la pietra di cui prende il colore da spento.
const int GLASS = 6;
const int UNLIT = 2;
// La lanterna sulla "i", in quadretti, e quanto arriva il chiarore che ha sempre intorno.
const vec2 LAMP = vec2(57.0, 22.0);
const vec2 HOME = vec2(6.0, 34.0);
const float HOME_LIGHT = 0.45;
// Quanto è largo il tratto di lettere illuminato.
const float REACH = 44.0;
const float BEAM_STEPS = 3.0;
const vec2 EDGE = vec2(70.0, 6.0);

uniform vec4 dark[MATERIALS] : source_color;
uniform vec4 lit[MATERIALS] : source_color;
// Dove cade la luce, in quadretti, e quanto è forte.
uniform float spot;
uniform float power : hint_range(0.0, 1.0) = 0.0;
// Quanto è accesa la lanterna.
uniform float burning : hint_range(0.0, 1.0) = 1.0;

// Retino 4×4, da 0 a 1.
float threshold(ivec2 p) {
	const int PATTERN[16] = {0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5};
	return (float(PATTERN[p.y % 4 * 4 + p.x % 4]) + 0.5) / 16.0;
}

void fragment() {
	ivec2 pixel = ivec2(floor(UV / TEXTURE_PIXEL_SIZE));
	int material = clamp(int(round(texelFetch(TEXTURE, pixel, 0).r * 255.0 / 16.0)), 0, MATERIALS - 1);
	vec2 cell = vec2(pixel / 2) * 2.0 + 1.0;
	float dots = threshold(pixel / 2);
	float near = 1.0 - smoothstep(0.0, REACH, abs(cell.x - spot));
	float home = HOME_LIGHT * (1.0 - smoothstep(HOME.x, HOME.y, distance(cell, LAMP)));
	float light = clamp(max(near * power, home) * burning, 0.0, 1.0);
	COLOR = mix(dark[material], lit[material], floor(light * STEPS + dots) / STEPS);
	if (material == GLASS) {
		COLOR = mix(dark[UNLIT], COLOR, floor(burning * STEPS + dots) / STEPS);
	}
	if (material == 0) {
		// Nel vuoto intorno alle lettere si vede il fascio, che si allarga e finisce prima del bordo.
		float width = 1.0 / TEXTURE_PIXEL_SIZE.x;
		float along = cell.x - LAMP.x;
		float end = spot - LAMP.x + REACH * 0.5;
		float wide = 3.0 + 0.075 * max(along, 0.0);
		float beam = step(0.0, along) * (1.0 - smoothstep(end - REACH, end, along));
		beam *= 1.0 - smoothstep(wide * 0.45, wide, abs(cell.y - LAMP.y));
		beam *= 1.0 - smoothstep(width - EDGE.x, width - EDGE.y, cell.x);
		COLOR = vec4(lit[0].rgb, lit[0].a * floor(beam * power * burning * BEAM_STEPS + dots) / BEAM_STEPS);
	}
}
