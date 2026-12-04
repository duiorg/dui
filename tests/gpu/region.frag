#version 450
layout(location = 0) out vec4 color;
void main() {
	color = (gl_FragCoord.x < 36.0 && gl_FragCoord.y < 10.0) ? vec4(1.0, 1.0, 0.0, 1.0) : vec4(0.0);
}
