#include <metal_stdlib>
using namespace metal;

constant float PI = 3.14159265;

struct Quad {
	float4x4 model_view;
	float4 uv;
	float4 tint;
	float2 size;
	float radius, border, soft, add, textured, fade;
};

struct Lens {
	float4x4 proj;
	float2 offset;
	float2 jitter;
	float focus;
};

struct V {
	float4 pos [[position]];
	float2 local;
	float2 uv;
};

vertex V quad_vs(uint id [[vertex_id]], constant Quad &q [[buffer(0)]], constant Lens &l [[buffer(1)]]) {
	float2 corner = float2(id & 1, (id >> 1) & 1);
	float2 local = (corner * 2.0 - 1.0) * (q.size * 0.5 + q.soft + 2.0);
	float4 p = q.model_view * float4(local, 0.0, 1.0);
	p.xy += l.offset * (-p.z / l.focus - 1.0);

	V v;
	v.pos = l.proj * p;
	v.pos.xy += l.jitter * v.pos.w;
	v.pos.z = 0.5 * v.pos.w;
	v.local = local;
	v.uv = q.uv.xy + float2(local.x / q.size.x + 0.5, 0.5 - local.y / q.size.y) * q.uv.zw;
	return v;
}

fragment float4 quad_fs(V v [[stage_in]], constant Quad &q [[buffer(0)]], texture2d<float> tex [[texture(0)]]) {
	constexpr sampler s(filter::linear, mip_filter::linear, max_anisotropy(8), address::clamp_to_edge);
	float2 half_size = q.size * 0.5;
	float r = min(q.radius, min(half_size.x, half_size.y));
	float2 edge = abs(v.local) - half_size + r;
	float d = length(max(edge, 0.0)) + min(max(edge.x, edge.y), 0.0) - r;
	float aa = max(fwidth(d), 0.001);
	float cover = clamp(0.5 - d / aa, 0.0, 1.0);
	if (q.soft > 0.0) {
		float k = 1.0 - smoothstep(-q.soft, q.soft, d);
		cover = k * k;
	}
	if (q.border > 0.0) cover *= clamp(0.5 + (d + q.border) / aa, 0.0, 1.0);
	if (q.fade > 0.0) cover *= pow(saturate(1.0 - (half_size.y - v.local.y) / (q.size.y * q.fade)), 2.0);

	float4 texel = q.textured > 0.5 ? tex.sample(s, v.uv, bias(-0.4)) : float4(1.0);
	float a = q.tint.a * cover;
	return float4(texel.rgb * q.tint.rgb * a, q.add > 0.5 ? 0.0 : texel.a * a);
}

struct Screen {
	float4 pos [[position]];
	float2 uv;
};

vertex Screen screen_vs(uint id [[vertex_id]]) {
	float2 p = float2((id << 1) & 2, id & 2);
	Screen v;
	v.pos = float4(p * float2(2.0, -2.0) + float2(-1.0, 1.0), 0.0, 1.0);
	v.uv = p;
	return v;
}

struct Sky {
	float4 eye, right, up, forward;
	float4 glow;
	float4 line;
	float2 tan_half;
	float2 lens;
	float2 glow_at;
	float focus, floor_y, grid, scroll, streaks, time;
};

float hash(float2 p) {
	return fract(sin(dot(p, float2(127.1, 311.7))) * 43758.5453);
}

fragment float4 sky_fs(Screen v [[stage_in]], constant Sky &k [[buffer(0)]]) {
	float2 ndc = float2(v.uv.x * 2.0 - 1.0, 1.0 - v.uv.y * 2.0);
	float3 dir = k.forward.xyz + k.right.xyz * ndc.x * k.tan_half.x + k.up.xyz * ndc.y * k.tan_half.y;
	float3 origin = k.eye.xyz + k.right.xyz * k.lens.x + k.up.xyz * k.lens.y;
	dir = normalize(k.eye.xyz + dir * k.focus - origin);

	float3 color = float3(0.0017, 0.0017, 0.0028);
	float2 g = (ndc - k.glow_at) * float2(1.0, 1.6);
	color += k.glow.rgb * k.glow.a * exp(-dot(g, g) * 1.6);

	// Radial light streaks, for the warp.
	if (k.streaks > 0.0) {
		float angle = atan2(ndc.y, ndc.x * 1.777) / (2.0 * PI);
		float lane = floor(angle * 240.0);
		float radius = length(ndc * float2(1.777, 1.0));
		float run = fract(hash(float2(lane, 1.0)) + k.time * (0.7 + hash(float2(lane, 2.0))) - radius * 0.35);
		float streak = pow(run, 14.0) * step(0.72, hash(float2(lane, 3.0))) * smoothstep(0.25, 1.4, radius);
		color += mix(float3(0.5, 0.6, 1.0), float3(1.0, 0.25, 0.04), step(0.6, hash(float2(lane, 4.0)))) * streak * k.streaks * 2.5;
	}

	if (k.grid > 0.0 && dir.y < -0.001) {
		float s = (k.floor_y - origin.y) / dir.y;
		float3 hit = origin + dir * s;
		float2 cell = (hit.xz + float2(0.0, k.scroll)) / 160.0;
		float2 width = max(fwidth(cell), 0.0001);
		float2 dist = abs(fract(cell - 0.5) - 0.5) / width;
		float lines = 1.0 - min(min(dist.x, dist.y), 1.0);
		float far = exp(-s / 2600.0);
		color += k.line.rgb * lines * far * k.grid;
		color += k.glow.rgb * 0.5 * k.glow.a * exp(-dot(hit.xz, hit.xz) / 900000.0) * k.grid;
	}
	return float4(color, 1.0);
}

