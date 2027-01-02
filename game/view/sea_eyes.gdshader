shader_type canvas_item;
// Gli occhi del mare, a quadretti come il resto: vedi sea_eyes.gd. Solo grigi d'acqua: nessuna creatura ha occhi così.
render_mode unshaded;

uniform bool on_water = false; // fatti di creste che si scostano, invece che enormi nel buio
uniform vec4 at; // i centri dei due occhi, in pixel
uniform vec2 half_px; // mezza larghezza e mezza altezza di un occhio
uniform vec2 open = vec2(0.0);
uniform vec2 seen = vec2(1.0); // con meno lampi cambia solo questo, e le palpebre restano ferme
uniform float look = 0.0; // di quanti quadretti guardano di lato

const float GRAIN_PX = 2.0;
const vec3 DEEP = vec3(0.020, 0.028, 0.043);
const vec3 WAVE = vec3(0.082, 0.118, 0.150);
const vec3 CREST = vec3(0.190, 0.250, 0.295);
const vec3 FOAM = vec3(0.400, 0.480, 0.520);
const float SIDE = 1.7; // fin dove arrivano le creste spostate, in mezze larghezze

varying vec2 px;

void vertex() {
	px = VERTEX;
}

float bayer2(vec2 a) {
	a = floor(a);
	return fract(a.x / 2.0 + a.y * a.y * 0.75);
}

float bayer4(vec2 a) {
	return bayer2(0.5 * a) * 0.25 + bayer2(a) + 1.0 / 32.0;
}

// Quanto si alza la palpebra di sopra e quanto si abbassa quella di sotto. `side`: l'angolo di fuori cade.
vec2 lids(float x, vec2 half_size, float side) {
	float along = x / half_size.x;
	if (abs(along) >= 1.0) {
		return vec2(0.0);
	}
	float round_off = 1.0 - along * along;
	float skew = along * side;
	return half_size.y * vec2(pow(round_off, 0.85) * (1.0 - 0.22 * skew), pow(round_off, 1.2) * (0.62 + 0.16 * skew));
}

vec4 huge_eye(vec2 p, vec2 size, float outside, float opened, float d) {
	if (abs(p.x) >= size.x) {
		return vec4(0.0);
	}
	if (outside > 0.0) {
		float halo = exp(-outside / 3.5) * opened * (1.0 - smoothstep(0.7, 1.0, abs(p.x) / size.x));
		return vec4(WAVE, step(d, halo));
	}
	vec3 colour = mix(DEEP * 0.7, WAVE, step(d, 0.30 * smoothstep(0.0, 6.0, -outside)));
	vec2 q = p - vec2(look, 0.0);
	float dist = length(q);
	float iris = size.y * 0.90;
	if (dist < iris) {
		float angle = atan(q.y, q.x);
		float ray = 0.5 + 0.5 * sin(angle * 17.0 + 2.0 * sin(angle * 5.0) + dist * 0.3);
		float bright = mix(0.25, 1.0, ray) * (1.0 - smoothstep(iris * 0.55, iris, dist));
		colour = mix(WAVE, CREST, step(d, bright + 0.15));
		colour = mix(colour, FOAM, step(d, bright * 0.75 - 0.30));
		if (dist > iris - 1.5) {
			colour = DEEP * 0.5;
		}
		// La pupilla è coricata.
		if (length(q / vec2(iris * 0.62, iris * 0.24)) < 1.0) {
			colour = DEEP * 0.2;
		}
	}
	if (outside > -1.0) {
		colour = mix(WAVE, CREST, step(d, 0.75));
	}
	return vec4(colour, 1.0);
}

vec4 water_eye(vec2 p, vec2 size, float outside, float opened, float d) {
	float along = abs(p.x) / size.x;
	if (along > SIDE) {
		return vec4(0.0);
	}
	if (outside > 0.0) {
		if (outside <= 1.0 && along < 1.0) {
			float wide = 1.0 - smoothstep(0.55, 1.0, along);
			return vec4(mix(CREST, FOAM, step(d, wide * 0.9 * opened + 0.1)), 1.0);
		}
		// Le creste spinte via, una dietro l'altra, e l'acqua ferma che lasciano.
		float pushed = exp(-outside / 5.0) * opened * (1.0 - smoothstep(0.9, 1.6, along));
		if (mod(floor(outside), 3.0) < 1.0) {
			return vec4(pushed > 0.45 ? CREST : WAVE, step(d, pushed * 1.5));
		}
		return vec4(DEEP, step(d, pushed * 1.6));
	}
	vec3 colour = mix(DEEP * 0.6, WAVE, step(d, 0.15));
	vec2 q = p - vec2(look, -size.y * 0.14);
	float dist = length(q);
	float iris = size.y * 0.98;
	if (dist < iris) {
		// Cerchi, come dove è caduto qualcosa.
		float near = 0.35 + 0.55 * (1.0 - smoothstep(iris * 0.4, iris, dist));
		bool ring = mod(floor(dist - 0.25), 3.0) < 1.0 || dist > iris - 1.0;
		colour = ring ? mix(CREST, FOAM, step(d, near)) : mix(DEEP, WAVE, step(d, 0.75));
		if (length(q / vec2(iris * 0.74, iris * 0.26)) < 1.0) {
			colour = DEEP * 0.25;
		}
	}
	return vec4(p.y < 0.0 && outside > -2.0 ? colour * 0.45 : colour, 1.0);
}

void fragment() {
	vec2 cell = floor(px / GRAIN_PX);
	float d = bayer4(mod(cell, 4.0));
	vec2 size = half_px / GRAIN_PX;
	COLOR = vec4(0.0);
	for (int i = 0; i < 2; i++) {
		if (open[i] <= 0.0) {
			continue;
		}
		vec2 p = cell - floor((i == 0 ? at.xy : at.zw) / GRAIN_PX);
		vec2 lid = lids(p.x, size, i == 0 ? -1.0 : 1.0) * open[i];
		float outside = p.y < 0.0 ? -p.y - lid.x : p.y - lid.y;
		vec4 eye = on_water ? water_eye(p, size, outside, open[i], d) : huge_eye(p, size, outside, open[i], d);
		if (eye.a > 0.0) {
			COLOR = vec4(eye.rgb, seen[i]);
		}
	}
}
