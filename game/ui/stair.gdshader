shader_type canvas_item;
// Il faro in sezione, dietro la scala: fuori la notte e il mare, dentro i muri di pietra. Ogni lume acceso scalda le
// pietre attorno, e sopra la notte da giocare c'è nebbia. In Esperto il faro è mezzo crollato: dagli squarci si vede
// fuori, ed entra un chiarore freddo. È tutto fermo: niente lampeggia.
render_mode unshaded;

const int NIGHTS = 30;

// Le misure, tutte da stair.gd.
uniform vec2 size_px;
uniform float floor_px;
uniform float ramp_px;
uniform float bottom_px;
uniform float top_px;
uniform float side_low_px;
uniform float side_high_px;
// Dove sta la fiamma: da sinistra sul suo ripiano, e quanto è alta.
uniform vec2 flame_px;
// Le notti vinte, da quella più in basso, e la prima ancora da vincere.
uniform int lit[30];
uniform int current = 1;
// A campagna finita, fin dove arriva la luce dall'alto. Altrimenti 0.
uniform float over_px = 0.0;
uniform vec3 over_sky : source_color;
// Vero in Esperto.
uniform bool ruined = false;
uniform sampler2D sea_pattern : filter_nearest, repeat_enable;

const float GRAIN_PX = 2.0;
const float LEVELS = 24.0;
const vec3 NIGHT = vec3(0.020, 0.027, 0.040);
const vec3 SEA_WAVE = vec3(0.082, 0.118, 0.150);
const vec3 STONE = vec3(0.046, 0.062, 0.084);
const vec3 WALL = vec3(0.110, 0.149, 0.184);
const vec3 WARM = vec3(0.949, 0.706, 0.361);
const vec3 OVER_WALL = vec3(4.6, 4.1, 3.5);
const vec3 MOONLIGHT = vec3(0.115, 0.165, 0.215);
const vec3 CLOUD = vec3(0.050, 0.070, 0.092);
const vec3 MIST = vec3(0.105, 0.130, 0.160);
const vec2 BRICK_PX = vec2(28.0, 12.0);
const float WALL_PX = 6.0;
const float GLOW_PX = 190.0;
// Gli squarci: quanti ripiani ne hanno uno, e quanto sono grandi in media.
const float BREACHES = 0.62;
const vec2 BREACH_PX = vec2(58.0, 44.0);

varying vec2 place;

