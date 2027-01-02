shader_type canvas_item;
// Gli occhi e le crepe della Nenia. Nel rosso c'è un numero, non un colore: 8 gli occhi, da 1 a 6 le crepe. Si vedono anche al buio.

uniform vec3 colour : source_color = vec3(0.72, 0.28, 0.97);
uniform vec3 pale : source_color = vec3(0.94, 0.80, 1.0);
uniform float cracks = 0.0; // quante crepe ci sono: la parte dopo la virgola è quanto si vede l'ultima

void fragment() {
	vec4 map = texture(TEXTURE, UV);
	float number = round(map.r * 255.0 / 30.0);
	float shown = number > 7.0 ? 1.0 : clamp(cracks - number + 1.0, 0.0, 1.0);
	COLOR = vec4(mix(colour, pale, number > 7.0 ? 0.45 * map.a : 0.15), map.a * shown * COLOR.a);
}
