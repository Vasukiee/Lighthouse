shader_type canvas_item;
// Il Sale a terra, solo dove frena: nell'ultima parte della luce. Ogni quadretto si vede tutto o niente, mai a metà.
// La mappa la fa tools/make_tower.gd: rosso, da quale aspetto c'è il granello; verde, quanto si vede.

uniform float light_px;
uniform float edge_px;
uniform float band_px;
uniform float stage = 0.0;
uniform float lines_seen = 1.0; // sparisce con le linee delle fasce, vedi ending.gd

const vec3 SALT = vec3(0.910, 0.933, 0.941);
const float CELLS = 160.0;
const float CELL_PX = 2.0;
const float FADE_PX = 3.0; // sfuma all'inizio della fascia, e si ferma prima della linea in fondo

void fragment() {
	vec2 cell = floor(UV * CELLS);
	vec3 found = texelFetch(TEXTURE, ivec2(cell), 0).rgb;
	float from = floor(found.r * 255.0 + 0.5);
	float dist = length((cell + 0.5 - CELLS / 2.0) * CELL_PX);
	float inside = clamp((dist - light_px + band_px) / FADE_PX - 1.0, 0.0, 1.0) * step(dist, light_px - FADE_PX);
	COLOR = vec4(SALT, from > 0.0 && from <= stage ? found.g * inside : 0.0);
	COLOR.a *= lines_seen * (1.0 - smoothstep(light_px - edge_px, light_px, dist));
}