void vertex() {
	place = VERTEX;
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

float bayer2(vec2 a) {
	a = floor(a);
	return fract(a.x * 0.5 + a.y * a.y * 0.75);
}

float bayer4(vec2 a) {
	return bayer2(a * 0.5) * 0.25 + bayer2(a);
}

float wall_x(float y) {
	return mix(side_high_px, side_low_px, y / size_px.y);
}

// Quanto arriva qui dei lumi accesi: contano solo i pochi ripiani vicini.
float lamps(vec2 at) {
	int near = int(floor((size_px.y - bottom_px - at.y) / floor_px)) + 1;
	float light = 0.0;
	for (int night = max(near - 2, 1); night <= min(near + 3, NIGHTS); night++) {
		float strength = lit[night - 1] == 1 ? 1.0 : night == current ? 0.35 : 0.0;
		float floor_y = size_px.y - bottom_px - float(night - 1) * floor_px;
		vec2 lamp = vec2(wall_x(floor_y) + (night % 2 == 1 ? 0.0 : ramp_px) + flame_px.x, floor_y - flame_px.y);
		float fall = max(0.0, 1.0 - distance(at, lamp) / GLOW_PX);
		light += strength * fall * fall;
	}
	return min(light, 1.0);
}

// Quanto manca da qui al bordo dello squarcio più vicino: sotto 0 si è dentro. Stanno dal lato della rampa, lontano
// dalle scritte.
float breach(vec2 at) {
	int near = int(floor((size_px.y - bottom_px - at.y) / floor_px)) + 1;
	float hole = 99.0;
	float ragged = (noise(at / 7.0) - 0.5) * 15.0 + (hash(floor(at / vec2(8.0, 6.0))) - 0.5) * 7.0;
	for (int night = max(near - 2, 0); night <= near + 2; night++) {
		// Alla terza c'è sempre: è tra le prime che si vedono.
		if (hash(vec2(float(night), 7.0)) > BREACHES && night != 3) {
			continue;
		}
		float y = size_px.y - bottom_px - float(night - 1) * floor_px - 30.0 - 14.0 * hash(vec2(float(night), 9.0));
		float x = night % 2 == 1 ? size_px.x - wall_x(y) + 4.0 : wall_x(y) - 4.0;
		vec2 radius = BREACH_PX * (0.75 + 0.5 * hash(vec2(float(night), 2.0)));
		hole = min(hole, (length((at - vec2(x, y)) / radius) - 1.0) * min(radius.x, radius.y) + ragged);
	}
	return hole;
}

void fragment() {
	vec2 cell = floor(place / GRAIN_PX);
	vec2 at = (cell + 0.5) * GRAIN_PX;
	float dither = bayer4(cell);
	float wall = wall_x(at.y);
	float inside = min(at.x - wall, size_px.x - wall - at.x);
	float ground = size_px.y - bottom_px + 6.0;
	// La riva: scogli storti, più alti verso il faro.
	float shore = size_px.y - 34.0 - 14.0 * noise(vec2(at.x / 26.0, 3.0)) + 10.0 * noise(vec2(at.x / 9.0, 7.0));
	vec3 colour = NIGHT;
	if (at.y > shore) {
		vec3 waves = texelFetch(sea_pattern, ivec2(mod(cell, 256.0)), 0).rgb;
		colour = waves.r * mix(0.45, 1.1, waves.b) > dither + 0.05 ? SEA_WAVE : NIGHT;
	} else if (at.y > ground) {
		// La roccia su cui poggia il faro.
		float rough = noise(at / vec2(22.0, 9.0)) + 0.5 * noise(at / vec2(8.0, 5.0));
		colour = STONE * (0.75 + 1.1 * floor(rough * 5.0) / 5.0);
	} else if (at.y > top_px && inside > -WALL_PX) {
		vec2 brick = vec2(at.x / BRICK_PX.x, at.y / BRICK_PX.y);
		brick.x += 0.5 * mod(floor(brick.y), 2.0);
		vec2 edge = fract(brick) * BRICK_PX;
		float tone = 0.82 + 0.36 * hash(floor(brick));
		float joint = edge.x < GRAIN_PX || edge.y < GRAIN_PX ? 0.55 : 1.0;
		colour = (inside < 0.0 ? WALL : STONE) * tone * joint;
		float light = lamps(at);
		light = floor(light * LEVELS + dither) / LEVELS;
		float hole = 99.0;
		if (ruined) {
			hole = breach(at);
			// I mattoni caduti: resta la nicchia, con l'ombra di quello di sopra.
			if (inside > 4.0 && hash(floor(brick) + 71.0) < 0.15) {
				colour = STONE * (edge.y < 4.0 ? 0.18 : 0.42);
				tone *= 0.35;
			}
			// Le crepe.
			float vein = abs(noise(at / vec2(30.0, 46.0) + 11.0) - 0.5) + 0.25 * abs(noise(at / 9.0) - 0.5);
			if (vein < 0.036 && noise(at / 80.0 + 4.0) > 0.42) {
				colour *= 0.25;
				tone *= 0.4;
			}
			// La luce fredda che entra dagli squarci, e un po' a chiazze altrove: senza, le ombre non si vedrebbero.
			float near_hole = clamp(1.0 - hole / 95.0, 0.0, 1.0);
			float cold = floor(near_hole * near_hole * 10.0 + dither) / 10.0;
			float pale = 0.30 + 0.55 * smoothstep(0.3, 0.75, noise(at / vec2(74.0, 58.0) + 3.0));
			pale = floor(pale * 8.0 + dither) / 8.0;
			colour += MOONLIGHT * (cold * 0.8 + pale * 0.42) * tone * joint;
		}
		colour += WARM * light * 0.34 * tone * mix(0.7, 1.0, joint);
		if (hole < 0.0) {
			float cloud = noise(at / vec2(70.0, 16.0)) * 0.7 + noise(at / vec2(22.0, 8.0)) * 0.3;
			colour = NIGHT + CLOUD * floor(smoothstep(0.35, 0.8, cloud) * 5.0 + dither) / 5.0;
		} else if (hole < 3.2) {
			// Il bordo rotto: la pietra viva.
			colour = WALL * (1.15 + 0.9 * hash(cell));
		}
	}
	if (over_px > 0.0) {
		// Le pietre si schiariscono ognuna del suo colore, il cielo si vela.
		float light = floor((1.0 - smoothstep(0.0, over_px, at.y)) * LEVELS + dither) / LEVELS;
		bool is_sky = at.y <= top_px || inside <= -WALL_PX;
		colour = is_sky ? mix(colour, over_sky, light) : colour * (1.0 + OVER_WALL * light);
	} else {
		// Dove non si è ancora arrivati la nebbia è più fitta.
		float height = size_px.y - bottom_px - float(current) * floor_px;
		float fog = smoothstep(height + 40.0, height - 260.0, at.y);
		float cloud = noise(at / vec2(90.0, 46.0)) * 0.65 + noise(at / vec2(34.0, 20.0)) * 0.35;
		colour = mix(colour, MIST * 0.8, floor(fog * smoothstep(0.35, 0.8, cloud) * 0.7 * LEVELS + dither) / LEVELS);
	}
	COLOR = vec4(colour, 1.0);
}
