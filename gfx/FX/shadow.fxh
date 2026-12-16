PixelShader = 
{
	Code
	[[
		float CalculateShadow( float4 vShadowProj, sampler2DShadow ShadowSample )
		{
			float4 vTexCoords[5]; // Generate the texture co-ordinates for a PCF kernel
			float fTexelSize = 0.5f / 2048.0f; // Texel size

			// Generate the tecture co-ordinates for the specified depth-map size
			vTexCoords[0] = vShadowProj + float4( -fTexelSize, 0.0f, 0.0f, 0.0f );
			vTexCoords[1] = vShadowProj + float4( 0.0f, fTexelSize, 0.0f, 0.0f );
			vTexCoords[2] = vShadowProj + float4(  fTexelSize, 0.0f, 0.0f, 0.0f );
			vTexCoords[3] = vShadowProj + float4( 0.0f, -fTexelSize, 0.0f, 0.0f );
			vTexCoords[4] = vShadowProj;
			const float fBias = 0.001f;
			float fShadowTerm = 0.0f;
			for( int i = 0; i < 5; i++ ) // Sample each of them checking whether the pixel under test is shadowed or not
			{
				float A = tex2Dproj( ShadowSample, vTexCoords[i] ).r;
				float B = vShadowProj.z - fBias;
				fShadowTerm += ( A < 0.99f && A < B ) ? 0.1f : 1.0f; // Texel is shadowed
			}
			fShadowTerm = fShadowTerm / 5.0f; // Get the average
			return fShadowTerm;
		}

		float ShadowRawFromSample( float4 vScreenSpaceSample ) // GetShadowScaled split in two, so a shader that needs the shadow at several strengths samples the shadow map once. GetShadowScaled( s, uv, tex ) == ApplyShadowScale( s, GetShadowRaw( uv, tex ) ). For shaders that also read the fog of war from the same fetch of this buffer (the .y/.z channels, see ApplyFOW)
		{
			float vShadowValue = vScreenSpaceSample.r;
			vShadowValue += (1.0 - ShadowFadeFactor); //Hide shadow after a certain distance
			return saturate( vShadowValue );
		}

		float GetShadowRaw( in float4 vBlurTexCoord, in sampler2DShadow ShadowSample )
		{
			return ShadowRawFromSample( tex2Dproj( ShadowSample, vBlurTexCoord ) );
		}

		float ApplyShadowScale( float fScaler, float vShadowValue )
		{
			fScaler = saturate( fScaler );
			return ( 1.0 - fScaler ) + fScaler * vShadowValue;
		}

		float GetShadowScaled( float fScaler, in float4 vBlurTexCoord, in sampler2DShadow ShadowSample )
		{
			return ApplyShadowScale( fScaler, GetShadowRaw( vBlurTexCoord, ShadowSample ) );
		}
	]]
}