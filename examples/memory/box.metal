#include <metal_stdlib>
using namespace metal;

struct Instance {
	float4 pos;   // w: kind, see Kind in stage.odin
	float4 size;  // w: glow
	float4 color;
};

struct Uniforms {
	float4x4 view_proj;
	float4 eye;
};

struct V {
	float4 pos [[position]];
	float3 world;
	float3 view;
	float3 normal;
	float2 uv;
	float2 face;
	float4 color;
	float glow;
	float kind;
};

vertex V box_vs(uint vid [[vertex_id]], uint iid [[instance_id]], constant Instance *list [[buffer(0)]],
	constant Uniforms &u [[buffer(1)]]) {
	constant Instance &it = list[iid];
	const float2 corners[6] = {{0, 0}, {1, 0}, {0, 1}, {0, 1}, {1, 0}, {1, 1}};
	int face = vid / 6;
	int axis = face / 2;
	int au = (axis + 1) % 3;
	int av = (axis + 2) % 3;
	float side = (face % 2) ? 1.0 : -1.0;
	float2 c = corners[vid % 6];

	float3 local = 0;
	local[axis] = side * 0.5;
	local[au] = c.x - 0.5;
	local[av] = c.y - 0.5;
	float3 normal = 0;
	normal[axis] = side;

	V v;
	v.world = it.pos.xyz + local * it.size.xyz;
	v.view = u.eye.xyz - v.world;
	v.pos = u.view_proj * float4(v.world, 1.0);
	v.normal = normal;
	v.uv = c;
	v.face = float2(it.size[au], it.size[av]);
	v.color = it.color;
	v.glow = it.size.w;
	v.kind = it.pos.w;
	return v;
}

float hash(float2 p) {
	return fract(sin(dot(p, float2(127.1, 311.7))) * 43758.5453);
}

// Rectangles of circuitry, as a die photo shows them: blocks of different shades with fine stripes.
float3 circuits(float3 base, float2 at) {
	float2 size = float2(0.55, 0.42);
	float2 block = floor(at / size);
	float shade = hash(block);
	float2 inside = fract(at / size);
	float along = shade > 0.5 ? at.x : at.y;
	float pitch = 0.07 + 0.06 * hash(block + 7.0);
	float stripe = smoothstep(0.2, 0.8, abs(fract(along / pitch) * 2.0 - 1.0));
	float rim = step(min(min(inside.x, 1.0 - inside.x), min(inside.y, 1.0 - inside.y)), 0.04);
	float3 tint = mix(base, base.zxy, 0.3 * hash(block + 3.0));
	float3 c = tint * (0.75 + 0.5 * shade) + 0.05 * stripe * (0.4 + shade);
	return mix(c, c * 1.6 + 0.04, rim * 0.5);
}

// Board with copper traces and the odd via.
float3 board(float3 base, float2 at) {
	float2 lane = floor(at / 0.16);
	float2 inside = fract(at / 0.16);
	float2 run = floor(at / 1.3);
	bool across = hash(run) > 0.5;
	float on = step(0.5, hash(float2(across ? lane.y : lane.x, across ? run.x : run.y)));
	float trace = on * step(abs((across ? inside.y : inside.x) - 0.5), 0.17);
	float via = step(0.94, hash(lane + 11.0)) * step(length(inside - 0.5), 0.34);
	float3 c = base + float3(0.012, 0.05, 0.025) * trace;
	return mix(c, float3(0.55, 0.47, 0.22), via * 0.55);
}

fragment float4 box_fs(V v [[stage_in]]) {
	int kind = int(v.kind + 0.5);
	if (kind == 2) {
		if (v.normal.y < 0.5) discard_fragment();
		float2 d = (v.uv - 0.5) * 2.0;
		float a = v.color.a * pow(saturate(1.0 - length(d)), 2.0);
		return float4(v.color.rgb * a, a);
	}
	if (kind == 1) {
		if (v.normal.y < 0.5) discard_fragment();
		float2 cell = v.world.xz / 1.4;
		float2 w = max(fwidth(cell), 0.0001);
		float2 dist = abs(fract(cell - 0.5) - 0.5) / w;
		float line = 1.0 - min(min(dist.x, dist.y), 1.0);
		float far = exp(-length(v.world.xz) / 18.0);
		float3 c = float3(0.035, 0.043, 0.075) + float3(0.10, 0.13, 0.24) * line * far;
		c = mix(float3(0.027, 0.031, 0.055), c, saturate(far * 2.2));
		return float4(c, 1.0);
	}

	float3 light = normalize(float3(-0.35, 0.85, 0.45));
	float lit = 0.46 + 0.54 * max(dot(v.normal, light), 0.0);
	float shine = max(dot(v.normal, normalize(light + normalize(v.view))), 0.0);
	bool top = v.normal.y > 0.5;
	float3 base = v.color.rgb;
	float3 spec = 0.0;

	if (kind == 3 && top) {
		base = circuits(base, v.world.xz);
		float3 sheen = 0.5 + 0.5 * cos(v.world.x * 0.7 + v.world.z * 0.5 + float3(0, 2.1, 4.2));
		spec = sheen * pow(shine, 8.0) * 0.09;
	} else if (kind == 4 && top) {
		base = board(base, v.world.xz);
	} else if (kind == 5) {
		spec = (base + 0.4) * pow(shine, 24.0) * 0.6;
		lit *= 0.9 + 0.25 * sin((v.world.x + v.world.z) * 2.0);
	} else if (kind == 6) {
		spec = pow(shine, 12.0) * 0.12;
		if (top) {
			base *= 0.92 + 0.16 * hash(floor(v.world.xz * 40.0));
			// The pin 1 dot.
			float dot_mark = 1.0 - step(0.09, length(v.uv * v.face - float2(0.22)));
			if (min(v.face.x, v.face.y) > 0.5) base += 0.22 * dot_mark;
		}
	}

	float3 c = base * lit + spec;
	float edge_dist = min(min(v.uv.x, 1.0 - v.uv.x) * v.face.x, min(v.uv.y, 1.0 - v.uv.y) * v.face.y);
	float edge = 1.0 - smoothstep(0.0, 0.03, edge_dist);
	c = mix(c, min(v.color.rgb * 1.6 + 0.08, 1.0), edge * 0.55);

	// A memory cell: a round capacitor sunk in its square.
	if (kind == 7 && top) {
		float2 d = (v.uv - 0.5) * 2.0;
		float r = length(d);
		float aa = max(fwidth(r), 0.001);
		float disc = 1.0 - smoothstep(0.72 - aa, 0.72 + aa, r);
		float rim = disc * smoothstep(0.48, 0.72, r);
		c = mix(c * 0.6, min(v.color.rgb * 1.2 + 0.04, 1.0), disc);
		c += rim * 0.16 * saturate(0.6 - d.x - d.y);
	}

	c = mix(c, min(v.color.rgb * 1.2 + 0.08, 1.0), saturate(v.glow));
	return float4(c * v.color.a, v.color.a);
}
