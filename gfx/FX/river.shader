Includes = {
	"constants.fxh"
	"standardfuncsgfx.fxh"
	"shadow.fxh"
	"tiled_pointlights.fxh"
	"fow.fxh"
}

PixelShader =
{
	Samplers =
	{
		WaterColor =
		{
			Index = 0
			MagFilter = "Linear"
			MinFilter = "Linear"
			MipFilter = "Linear"
			AddressU = "Wrap"
			AddressV = "Wrap"
		}
		Diffuse =
		{
			Index = 1
			MagFilter = "Linear"
			MinFilter = "Linear"
			MipFilter = "Linear"
			AddressU = "Wrap"
			AddressV = "Clamp"
		}
		NormalMap =
		{
			Index = 2
			MagFilter = "Linear"
			MinFilter = "Linear"
			MipFilter = "Linear"
			AddressU = "Wrap"
			AddressV = "Clamp"
		}
		RiverData =
		{
			Index = 3
			MagFilter = "Linear"
			MinFilter = "Linear"
			MipFilter = "Linear"
			AddressU = "Clamp"
			AddressV = "Clamp"
		}
		LeanTexture1 =
		{
			Index = 4
			MagFilter = "Linear"
			MinFilter = "Linear"
			MipFilter = "Linear"
			AddressU = "Wrap"
			AddressV = "Wrap"
		}
		LeanTexture2 =
		{
			Index = 5
			MagFilter = "Linear"
			MinFilter = "Linear"
			MipFilter = "Linear"
			AddressU = "Wrap"
			AddressV = "Wrap"
		}
		ProvinceSecondaryColorMap =
		{
			Index = 6
			MagFilter = "Linear"
			MinFilter = "Linear"
			MipFilter = "Linear"
			AddressU = "Wrap"
			AddressV = "Wrap"
		}
		HeightNormal =
		{
			Index = 7
			MagFilter = "Linear"
			MinFilter = "Linear"
			MipFilter = "Linear"
			AddressU = "Wrap"
			AddressV = "Wrap"
		}
		SnowMudTexture =
		{
			Index = 8
			MagFilter = "Linear"
			MinFilter = "Linear"
			MipFilter = "Linear"
			AddressU = "Wrap"
			AddressV = "Wrap"
		}
		CityLightsAndSnowNoise =
		{
			Index = 9
			MagFilter = "Linear"
			MinFilter = "Linear"
			MipFilter = "Linear"
			AddressU = "Wrap"
			AddressV = "Wrap"
		}
		LightIndexMap =
		{
			Index = 10
			MagFilter = "Point"
			MinFilter = "Point"
			MipFilter = "Point"
			AddressU = "Clamp"
			AddressV = "Clamp"
		}
		LightDataMap =
		{
			Index = 11
			MagFilter = "Point"
			MinFilter = "Point"
			MipFilter = "Point"
			AddressU = "Clamp"
			AddressV = "Clamp"
		}
		GradientBorderChannel1 =
		{
			Index = 12
			MagFilter = "Linear"
			MinFilter = "Linear"
			MipFilter = "Linear"
			AddressU = "Clamp"
			AddressV = "Clamp"
		}
		GradientBorderChannel2 =
		{
			Index = 13
			MagFilter = "Linear"
			MinFilter = "Linear"
			MipFilter = "Linear"
			AddressU = "Clamp"
			AddressV = "Clamp"
		}
		ReflectionCubeMap =
		{
			Index = 14
			MagFilter = "Linear"
			MinFilter = "Linear"
			MipFilter = "Linear"
			AddressU = "Clamp"
			AddressV = "Clamp"
			Type = "Cube"
		}
		ShadowMap =
		{
			Index = 15
			MagFilter = "Linear"
			MinFilter = "Linear"
			MipFilter = "Linear"
			AddressU = "Wrap"
			AddressV = "Wrap"
			Type = "Shadow"
		}
	}
}

VertexStruct VS_INPUT
{
    float4 vPosition   : POSITION;
	float4 vUV_Tangent : TEXCOORD0;
};

