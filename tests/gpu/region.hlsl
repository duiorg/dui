// The GPU test's region shader for Direct3D 12, as region.vert and region.frag (scripts/dxil.nu).
float4 vs(uint id : SV_VertexID) : SV_Position {
	float2 p = float2((id << 1) & 2, id & 2);
	return float4(p * 2.0 - 1.0, 0.0, 1.0);
}

float4 fs(float4 pos : SV_Position) : SV_Target0 {
	return (pos.x < 36.0 && pos.y < 10.0) ? float4(1.0, 1.0, 0.0, 1.0) : float4(0.0, 0.0, 0.0, 0.0);
}
