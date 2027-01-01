shader_type canvas_item;
// La luce del faro sulla palla a specchi, vedi mirror_light.gd: un pixel qui è un pixel del gioco. Nel rosso quanto la luce è
// coperta da una palla, nel verde quanta ne arriva di riflesso. La leggono la nebbia e i nemici, con mirror.gdshaderinc.
render_mode unshaded, blend_disabled;

const int BALLS = 8;
uniform int balls = 0;
uniform vec2 mirror_from; // dove comincia, in pixel dal faro
uniform vec4 ball[BALLS]; // dove sta ogni palla, quanto è grande, e quanto riflette, da 0 a 1
uniform float ball_shine = 1.0; // quanto brillano adesso le macchie: sul battito di più
uniform float ball_turn = 0.0; // quanto ha girato, in specchi

// I pesci del Banco, di luce: a sinistra verso destra, a destra in discesa; sotto, gli stessi con la coda dall'altra parte.
uniform sampler2D mirror_fish : filter_nearest, hint_default_transparent;

const int FISH_PX = 16; // lato di un pesce nel disegno
const float FISH = 0.34; // quante macchie sono pesci
const float FISH_FAR_PX = 62.0; // oltre, sono grandi il doppio
const float PLAIN = 0.7; // quanto brillano le altre, perché si vedano prima i pesci
const float MIRROR_REACH_PX = 190.0; // oltre, i riflessi si perdono
const float MIRROR_ROW_PX = 27.0; // ogni quanto c'è una fila di macchie
const float MIRROR_TILES = 0.45; // quanti specchi riflettono, per ogni pixel della palla
const float MIRROR_BEAM = 0.20; // quanto si vede il raggio che porta alla macchia
const float BEHIND_MOST = 0.75; // vicino al faro coprirebbe mezza isola: l'ombra non si apre più di così

float mirror_hash(vec2 cell) {
	vec3 p = fract(vec3(cell.xyx) * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

// Quanto qui la luce del faro è coperta da una palla, da 0 a 1.
float behind_balls(vec2 way) {
	float result = 0.0;
	float dist = length(way);
	for (int i = 0; i < balls; i++) {
		float away = max(length(ball[i].xy), 1.0);
		float wide = min(ball[i].z / away, BEHIND_MOST);
		float across = abs(way.x * ball[i].y - way.y * ball[i].x) / (away * max(dist, 1.0));
		float cone = (1.0 - smoothstep(wide - 0.07, wide + 0.03, across)) * step(0.0, dot(way, ball[i].xy));
		float past = smoothstep(ball[i].z - 2.0, ball[i].z + 2.0, distance(way, ball[i].xy)) * step(away, dist);
		result = max(result, cone * past * ball[i].w);
	}
	return result;
}

// Quanto brilla un pesce di luce in `on`, in pixel dal suo centro. Nuota verso `heading`, un angolo, in otto direzioni.
float fish_at(vec2 on, float heading, int swim) {
	float eighth = mod(floor(heading / TAU * 8.0 + 0.5), 8.0);
	// Mai a pancia in su: chi va a sinistra è quello che va a destra, allo specchio.
	if (eighth > 2.5 && eighth < 5.5) {
		on.x = -on.x;
		eighth = mod(12.0 - eighth, 8.0);
	}
	bool slanted = mod(eighth, 2.0) > 0.5;
	if (eighth > 5.5) {
		on.y = -on.y;
		eighth = 8.0 - eighth;
	}
	if (eighth > 1.5) {
		on = on.yx;
	}
	ivec2 at = ivec2(floor(on)) + FISH_PX / 2;
	if (any(lessThan(at, ivec2(0))) || any(greaterThanEqual(at, ivec2(FISH_PX)))) {
		return 0.0;
	}
	return texelFetch(mirror_fish, at + ivec2(slanted ? FISH_PX : 0, swim * FISH_PX), 0).a;
}

// Quanto qui arriva di riflesso, da 0 a 1: file di macchie che si allargano allontanandosi, mai dietro la palla. Qua e là la
// macchia è un pesce, che nuota dove gira la palla. `way` è il quadretto, `fine` il pixel vero: i pesci hanno i pixel del Banco.
float mirrored(vec2 way, vec2 fine) {
	float result = 0.0;
	for (int i = 0; i < balls; i++) {
		vec2 from = way - ball[i].xy;
		float far = length(from);
		float out_px = far - ball[i].z;
		if (out_px < 0.0 || out_px > MIRROR_REACH_PX || ball[i].w <= 0.0) {
			continue;
		}
		float front = smoothstep(-0.75, -0.35, dot(from, -ball[i].xy) / (far * max(length(ball[i].xy), 1.0)));
		if (front <= 0.0) {
			continue;
		}
		float tiles = max(6.0, floor(ball[i].z * MIRROR_TILES));
		float row = floor(out_px / MIRROR_ROW_PX);
		float turn = atan(from.y, from.x) / TAU * tiles;
		float wide = far * TAU / tiles;
		float at = turn - ball_turn + 0.5 * mod(row, 2.0);
		// Gli specchi non sono perfetti: qualcuno manca, e gli altri sono un po' storti.
		float odd = mirror_hash(vec2(mod(floor(at), tiles) + 31.0 * float(i), row));
		float half_px = 2.5 + far * 0.028;
		vec2 off = abs(vec2((fract(at) - 0.5 + (odd - 0.5) * 0.3) * wide, (fract(out_px / MIRROR_ROW_PX) - 0.5) * MIRROR_ROW_PX));
		float spot = PLAIN * step(0.22, odd) * step(off.x, half_px) * step(off.y, half_px * 0.8);
		if (odd > 1.0 - FISH) {
			float heading = (floor(at) + 0.5 + ball_turn - 0.5 * mod(row, 2.0)) / tiles * TAU;
			float off_px = ball[i].z + (row + 0.5) * MIRROR_ROW_PX;
			vec2 on = floor(fine) - floor(ball[i].xy + off_px * vec2(cos(heading), sin(heading)));
			float big = off_px > FISH_FAR_PX ? 2.0 : 1.0;
			spot = fish_at((on + 0.5) / big, heading + TAU / 4.0, int(mod(floor(ball_turn * 2.0 + odd * 50.0), 2.0)));
		}
		float beam = MIRROR_BEAM * step(abs(fract(turn - ball_turn) - 0.5) * wide, 1.0 + far * 0.012);
		result += ball[i].w * front * (1.0 - out_px / MIRROR_REACH_PX) * max(spot, beam);
	}
	return min(result, 1.0) * ball_shine;
}

varying vec2 spot_px;

void vertex() {
	spot_px = VERTEX;
}

void fragment() {
	vec2 fine = floor(spot_px) + mirror_from;
	// La nebbia è a quadretti di due pixel, contati dal faro.
	vec2 way = floor(fine / 2.0) * 2.0 + 1.0;
	COLOR = vec4(behind_balls(way), mirrored(way, fine), 0.0, 1.0);
}