VertexStruct VS_OUTPUT
{
    float4 vPosition	    : PDX_POSITION;
	float2 vUV			    : TEXCOORD0;
	float2 vTangent			: TEXCOORD1;
	float4 vPrePos_Fade		: TEXCOORD2;
	float4 vScreenCoord		: TEXCOORD3;		
	float2 vWorldUV			: TEXCOORD4;
	float vTransp			: TEXCOORD5;
};


ConstantBuffer( 1, 32 )
{
	float4x4 ShadowMapTextureMatrix;
	float3 vTimeDirectionSeasonLerp;
};

VertexShader =
{
	MainCode VertexShader
	[[
		VS_OUTPUT main( const VS_INPUT v )
		{
			VS_OUTPUT Out;
			Out.vPosition = float4( v.vPosition.xyz, 1.0f );
			Out.vTransp = v.vPosition.w;
			float4 vTmpPos = float4( v.vPosition.xyz, 1.0f );
			Out.vPrePos_Fade.xyz = vTmpPos.xyz;
			float4 vDistortedPos = vTmpPos - float4( vCamLookAtDir * 0.05f, 0.0f );
			vTmpPos = mul( ViewProjectionMatrix, vTmpPos );
			float vNewZ = dot( vDistortedPos, float4( GetMatrixData( ViewProjectionMatrix, 2, 0 ), GetMatrixData( ViewProjectionMatrix, 2, 1 ), GetMatrixData( ViewProjectionMatrix, 2, 2 ), GetMatrixData( ViewProjectionMatrix, 2, 3 ) ) );
			Out.vPosition = float4( vTmpPos.xy, vNewZ, vTmpPos.w );
			Out.vUV.yx = v.vUV_Tangent.xy;
			Out.vUV.x *= 0.15f;
			Out.vTangent = v.vUV_Tangent.zw;
			Out.vPrePos_Fade.w = saturate( 1.0f - v.vUV_Tangent.y );
			Out.vScreenCoord.x = ( Out.vPosition.x * 0.5 + Out.vPosition.w * 0.5 ); // Output the screen-space texture coordinates
			Out.vScreenCoord.y = ( Out.vPosition.w * 0.5 - Out.vPosition.y * 0.5 );
			Out.vScreenCoord.z = Out.vPosition.w;
			Out.vScreenCoord.w = Out.vPosition.w;
			Out.vWorldUV.x = ( Out.vPrePos_Fade.x + 0.5f ) / MAP_SIZE_X;
			Out.vWorldUV.y = ( Out.vPrePos_Fade.z + 0.5f - MAP_SIZE_Y ) / -MAP_SIZE_Y;	
			Out.vWorldUV.xy *= float2( MAP_POW2_X, MAP_POW2_Y );
			return Out;
		}
	]]
}

