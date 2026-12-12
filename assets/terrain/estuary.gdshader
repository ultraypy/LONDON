shader_type canvas_item;
render_mode unshaded;

uniform sampler2D meadow : source_color, filter_linear, repeat_disable;
uniform sampler2D current : source_color, filter_linear, repeat_disable;
varying vec2 plane;

void vertex() {
	plane = VERTEX;
}

// Fold at tile edges, with a second scale to break up reflected motifs.
vec2 folded(vec2 point) {
	return abs(fract(point * 0.5) * 2.0 - 1.0);
}

void fragment() {
	float north = plane.y - UV.x;
	float south = UV.y - plane.y;
	float depth = min(north, south);
	vec2 grass_uv = plane / vec2(1062.0, 658.0) + vec2(0.47, 1.56);
	vec2 wind = sin(plane.yx * vec2(0.016, 0.010));
	float wash = texture(meadow, folded(grass_uv * 0.39 + vec2(0.12, 0.46))).r;
	vec3 grass = texture(meadow, folded(grass_uv + 0.02 * wind + 0.009 * (wash - 0.64))).rgb;
	float value = dot(grass, vec3(0.36, 0.56, 0.08)) - 0.61;
	float sunlight = sin(plane.x * 0.012 + wind.x) * cos(plane.y * 0.017 + wind.y);
	vec3 field = vec3(0.633, 0.679, 0.448) + value * 0.82
		+ (wash - 0.64) * vec3(0.54, 0.28, 0.10) + (grass.b - 0.24) * vec3(0.12, 0.05, 0.28)
		+ sunlight * vec3(0.052, 0.032, 0.019);
	vec3 paint = field;
	if (depth > -46.0) {
		vec2 water_uv = plane / vec2(1286.0, 539.0) + vec2(0.51, 0.028);
		vec3 water = texture(current, folded(water_uv + wind * vec2(0.003, 0.006))).rgb;
		float ripple = water.g - 0.506;
		float tide = depth + ripple * 8.0 + value * 5.0;
		float ledge = (north < south ? 6.2 : 2.1) + 1.9 * sin(plane.x * 0.047);
		float beach = tide + ledge + 8.0 + 60.0 * (wash - 0.64) + 34.0 * value + wind.y * 6.0;
		vec3 mud = vec3(0.756, 0.68, 0.51) + value * 1.35 + ripple * 0.73;
		paint = mix(field, mud, smoothstep(-10.0, 3.0, beach));
		vec3 slope = vec3(0.473, 0.391, 0.292) + value * 1.4 + ripple * 1.4;
		paint = mix(paint, slope, smoothstep(-2.0, 0.8, tide + ledge + value * 23.0));
		paint *= 0.72 + 0.28 * smoothstep(0.0, 5.5, -tide);
		vec3 channel = water * vec3(1.08, 1.11, 1.10) + 0.037 + 0.017 * wind.y;
		vec3 shallows = vec3(0.38, 0.497, 0.441) + ripple * 1.35 + value * 0.19;
		channel = mix(shallows, channel, smoothstep(0.0, 47.0, tide + 26.0 * ripple));
		float glint = 1.0 - smoothstep(0.0, 1.6, abs(tide - 1.2));
		channel += glint * clamp(ripple * 2.3 + 0.14, 0.0, 0.48);
		paint = mix(paint, channel, smoothstep(-0.6, 0.75, tide));
	}
	COLOR = vec4(paint, 1.0);
}
