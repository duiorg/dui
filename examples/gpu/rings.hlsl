// The example's shader for Direct3D 12, as rings.vert and rings.frag (scripts/dxil.nu compiles it).
// SDL's D3D12 backend binds fragment uniform buffers at space3.
cbuffer U : register(b0, space3) {
	float2 size;
	float time;
};

float4 vs(uint id : SV_VertexID) : SV_Position {
	float2 p = float2((id << 1) & 2, id & 2);
	return float4(p * 2.0 - 1.0, 0.0, 1.0);
}

float4 fs(float4 pos : SV_Position) : SV_Target0 {
	float2 p = (pos.xy - size * 0.5) / size.y;
	float rings = 0.5 + 0.5 * sin(length(p) * 40.0 - time * 3.0);
	return float4(lerp(float3(0.10, 0.12, 0.30), float3(0.30, 0.75, 0.95), rings), 1.0);
}
