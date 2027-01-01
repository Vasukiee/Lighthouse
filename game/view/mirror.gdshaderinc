// Il Banco che balla è una palla a specchi: dietro di lui la luce del faro non passa, e torna indietro a macchie che girano.
// I conti li fa mirror_map.gdshader, una volta sola per ogni pixel del gioco; qui si leggono. Vedi mirror_light.gd.
uniform int balls = 0;
uniform sampler2D mirror_map : filter_nearest, hint_default_transparent;
uniform vec4 mirror_part; // dove comincia mirror_map, in pixel dal faro, e quanto è grande

// In `way`, in pixel dal faro: quanto la luce del faro è coperta da una palla, e quanta ne arriva di riflesso. Da 0 a 1.
vec2 mirror_at(vec2 way) {
	vec2 at = floor(way + 0.01) - mirror_part.xy;
	if (any(lessThan(at, vec2(0.0))) || any(greaterThanEqual(at, mirror_part.zw))) {
		return vec2(0.0);
	}
	return texelFetch(mirror_map, ivec2(at), 0).rg;
}
