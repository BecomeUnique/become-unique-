shader_type canvas_item;
// Miniature-lens blur at the top and bottom, cold grade, vignette and grain.

uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear_mipmap;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	float blur = smoothstep(0.24, 0.56, abs(SCREEN_UV.y - 0.52));
	vec2 r = SCREEN_PIXEL_SIZE * blur * 5.0;
	vec3 c = textureLod(screen, SCREEN_UV, blur * 1.5).rgb * 2.0;
	c += textureLod(screen, SCREEN_UV + vec2(r.x, r.y * 0.4), blur * 2.0).rgb;
	c += textureLod(screen, SCREEN_UV + vec2(-r.x, -r.y * 0.4), blur * 2.0).rgb;
	c += textureLod(screen, SCREEN_UV + vec2(r.x * 0.4, -r.y), blur * 2.0).rgb;
	c += textureLod(screen, SCREEN_UV + vec2(-r.x * 0.4, r.y), blur * 2.0).rgb;
	c /= 6.0;
	float l = dot(c, vec3(0.3, 0.59, 0.11));
	vec3 graded = mix(vec3(0.055, 0.06, 0.12), vec3(0.97, 0.97, 0.95), smoothstep(0.0, 1.0, l));
	c = mix(c, graded, 0.6);
	vec2 d = SCREEN_UV - 0.5;
	c *= 1.0 - dot(d, d) * 0.75;
	c += (hash(SCREEN_UV * 911.0 + fract(TIME)) - 0.5) * 0.035;
	COLOR = vec4(c, 1.0);
}
