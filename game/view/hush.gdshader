shader_type canvas_item;
// Mentre la Nenia canta il campo perde colore e si scurisce. Lei, e chi sta nel velo, stanno sopra e restano com'erano.
// Le onde della sua voce piegano il campo dove passano: vedi song_waves.gd. Lisce come lei, non a quadretti.

uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_nearest;
uniform float amount = 0.0;
// Ogni onda: raggio in pixel e quanto si vede, 0 se non c'è.
uniform vec2 waves[8];
uniform vec2 mouth_px;
uniform float bend_px = 0.0; // di quanto sposta ciò che attraversa
// Il faro e la luce: dal buio si vedono solo quando ci entrano, e non dicono da chi partono.
uniform vec2 tower_px;
uniform float light_px;
uniform bool is_hidden = false;
uniform vec2 canvas_px = vec2(360.0, 800.0);

const vec3 AIR = vec3(0.86, 0.90, 1.0);
const float WIDTH_PX = 8.0;
const float SPAN = 4.0; // oltre, in larghezze, un'onda non tocca più niente
const float IN_DARK = 0.30;
const vec2 HIDES_PX = vec2(40.0, 85.0);

varying vec2 at_px;

void vertex() {
	at_px = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 way = at_px - mouth_px;
	float dist = length(way);
	float bend = 0.0;
	float crest = 0.0;
	for (int i = 0; i < 8; i++) {
		float off = (dist - waves[i].x) / WIDTH_PX;
		if (waves[i].y <= 0.0 || abs(off) > SPAN) {
			continue;
		}
		// Ripida davanti, lunga dietro, e poi un solco scuro.
		float hump = exp(-off * off * (off > 0.0 ? 5.0 : 0.8));
		bend += waves[i].y * hump;
		crest += waves[i].y * (hump - 0.45 * exp(-(off + 1.9) * (off + 1.9)));
	}
	vec3 was = texture(screen, SCREEN_UV).rgb;
	vec3 bent = bend > 0.0 ? texture(screen, SCREEN_UV - way / max(dist, 1.0) * bend * bend_px / canvas_px).rgb : was;
	float grey = dot(bent, vec3(0.3, 0.59, 0.11));
	vec3 hushed = (grey * vec3(0.72, 0.79, 0.90) + bent * 0.1) * 0.66;
	float seen = mix(1.0, IN_DARK, smoothstep(light_px - 10.0, light_px + 26.0, length(at_px - tower_px)));
	if (is_hidden) {
		seen *= smoothstep(HIDES_PX.x, HIDES_PX.y, dist);
	}
	hushed = max(hushed + (AIR * 0.30 * seen + hushed * 0.9) * crest, vec3(0.0));
	COLOR = vec4(mix(was, hushed, amount), 1.0);
}
