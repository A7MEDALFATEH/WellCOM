shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled, fog_disabled;

const vec3 SUN = vec3(-0.570, 0.105, -0.815);
varying vec3 dome_direction;

void vertex() {
	dome_direction = VERTEX;
}

float grain(vec2 uv) {
	return fract(sin(dot(uv, vec2(127.1, 311.7))) * 43758.5453123);
}

float patch(vec2 uv) {
	vec2 cell = floor(uv);
	vec2 blend = fract(uv);
	blend = blend * blend * (3.0 - 2.0 * blend);
	return mix(
		mix(grain(cell), grain(cell + vec2(1.0, 0.0)), blend.x),
		mix(grain(cell + vec2(0.0, 1.0)), grain(cell + vec2(1.0)), blend.x),
		blend.y
	);
}

void fragment() {
	vec3 ray = normalize(dome_direction);
	float horizon = max(ray.y, 0.0);
	float solar = max(dot(ray, SUN), 0.0);
	float climb = smoothstep(0.0, 0.55, horizon);
	vec3 low = mix(vec3(0.50, 0.51, 0.55), vec3(0.93, 0.68, 0.43), pow(solar, 4.0));
	vec3 color = mix(low, vec3(0.22, 0.38, 0.56), climb);
	color = mix(color, vec3(0.14, 0.25, 0.40), smoothstep(0.35, 0.90, horizon) * 0.5);
	color += vec3(0.27, 0.12, 0.035) * pow(solar, 20.0);
	color += vec3(0.17, 0.10, 0.035) * pow(solar, 130.0);
	vec2 cloud_uv = vec2(atan(ray.x, -ray.z) * 3.8, horizon * 23.0);
	float bands = patch(cloud_uv) * .54 + patch(cloud_uv * 2.62 + vec2(1.5, -0.7)) * .29;
	bands += patch(cloud_uv * 5.35 + vec2(-7.0, 3.0)) * .17;
	float clouds = smoothstep(.54, .73, bands);
	clouds *= smoothstep(.025, .10, horizon) * (1.0 - smoothstep(.21, .51, horizon));
	vec3 cloud_tint = mix(vec3(.60, .65, .71), vec3(.93, .70, .50), pow(solar, 6.0));
	color = mix(color, cloud_tint, clouds * .35);
	float sun = smoothstep(.99948, .99976, solar);
	color = mix(color, vec3(1.0, .86, .55), sun);
	ALBEDO = clamp(color, vec3(0.0), vec3(1.0));
}
