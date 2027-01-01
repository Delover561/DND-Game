shader_type canvas_item;
render_mode unshaded;

// One mask pixel = one grid cell. Linear sampling makes the perimeter soft,
// while a fully covered cell has opaque clouds for players.
uniform sampler2D fog_mask : filter_linear, repeat_disable;
uniform vec2 map_cells = vec2(40.0, 30.0);
uniform float master_opacity : hint_range(0.0, 1.0) = 1.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x), f.y);
}

float cloud_noise(vec2 p) {
	float n = 0.0;
	float amp = 0.56;
	for (int i = 0; i < 4; i++) {
		n += value_noise(p) * amp;
		p = mat2(vec2(1.62, 1.18), vec2(-1.18, 1.62)) * p + vec2(3.1, 5.8);
		amp *= 0.5;
	}
	return n;
}

void fragment() {
	float mask = texture(fog_mask, UV).r;
	vec2 pos = UV * map_cells;
	vec2 drift = vec2(TIME * 0.055, -TIME * 0.028);
	float large = cloud_noise(pos * 0.43 + drift);
	float fine = cloud_noise(pos * 0.93 - drift * 1.6 + vec2(8.0, 16.0));
	float mist = smoothstep(0.24, 0.78, large * 0.68 + fine * 0.32);
	// Noise only distorts a narrow band at the edge, never exposes dense fog.
	float edge = mask + (fine - 0.5) * 0.48 * 4.0 * mask * (1.0 - mask);
	float alpha = smoothstep(0.04, 0.92, edge) * master_opacity;
	vec3 deep = vec3(0.14, 0.19, 0.23);
	vec3 silver = vec3(0.57, 0.65, 0.69);
	vec3 color = mix(deep, silver, mist);
	COLOR = vec4(color, alpha);
}
