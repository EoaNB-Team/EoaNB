PixelShader = 
{
	Code
	[[
		static const float HEIGHT_FOG_END = 15.0;
		static const float HEIGHT_FOG_START = 12.0;
		static const float HEIGHT_FOG_POW = 3.5;
		static const float HEIGHT_FOG_MAX = 1.0;
		static const float FOW_TRANSPARENCY_MIN = 0.3;
		static const float FOW_TRANSPARENCY_MAX = 0.9;
		static const float FOW_COLOR_MIN = 0.2;
		static const float FOW_COLOR_MAX = 1.0;
		static const float FOW_NOISE_TILING = 0.01;
		static const float FOW_NOISE_SPEED = 0.015;
		static const float3 BRIGHT_FOW_COLOR = float3(0.98, 0.93, 0.93);
		static const float3 DARK_FOW_COLOR = float3(0.08, 0.08, 0.1);
		static const float INTEL_CUTOFF = 0.7;
		float GetIntelFactor( float3 WorldPosition, in sampler2D IntelTex )
		{
			return tex2D( IntelTex, float2( ( ( WorldPosition.x + 0.5 ) / MAP_SIZE_X ) * FOW_POW2_X, ( (WorldPosition.z + 0.5 ) / MAP_SIZE_Y) ) * FOW_POW2_Y ).a;
		}

		float GetExtraFogFactor( float3 WorldPosition, in sampler2D ExtraFOW )
		{
			float sample = tex2D( ExtraFOW, float2( ( ( WorldPosition.x + 0.5 ) / MAP_SIZE_X ) * FOW_POW2_X, ( (WorldPosition.z + 0.5 - MAP_SIZE_Y ) / -MAP_SIZE_Y) ) * FOW_POW2_Y ).g;
			return sample * 2.0 - 1.0;
		}

		float GetHeightFogFactor( float3 vPos )
		{
			float vFactor = ( vPos.y - HEIGHT_FOG_END ) / ( HEIGHT_FOG_START - HEIGHT_FOG_END ); // x^3.5 == x^3 * sqrt(x): one sqrt + three muls instead of log2 + mul + exp2. Update this line if HEIGHT_FOG_POW is changed.
			vFactor = saturate( vFactor );
			vFactor = vFactor * vFactor * vFactor * sqrt( vFactor );
			return min( HEIGHT_FOG_MAX, vFactor );
		}

		float GetFOWTransparency( float3 WorldPosition, in sampler2D NoiseTex )
		{
			float Time = vFoWOpacity_FoWTime_SnowMudFade_MaxGameSpeed.y;
			float Noise = tex2D( NoiseTex, WorldPosition.xz * FOW_NOISE_TILING * 0.1 + Time * FOW_NOISE_SPEED * 0.1 * float2(0.7, 0.7) ).a * 2;
			Noise *= tex2D( NoiseTex, WorldPosition.xz * FOW_NOISE_TILING * 0.5 + Time * FOW_NOISE_SPEED * 0.5 * float2(-0.8, -0.2) ).a * 1.5;
			Noise *= tex2D( NoiseTex, WorldPosition.xz * FOW_NOISE_TILING * 1 + Time * FOW_NOISE_SPEED * 0.8 * float2(-0.1, -0.9) ).a;
			Noise = smoothstep(0.0, 1.6, Noise);
			return Noise;
		}

		float GetFOWColor( float3 WorldPosition, in sampler2D NoiseTex )
		{
			float Time = vFoWOpacity_FoWTime_SnowMudFade_MaxGameSpeed.y;
			float Color = tex2D( NoiseTex, WorldPosition.xz * FOW_NOISE_TILING * 0.5 + Time * FOW_NOISE_SPEED * 0.5 * float2(0.6, -0.2) ).g;
			return lerp(FOW_COLOR_MIN, FOW_COLOR_MAX, Color);
		}

		#ifndef FOW_DISABLE_INTEL_EARLY_OUT
			// Gradient versions of the noise fetches, for use inside a per-pixel branch. Every noise UV is WorldPosition.xz * Scale + Offset, so its screen-space gradient is ddx/ddy( WorldPosition.xz ) * Scale. This gives the same mip selection as the implicit tex2D.
			float GetFOWTransparencyGrad( float2 XZ, float2 vDX, float2 vDY, in sampler2D NoiseTex )
			{
				float Time = vFoWOpacity_FoWTime_SnowMudFade_MaxGameSpeed.y;
				const float S1 = FOW_NOISE_TILING * 0.1;
				const float S2 = FOW_NOISE_TILING * 0.5;
				const float S3 = FOW_NOISE_TILING * 1.0;
				float Noise = tex2Dgrad( NoiseTex, XZ * S1 + Time * FOW_NOISE_SPEED * 0.1 * float2(0.7, 0.7), vDX * S1, vDY * S1 ).a * 2;
				Noise *= tex2Dgrad( NoiseTex, XZ * S2 + Time * FOW_NOISE_SPEED * 0.5 * float2(-0.8, -0.2), vDX * S2, vDY * S2 ).a * 1.5;
				Noise *= tex2Dgrad( NoiseTex, XZ * S3 + Time * FOW_NOISE_SPEED * 0.8 * float2(-0.1, -0.9), vDX * S3, vDY * S3 ).a;
				return smoothstep(0.0, 1.6, Noise);
			}

			float GetFOWColorGrad( float2 XZ, float2 vDX, float2 vDY, in sampler2D NoiseTex )
			{
				float Time = vFoWOpacity_FoWTime_SnowMudFade_MaxGameSpeed.y;
				const float S = FOW_NOISE_TILING * 0.5;
				float Color = tex2Dgrad( NoiseTex, XZ * S + Time * FOW_NOISE_SPEED * 0.5 * float2(0.6, -0.2), vDX * S, vDY * S ).g;
				return lerp(FOW_COLOR_MIN, FOW_COLOR_MAX, Color);
			}
		#endif

		void GetFogFactors( out float FogColorFactor, out float FogAlphaFactor, float3 WorldPosition, float ExtraHeight, in sampler2D NoiseTex, in sampler2D ExtraFOW, in sampler2D IntelMapSampler )
		{
			#ifndef FOW_DISABLE_INTEL_EARLY_OUT
				// On by default (define FOW_DISABLE_INTEL_EARLY_OUT to get the old path back): skip the 4 noise fetches where the result is invisible. IntelFactor == 0 (or FOWFadeFactor == 0) forces FogAlphaFactor to exactly 0. 
				// FogColorFactor is then returned as 0 instead of its noise value. That is harmless when it only feeds ApplyFOW (a lerp with weight 0), but check other callers before enabling.
				float IntelFactor = GetIntelFactor( WorldPosition, IntelMapSampler );
				float FOWExtra = GetExtraFogFactor( WorldPosition, ExtraFOW );
				float2 vDX = ddx( WorldPosition.xz ); // derivatives must be taken outside the branch
				float2 vDY = ddy( WorldPosition.xz );
				FogColorFactor = 0.0;
				FogAlphaFactor = 0.0;
				if ( IntelFactor * FOWFadeFactor > 0.0 )
				{
					float FogHeightFactor = GetHeightFogFactor( WorldPosition + float3(0.0, ExtraHeight, 0.0) );
					float FOWTransparencyRemapped = lerp(FOW_TRANSPARENCY_MIN, FOW_TRANSPARENCY_MAX, GetFOWTransparencyGrad( WorldPosition.xz, vDX, vDY, NoiseTex ));
					FogColorFactor = GetFOWColorGrad( WorldPosition.xz, vDX, vDY, NoiseTex ) * FOWTransparencyRemapped;
					FogAlphaFactor = saturate(ToGamma(saturate(FogHeightFactor * FOWTransparencyRemapped)) + FOWExtra) * IntelFactor * FOWFadeFactor;
				}
			#else
				float FogHeightFactor = GetHeightFogFactor( WorldPosition + float3(0.0, ExtraHeight, 0.0) );		
				float IntelFactor = GetIntelFactor( WorldPosition, IntelMapSampler );
				float FOWTransparency = GetFOWTransparency( WorldPosition, NoiseTex );
				float FOWTransparencyRemapped = lerp(FOW_TRANSPARENCY_MIN, FOW_TRANSPARENCY_MAX, FOWTransparency);
				float FOWExtra = GetExtraFogFactor( WorldPosition, ExtraFOW );
				float FOWColor = GetFOWColor( WorldPosition, NoiseTex );
				FogColorFactor = FOWColor * FOWTransparencyRemapped;
				FogAlphaFactor = saturate(ToGamma(saturate(FogHeightFactor * FOWTransparencyRemapped)) + FOWExtra) * IntelFactor * FOWFadeFactor;
			#endif
		}

		float3 ApplyFOW( float3 Color, float FogColorFactor, float FogAlphaFactor )
		{
			float3 FogColor = lerp(DARK_FOW_COLOR, BRIGHT_FOW_COLOR, FogColorFactor);
			return lerp(Color, FogColor, FogAlphaFactor);
		}

		float3 ApplyFOW( float3 Color, in sampler2D FOWTexture, float4 UV )
		{
			float4 FogValues = tex2Dproj( FOWTexture, UV );
			return ApplyFOW( Color, FogValues.y, FogValues.z );
		}
	]]
}