#version 450
// rings.vert and rings.frag: the example's shader for Vulkan, as SHADER in metal_darwin.odin
// (scripts/spirv.nu compiles them).
void main() {
	vec2 p = vec2((gl_VertexIndex << 1) & 2, gl_VertexIndex & 2);
	gl_Position = vec4(p * 2.0 - 1.0, 0.0, 1.0);
}
