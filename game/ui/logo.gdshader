shader_type canvas_item;
// Un pezzo del logo: compare dentro un cerchio di luce che si allarga, a gradini sfumati con un retino.

// Coordinate in pixel del disegno.
uniform vec2 center_px;
uniform float light_px;
uniform float edge_px;
uniform float strength : hint_range(0.0, 1.0);

const float STEPS = 5.0;

// Retino 4×4, da 0 a 1.
float threshold(ivec2 p) {
	const int PATTERN[16] = {0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5};
	return (float(PATTERN[p.y % 4 * 4 + p.x % 4]) + 0.5) / 16.0;
}

void fragment() {
	vec2 pixel = floor(UV / TEXTURE_PIXEL_SIZE);
	float level = clamp((light_px - distance(pixel, center_px)) / edge_px, 0.0, 1.0) * strength;
	COLOR.a *= level > 0.0 ? min(1.0, floor(level * STEPS + threshold(ivec2(pixel))) / STEPS) : 0.0;
}
