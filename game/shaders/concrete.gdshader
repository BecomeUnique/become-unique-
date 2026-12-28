shader_type spatial;
// Board-marked concrete in object space, so the pattern travels with a moving block.

uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 offset;
uniform vec3 tint : source_color = vec3(0.62, 0.62, 0.65);
uniform float bump = 0.028;

varying vec3 local_pos;
varying vec3 local_normal;

vec3 triplanar(vec3 p, vec3 w) {
	return texture(grain, p.zy).rgb * w.x + texture(grain, p.xz).rgb * w.y + texture(grain, p.xy).rgb * w.z;
}

void vertex() {
	local_pos = VERTEX + offset;
	local_normal = NORMAL;
}

void fragment() {
	vec3 w = pow(abs(local_normal), vec3(6.0));
	w /= dot(w, vec3(1.0));
	vec3 broad = triplanar(local_pos * 0.045, w);
	vec3 fine = triplanar(local_pos * 0.23, w);
	float side = 1.0 - w.y;
	float row = abs(fract(local_pos.y / 1.3) - 0.5);
	float soft = fwidth(local_pos.y / 1.3);
	float board = smoothstep(0.485 - soft, 0.5, row) * side * 0.6;
	float streak = texture(grain, vec2((local_pos.x + local_pos.z) * 0.02, local_pos.y * 0.35)).g * side;
	float pits = smoothstep(0.72, 0.95, fine.b) * 0.6;
	float height = fine.r * 0.7 + broad.r * 0.3 - pits * 0.6 - board * 0.35;

	ALBEDO = tint * (0.62 + broad.g * 0.4 + fine.r * 0.28 + streak * 0.16 - pits * 0.3 - board * 0.16);
	ROUGHNESS = 0.94;
	SPECULAR = 0.2;

	// Screen-space bump: no tangents needed.
	vec3 px = dFdx(VERTEX);
	vec3 py = dFdy(VERTEX);
	vec3 r1 = cross(py, NORMAL);
	vec3 r2 = cross(NORMAL, px);
	float det = dot(px, r1);
	vec3 grad = sign(det) * (dFdx(height) * r1 + dFdy(height) * r2);
	NORMAL = normalize(abs(det) * NORMAL - bump * grad);
}
