#version 450
layout(location = 0) out vec4 color;
// SDL's Vulkan backend binds fragment uniform buffers at set 3.
layout(std140, set = 3, binding = 0) uniform U {
	vec2 size;
	float time;
} u;
void main() {
	vec2 p = (gl_FragCoord.xy - u.size * 0.5) / u.size.y;
	float rings = 0.5 + 0.5 * sin(length(p) * 40.0 - u.time * 3.0);
	color = vec4(mix(vec3(0.10, 0.12, 0.30), vec3(0.30, 0.75, 0.95), rings), 1.0);
}