fragment float4 add_fs(Screen v [[stage_in]], texture2d<float> tex [[texture(0)]], constant float &weight [[buffer(0)]]) {
	constexpr sampler s(filter::linear, address::clamp_to_edge);
	return float4(tex.sample(s, v.uv).rgb * weight, 1.0);
}

fragment float4 down_fs(Screen v [[stage_in]], texture2d<float> tex [[texture(0)]], constant float &threshold [[buffer(0)]]) {
	constexpr sampler s(filter::linear, address::clamp_to_edge);
	float2 px = 1.0 / float2(tex.get_width(), tex.get_height());
	float3 c = tex.sample(s, v.uv + px * float2(-1, -1)).rgb + tex.sample(s, v.uv + px * float2(1, -1)).rgb +
		tex.sample(s, v.uv + px * float2(-1, 1)).rgb + tex.sample(s, v.uv + px * float2(1, 1)).rgb;
	c *= 0.25;
	if (threshold > 0.0) {
		float peak = max(c.r, max(c.g, c.b));
		c *= max(peak - threshold, 0.0) / max(peak, 0.001);
	}
	return float4(c, 1.0);
}

fragment float4 up_fs(Screen v [[stage_in]], texture2d<float> tex [[texture(0)]]) {
	constexpr sampler s(filter::linear, address::clamp_to_edge);
	float2 px = 1.0 / float2(tex.get_width(), tex.get_height());
	float3 c = tex.sample(s, v.uv).rgb * 4.0;
	c += (tex.sample(s, v.uv + float2(px.x, 0)).rgb + tex.sample(s, v.uv - float2(px.x, 0)).rgb +
		tex.sample(s, v.uv + float2(0, px.y)).rgb + tex.sample(s, v.uv - float2(0, px.y)).rgb) * 2.0;
	c += tex.sample(s, v.uv + px).rgb + tex.sample(s, v.uv - px).rgb +
		tex.sample(s, v.uv + float2(px.x, -px.y)).rgb + tex.sample(s, v.uv + float2(-px.x, px.y)).rgb;
	return float4(c / 16.0, 1.0);
}

struct Grade {
	float2 ripple_at;
	float ripple_radius, ripple;
	float aberration, flash, vignette, bloom, grain, frame, dim, glitch;
};

float3 encode(float3 c) {
	return select(1.055 * pow(c, 1.0 / 2.4) - 0.055, c * 12.92, c <= 0.0031308);
}

fragment float4 grade_fs(Screen v [[stage_in]], texture2d<float> scene [[texture(0)]], texture2d<float> bloom [[texture(1)]],
	constant Grade &g [[buffer(0)]]) {
	constexpr sampler s(filter::linear, address::clamp_to_edge);
	float2 uv = v.uv;
	float2 aspect = float2(1.777, 1.0);

	float2 from = (uv - g.ripple_at) * aspect;
	float dist = length(from);
	float ring = exp(-pow((dist - g.ripple_radius) / 0.07, 2.0)) * g.ripple;
	uv -= normalize(from + 0.0001) / aspect * ring * 0.06;

	if (g.glitch > 0.0) {
		float band = floor(uv.y * 28.0);
		float pick = hash(float2(band, floor(g.frame / 2.0)));
		uv.x += step(0.75, pick) * (pick - 0.87) * g.glitch;
	}

	float2 centred = uv - 0.5;
	float2 shift = centred * dot(centred, centred) * (g.aberration + ring * 0.12 + g.glitch * 0.3);
	float3 color;
	color.r = scene.sample(s, uv + shift).r;
	color.g = scene.sample(s, uv).g;
	color.b = scene.sample(s, uv - shift).b;
	color += bloom.sample(s, uv).rgb * g.bloom;

	color *= 1.0 - g.vignette * smoothstep(0.25, 0.85, length(centred * float2(1.1, 1.0)));
	// Squared: in linear light a weak flash would lift the blacks to grey.
	color += float3(1.0, 0.82, 0.68) * g.flash * g.flash;
	color *= 1.0 - g.dim;

	color = select(color, 0.8 + 0.2 * (1.0 - exp(-(color - 0.8) / 0.2)), color > 0.8);
	float3 out = encode(saturate(color));
	out += (hash(v.pos.xy + fract(g.frame * 0.137) * 91.0) - 0.5) * g.grain;
	return float4(out, 1.0);
}
