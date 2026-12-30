// Retino ordinato 4x4: evita le bande nelle sfumature scure.
float bayer2(vec2 a) {
	a = floor(a);
	return fract(a.x * 0.5 + a.y * a.y * 0.75);
}

float bayer4(vec2 a) {
	return bayer2(a * 0.5) * 0.25 + bayer2(a);
}

// Quanto è già giorno in un punto, da 0 a 1. Il chiaro arriva da un lato, a gradini retinati larghi: ogni quadretto
// passa piano dal buio al giorno. `way`: dal faro, in pixel.
float daylight(float amount, vec2 way, float dither) {
	// Al faro vale come DAY_SPREAD e DAY_LAG di ending.gd.
	float here = clamp(amount * 2.5 - 0.75 + dot(way, vec2(-0.94, -0.34)) / 420.0, 0.0, 1.0);
	here = mix(here, here * here * (3.0 - 2.0 * here), 0.3);
	return amount > 0.0 ? floor(here * 14.0 + dither * 0.98) / 14.0 : 0.0;
}
