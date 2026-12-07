shader_type spatial;

uniform vec4 ochre : source_color = vec4(0.53, 0.34, 0.22, 1.0);
uniform vec4 amber_sand : source_color = vec4(0.69, 0.46, 0.30, 1.0);
uniform vec4 distant_clay : source_color = vec4(0.50, 0.36, 0.31, 1.0);

varying vec3 terrain_point;

float pebble(vec2 point) {
	return fract(sin(dot(point, vec2(127.1, 311.7))) * 43758.5453123);
}

float tone(vec2 point) {
	vec2 cell = floor(point);
	vec2 blend = smoothstep(vec2(0.0), vec2(1.0), fract(point));
	return mix(
		mix(pebble(cell), pebble(cell + vec2(1.0, 0.0)), blend.x),
		mix(pebble(cell + vec2(0.0, 1.0)), pebble(cell + vec2(1.0)), blend.x),
		blend.y
	);
}

void vertex() {
	terrain_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 surface = terrain_point.xz;
	float banks = tone(surface * 0.063) * 0.66 + tone(surface * 0.18) * 0.34;
	float loess = sin(dot(surface, vec2(5.6, 3.5)) + banks * 13.5) * 0.024;
	float grains = (tone(surface * 18.0) - 0.5) * 0.12;
	float distance_patina = smoothstep(21.0, 91.0, length(surface));
	vec3 clay = mix(ochre.rgb, amber_sand.rgb, smoothstep(0.14, 0.92, banks));
	clay = mix(clay, distant_clay.rgb * (0.83 + banks * 0.38), distance_patina);
	ALBEDO = clay * (0.97 + loess + grains);
	ROUGHNESS = 0.93;
	SPECULAR = 0.18;
}