PixelShader =
{
	MainCode PixelShader
	[[
		float3 ApplyRiverSnow( float3 vColor, float3 vReflectColor, float3 vPos, inout float3 vNormal, float4 vMudSnowColor, in sampler2D SnowNoise, in float waterSideAlpha, out float vOutSpecGloss )
		{
			float vIsSnow = GetSnow( vMudSnowColor );
			float2 vSnowDX = ddx( vPos.xz ); // No snow: vSnowAlpha is exactly 0, so the color is unchanged, the normal is only renormalized and there is no gloss. Skip the noise fetch (derivatives are taken before the branch).
			float2 vSnowDY = ddy( vPos.xz );
			if ( vIsSnow <= 0.0f )
			{
				vNormal = normalize( vNormal );
				vOutSpecGloss = 0.0f;
				return vColor;
			}
			float vNoiseColor = tex2Dgrad( SnowNoise, vPos.xz * SNOW_ICE_NOISE_TILING, vSnowDX * SNOW_ICE_NOISE_TILING, vSnowDY * SNOW_ICE_NOISE_TILING ).a;
			float vOpacity = cam_distance( SNOW_CAM_MIN, SNOW_CAM_MAX );
			vOpacity = SNOW_OPACITY_MIN + vOpacity * ( SNOW_OPACITY_MAX - SNOW_OPACITY_MIN );
			float vSnowAlpha = smoothstep( 0.0f, 1.0f, saturate( vIsSnow * vOpacity * 1.7 ) );
			vColor = lerp( vColor, lerp( saturate(SNOW_WATER_COLOR * vReflectColor), SNOW_COLOR, smoothstep(0.4, 0.75, saturate(vNoiseColor + waterSideAlpha))), vSnowAlpha );
			vNormal.y += lerp(20.0f, 1.0f, waterSideAlpha) * vSnowAlpha;
			vNormal = normalize( vNormal );
			vOutSpecGloss = vSnowAlpha;
			return vColor;
		}
	
		float4 main( VS_OUTPUT Input ) : PDX_COLOR
		{
			float2 vNewUV = Input.vUV;
			float vFlip = -1.0f;
			if ( Input.vUV.y < 0.5f )
			{
				vNewUV.y = 1.0f - vNewUV.y;
				vFlip = 1.0f;
			}
			vNewUV.y = saturate(vNewUV.y * 4 - 3);
			float3 waterColor = tex2D( WaterColor, Input.vWorldUV ).rgb;
			#ifdef LOW_END_GFX
				float4 diffuseColor = float4( waterColor, 1.0f );
				float2 waterSideAlpha = float2( 0, ( 1.0f - vNewUV.y ) * 0.8f );
			#else
				float2 vNewUVdx = ddx( vNewUV ); // Derivatives for the tex2Dgrad fetches below; taken before any per-pixel branching.
				float2 vNewUVdy = ddy( vNewUV );
				float2 vSideUV = float2( vNewUV.x, 1.0f - vNewUV.y );
				float2 vSideUVdx = float2( vNewUVdx.x, -vNewUVdx.y );
				float2 vSideUVdy = float2( vNewUVdy.x, -vNewUVdy.y );
				float2 vUVdx = ddx( Input.vUV );
				float2 vUVdy = ddy( Input.vUV );
				bool bWaterCenter = abs( Input.vUV.y - 0.5f ) <= 0.25f;
				float4 diffuseColor = float4( 0.0f, 0.0f, 0.0f, 0.0f ); // The middle half of the river is pure water: side alpha is forced to (0, 1) there, so the bank textures (RiverData, Diffuse, NormalMap) have no effect and are not fetched.
				float2 waterSideAlpha = float2( 0.0f, 1.0f );
				if ( !bWaterCenter )
				{
					waterSideAlpha = tex2Dgrad( RiverData, vNewUV, vNewUVdx, vNewUVdy ).br;
					diffuseColor = tex2Dgrad( Diffuse, vSideUV, vSideUVdx, vSideUVdy );
				}
			#endif
			float vFadeValue = ( 1.0f - Input.vPrePos_Fade.w ); // Final alpha only needs values known by now, so fully transparent pixels leave before the expensive part. (Blending with alpha 0 changes nothing. This assumes this effect doesn't rely on writing depth for fully transparent pixels.)
			float vFastFade = vFadeValue * vFadeValue * vFadeValue * vFadeValue;
			vFastFade = vFastFade * vFastFade;
			float vDesiredFade = (lerp( vFadeValue * 2.0f, 0.0f, saturate( waterSideAlpha.x * 4.0f ) )); // fade slower if water, faster if land(help river crossings)
			float vAlphaMultiplier = saturate(lerp( vDesiredFade, 1.0f, vFastFade ));
			float vFinalAlpha = waterSideAlpha.y * vAlphaMultiplier * Input.vTransp;
			clip( vFinalAlpha <= 0.0f ? -1.0f : 1.0f );
			float2 B = float2( 0.0f, 0.0f );
			float3 M = float3( 0.0f, 0.0f, 0.0f );
			float3 waterNormal = float3( 0.0f, 1.0f, 0.0f );
			float2 vTimeMultipliers[4];
			float loltime = 0.4;
			vTimeMultipliers[0] = vec2( 0.98f ) * loltime;
			vTimeMultipliers[1] = vec2( 1.03f ) * loltime;
			vTimeMultipliers[2] = vec2( 0.95f ) * loltime;
			vTimeMultipliers[3] = vec2( 1.02f ) * loltime;
			float2 vUVMultipliers[4];
			float lol1 = 0.6f;
			vUVMultipliers[0] = vec2( 0.4 ) * lol1;
			vUVMultipliers[1] = vec2( 0.4 ) * lol1;
			float lol = 0.4f;
			vUVMultipliers[2] = float2( 1.0f * lol, -1.0f * lol);
			vUVMultipliers[3] = float2( 1.0f * lol, -1.0f * lol);
			float vWaterTime = vTimeDirectionSeasonLerp.x * vTimeDirectionSeasonLerp.y * 0.05f;
			#ifdef LOW_END_GFX
				SampleWater( Input.vUV, vUVMultipliers, vWaterTime, vTimeMultipliers, B, M, waterNormal, LeanTexture1, LeanTexture2 );
			#else
				// On fully bank pixels the water normal is lerped out (weight 1 - waterSideAlpha.x) and the specular term is replaced by a constant, so the 8 LEAN fetches are skipped. With B = M = 0 the specular term below evaluates to 0 and the water normal is just up.
				if ( waterSideAlpha.x < 0.9999f )
				{
					SampleWaterGrad( Input.vUV, vUVdx, vUVdy, vUVMultipliers, vWaterTime, vTimeMultipliers, B, M, waterNormal, LeanTexture1, LeanTexture2 );
				}
			#endif
			float3 vToCameraDir = normalize( vCamPos - Input.vPrePos_Fade.xyz ); // Used by the half vector, the eye direction and the lighting
			float3 vGlobeNormal = CalcGlobeNormal( Input.vPrePos_Fade.xz );
			#ifdef LOW_END_GFX
				float3 SunDirWater = float3( 0, 1, 0 );
			#else
				float3 SunDirWater = CalculateSunDirectionWater( Input.vPrePos_Fade.xyz, vGlobeNormal );
			#endif
			float3 H = normalize( vToCameraDir.xzy + -SunDirWater.xzy );
			float2 HWave = H.xy/H.z - B;
			float3 sigma = M - float3( B*B, B.x*B.y);
			float det = sigma.x*sigma.y - sigma.z*sigma.z;
			float e = HWave.x*HWave.x*sigma.y + HWave.y*HWave.y*sigma.x - 2*HWave.x*HWave.y*sigma.z;
			float spec = (det <= 0) ? 0.0f : exp( -0.5f*e/det ) / sqrt(det);
			#ifdef LOW_END_GFX
				float3 normal = waterNormal;
			#else
				float3 normal;
				if ( bWaterCenter )
				{
					normal = normalize( waterNormal ); // == normalize( lerp( waterNormal, sideNormal, 0 ) )
				}
				else
				{
					float3 vCanalNormal = normalize( tex2Dgrad( NormalMap, vSideUV, vSideUVdx, vSideUVdy ).rbg - 0.5f );
					vCanalNormal.z *= vFlip;
					float2 vT = Input.vTangent / sqrt( dot( Input.vTangent, Input.vTangent ) ); // The tangent frame is T = ( tx, 0, ty ) / l, B = ( ty, 0, -tx ) / l and N = cross( T, B ) = ( 0, 1, 0 ), so the old normalize / normalize / cross / normalize / 3x3 multiply collapses to this.
					float3 vSideNormal = normalize( float3( vCanalNormal.x * vT.x + vCanalNormal.z * vT.y, vCanalNormal.y, vCanalNormal.x * vT.y - vCanalNormal.z * vT.x ) );
					normal = normalize( lerp( waterNormal, vSideNormal, waterSideAlpha.x ) );
				}
			#endif
			float gradientBorderFactor = 1.0f - gradient_border_camera_distance(); // Gradient Borders
			float vBloomAlpha = 0.0f;	
			#ifndef LOW_END_GFX
				float3 gradientBorderWaterColor = waterColor; // Both colors get the same border; the border textures are sampled once for the pair
				gradient_border_apply2( diffuseColor.rgb, gradientBorderWaterColor, normal, Input.vWorldUV, GradientBorderChannel1, GradientBorderChannel2, 1.0f, vGBCamDistOverride_GBOutlineCutoff.zw, vGBCamDistOverride_GBOutlineCutoff.xy, vBloomAlpha );
				waterColor = lerp( waterColor, gradientBorderWaterColor, gradientBorderFactor );
			#endif
			float3 vEyeDir = -vToCameraDir; // == normalize( pos - vCamPos )
			float3 reflection = reflect( vEyeDir, normal );
			float3 reflectiveColor = texCUBE( ReflectionCubeMap, reflection ).rgb * 1.3;
			float fresnelBias = 0.5f;
			float fresnel = saturate( dot( -vEyeDir, normal ) ) * 0.5f;
			float vFresnelBase = 1.0f - fresnel; // pow( x, 10 ) as multiplies: x^10 = x^8 * x^2
			float vFresnelBase2 = vFresnelBase * vFresnelBase;
			float vFresnelBase4 = vFresnelBase2 * vFresnelBase2;
			fresnel = saturate( fresnelBias + ( 1.0f - fresnelBias ) * ( vFresnelBase4 * vFresnelBase4 * vFresnelBase2 ) );
			waterColor = waterColor * ( 1.0f - fresnel ) + reflectiveColor * fresnel;
			float3 diffuse = lerp( waterColor, diffuseColor.rgb, waterSideAlpha.x );
			float vSnowSpecGloss = 0;
			#ifndef LOW_END_GFX
				float4 vMudSnow = GetMudSnowColor( Input.vPrePos_Fade.xyz, SnowMudTexture );
				diffuse = ApplyRiverSnow( diffuse.rgb, reflectiveColor, Input.vPrePos_Fade.xyz, normal, vMudSnow, CityLightsAndSnowNoise, waterSideAlpha.x, vSnowSpecGloss );
			#endif
			float vSpecularIntensity = lerp(.085, 0.051, vSnowSpecGloss);
			vSpecularIntensity = lerp( vSpecularIntensity, diffuseColor.a, waterSideAlpha.x ) * ( 1.0f - gradientBorderFactor*0.5 );
			float vGlossiness =  lerp( spec / 0.5f, 5.0f, waterSideAlpha.x ) + vSnowSpecGloss * SNOW_SPEC_GLOSS_MULT;
			LightingProperties lightingProperties;
			lightingProperties._WorldSpacePos = Input.vPrePos_Fade.xyz;
			lightingProperties._ToCameraDir = vToCameraDir;
			lightingProperties._Diffuse = diffuse;
			lightingProperties._Normal = normal;
			lightingProperties._Glossiness = vGlossiness;
			lightingProperties._SpecularColor = vec3(vSpecularIntensity);
			lightingProperties._NonLinearGlossiness = GetNonLinearGlossiness(vGlossiness);
			float3 diffuseLight = vec3(0.0);
			float3 specularLight = vec3(0.0);
			float4 vScreenSpaceSample = tex2Dproj( ShadowMap, Input.vScreenCoord ); // One fetch of the screen-space buffer serves both the shadow (.r) and the fog of war (.y, .z), which were two identical tex2Dproj calls before.
			float fShadowTerm = ApplyShadowScale( SHADOW_WEIGHT_RIVER, ShadowRawFromSample( vScreenSpaceSample ) );
			float3 vSunDirection = CalculateSunDirection( Input.vPrePos_Fade.xyz, vGlobeNormal );
			CalculateSunLight( lightingProperties, fShadowTerm, vSunDirection, vGlobeNormal, diffuseLight, specularLight );
			#ifndef LOW_END_GFX
				CalculatePointLights( lightingProperties, LightDataMap, LightIndexMap, diffuseLight, specularLight);
			#endif
			float3 vOut = ComposeLight(lightingProperties, diffuseLight, specularLight, vGlobeNormal);
			vOut = ApplyFOW( vOut, vScreenSpaceSample.y, vScreenSpaceSample.z );
			#ifndef LOW_END_GFX
				vOut = ApplyDistanceFog( vOut, Input.vPrePos_Fade.xyz );
			#endif
			vOut = DayNightWithBlend( vOut, vGlobeNormal, lerp(BORDER_NIGHT_DESATURATION_MAX, 1.0f, vBloomAlpha) );
			return float4( vOut, vFinalAlpha );
		}
	]]
}

BlendState BlendState
{
	BlendEnable = yes
	AlphaTest = no
	SourceBlend = "src_alpha"
	DestBlend = "inv_src_alpha"
	WriteMask = "RED|GREEN|BLUE"
}

Effect river_low_gfx
{
	VertexShader = "VertexShader"
	PixelShader = "PixelShader"
	Defines = { "LOW_END_GFX" }
}

Effect river
{
	VertexShader = "VertexShader"
	PixelShader = "PixelShader"
}