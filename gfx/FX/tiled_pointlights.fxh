PixelShader =
{
	ConstantBuffer( 2, 62 ) # after shadowmap constants
	{
		float4 GridStart_InvCellSize;
	}

	Code
	[[
		static const float2 INV_LIGHT_INDEX_TEXTURE_SIZE = float2(1.0 / 64.0, 1.0 / 64.0);
		static const float INV_LIGHT_DATA_TEXTURE_SIZE = float(1.0 / 128.0);
		float2 GetLightIndexUV(float3 WorldSpacePos)
		{
			float2 XZ = WorldSpacePos.xz;
			XZ -= GridStart_InvCellSize.xy;
			float2 cellIndex = XZ * GridStart_InvCellSize.zw;
			return cellIndex * INV_LIGHT_INDEX_TEXTURE_SIZE;
		}
		void CalculatePointLights(LightingProperties aProperties, in sampler2D LightDataSampler, in sampler2D LightIndexMapSampler, inout float3 aDiffuseLightOut, inout float3 aSpecularLightOut)
		{
			float2 LightIndexUV = GetLightIndexUV(aProperties._WorldSpacePos);
			float4 LightIndices = tex2Dlod(LightIndexMapSampler, float4(LightIndexUV, 0, 0));
			float3 vToCameraDir = normalize(vCamPos - aProperties._WorldSpacePos); // Loop-invariant; computed once instead of per light (removed by the compiler on the improved Blinn-Phong path, which doesn't use it)
			for (int i = 0; i < 4; ++i)
			{
				float LightIndex = LightIndices[i] * 255.0;
				if (LightIndex >= 255.0)
					break;
				float LightDataU = LightIndex * ( 2.0 * INV_LIGHT_DATA_TEXTURE_SIZE ) + 0.5 * INV_LIGHT_DATA_TEXTURE_SIZE; // Same texel centers as ( LightIndex * 2 + 0.5 ) / 128 and ( LightIndex * 2 + 1.5 ) / 128, as one mad + one add. Exact, since 1/128 is a power of two.
				float4 LightData1 = tex2Dlod(LightDataSampler, float4(LightDataU, 0, 0, 0));
				float4 LightData2 = tex2Dlod(LightDataSampler, float4(LightDataU + INV_LIGHT_DATA_TEXTURE_SIZE, 0, 0, 0));
				PointLight pointlight = GetPointLight(LightData1, LightData2);
				CalculatePointLight(pointlight, aProperties, vToCameraDir, aDiffuseLightOut, aSpecularLightOut);
			}
		}
	]]
}