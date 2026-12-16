ConstantBuffer( 0, 0 )
{
	float4x4	ViewProjectionMatrix;
	float4x4	InvViewProjMatrix;
	float4 		vGBCamDistOverride_GBOutlineCutoff;
	float4 		vVirtualSunPos;
	float4		vVirtualMoonPos;
	float4 		vSecondVirtualSunPos;
	float4		vSecondVirtualMoonPos;
	float3 		vCamPos;
	float 		HdrRange;
	float3 		vCamLookAtDir;
	float 		vGlobalTime;
	float4		vFoWOpacity_FoWTime_SnowMudFade_MaxGameSpeed;
	float4		DayNight_Hour_SunDir;

	float3		AmbientPosX;
	float		ShadowFadeFactor;
	float3		AmbientNegX;
	float		FOWFadeFactor;
	float3		AmbientPosY;
	float		MinMeshAlpha;
	float3		AmbientNegY;
	float		NegFogMultiplier;
	float3		AmbientPosZ;
	float3		AmbientNegZ;
	float		CubemapIntensity;
	float4		SunDiffuseIntensity;
	float4		MoonDiffuseIntensity;
	float		GB_TextureHeight;
	float		SunSpecularIntensity;
};

Code
[[
	float ToGamma(float aLinear)
	{
		return pow(aLinear, 0.45);
	}

	float3 ToGamma(float3 aLinear)
	{
		return pow(aLinear, vec3(0.45));
	}

	float3 ToLinear(float3 aGamma)
	{
		return pow(aGamma, vec3(2.2));
	}

	float4 ToLinear(float4 aGamma)
	{
		return float4(pow(aGamma.rgb, vec3(2.2)), aGamma.a);
	}

	float3 RotateVectorByVector( float3 v1, float3 v2 ) // Standard functions
	{
		float3 zaxis = v1; //normal
		float3 xaxis = cross( zaxis, float3( 0, 0, 1 ) ); //tangent
		xaxis = normalize( xaxis );
		float3 yaxis = cross( xaxis, zaxis ); //bitangent
		yaxis = normalize( yaxis );
		return xaxis * v2.x + zaxis * v2.y + yaxis * v2.z;
	}

	float3 RotateVectorByUnitVector( float3 v1, float3 v2 ) // Same as RotateVectorByVector, but v1 MUST already be unit length. cross(unit, unit-perpendicular) is unit length, so the second normalize is skipped. cross(v1, (0,0,1)) is written out as (v1.y, -v1.x, 0).
	{
		float3 zaxis = v1;
		float3 xaxis = float3( zaxis.y, -zaxis.x, 0.0f ) / sqrt( dot( zaxis.xy, zaxis.xy ) );
		float3 yaxis = cross( xaxis, zaxis );
		return xaxis * v2.x + zaxis * v2.y + yaxis * v2.z;
	}

	float2 RotateVector2D( float2 v, float vAngle )
	{
		float oldX = v.x;
		float vCos = cos( vAngle );
		float vSin = sin( vAngle );
		v.x = ( v.x * vCos ) - ( v.y * vSin );
		v.y = ( v.y * vCos ) + ( oldX * vSin );
		return v;
	}

	// Photoshop filters, kinda...
	float3 HuePost( float H )
	{
		float X = 1 - abs( ( mod( H, 2 ) ) - 1 );
		if ( H < 1.0f )			return float3( 1.0f,    X, 0.0f );
		else if ( H < 2.0f )	return float3(    X, 1.0f, 0.0f );
		else if ( H < 3.0f )	return float3( 0.0f, 1.0f,    X );
		else if ( H < 4.0f )	return float3( 0.0f,    X, 1.0f );
		else if ( H < 5.0f )	return float3(    X, 0.0f, 1.0f );
		else					return float3( 1.0f, 0.0f,    X );
	}

	float3 HSVtoRGBPost( in float3 aHSV )
	{
		if ( aHSV.y != 0.0f )
		{
			float C = aHSV.y * aHSV.z;
			return clamp( HuePost( aHSV.x ) * C + ( aHSV.z - C ), 0.0f, 1.0f );
		}
		return saturate( aHSV.zzz );
	}

	float3 RGBtoHSV( in float3 RGB )
	{
		float Cmax = max( RGB.r, max( RGB.g, RGB.b ) );
		float Cmin = min( RGB.r, min( RGB.g, RGB.b ) );
		float diff = Cmax - Cmin;
		float H = 0.0;
		float S = 0.0;
		if (diff != 0.0)
		{
			S = diff / Cmax;
			if (Cmax == RGB.r)
				H = (RGB.g - RGB.b) / diff + 6.0;
			else if (Cmax == RGB.g)
				H = (RGB.b - RGB.r) / diff + 2.0;
			else
				H = (RGB.r - RGB.g) / diff + 4.0;
		}
		return float3(H, S, Cmax);
	}
]]

PixelShader = 
{
	Code
	[[
		static const float3 STANDARD_vDiffuseLight = float3( 1.4f, 1.2f, 1.0f );
		static const float  STANDARD_vIntensity    = 1.f;
		static const float STANDARD_HDR_RANGE 	= 0.9f;
		float3 Hue(float H)
		{
			float R = abs(H * 6 - 3) - 1;
			float G = 2 - abs(H * 6 - 2);
			float B = 2 - abs(H * 6 - 4);
			return saturate(float3(R,G,B));
		}

		float3 HSVtoRGB(float H, float S, float V) // used for manual input, converts to linear
		{
			float3 hue = Hue(H);
			float3 val = (hue - vec3(1)) * S + vec3(1);
			val *= V;
			return ToLinear( val );
		}

		float3 HSVtoRGB(float3 hsv)
		{
			return HSVtoRGB(hsv.r, hsv.g, hsv.b);
		}

		float3 GetOverlay( float3 vColor, float3 vOverlay, float vOverlayPercent )
		{
			float3 vColorGamma = ToGamma(vColor);
			float3 vOverlayGamma = ToGamma(vOverlay);
			float3 res;
			res.r = vOverlayGamma.r < .5 ? (2 * vOverlayGamma.r * vColorGamma.r) : (1 - 2 * (1 - vOverlayGamma.r) * (1 - vColorGamma.r));
			res.g = vOverlayGamma.g < .5 ? (2 * vOverlayGamma.g * vColorGamma.g) : (1 - 2 * (1 - vOverlayGamma.g) * (1 - vColorGamma.g));
			res.b = vOverlayGamma.b < .5 ? (2 * vOverlayGamma.b * vColorGamma.b) : (1 - 2 * (1 - vOverlayGamma.b) * (1 - vColorGamma.b));
			res = ToLinear(res);
			return lerp( vColor, res, vOverlayPercent );
		}

		float3 Levels( float3 vInColor, float vMinInput, float vMaxInput )
		{
			float3 vRet = saturate( vInColor - vMinInput );
			vRet /= vMaxInput - vMinInput;
			return saturate( vRet );
		}

		float Levels( float vInValue, float vMinValue, float vMaxValue )
		{
			float vRange = vMaxValue - vMinValue; // An empty range would divide 0/0 when vInValue == vMinValue. D3D saturates that NaN to 0, on Vulkan the result is undefined.
			if ( vRange == 0.0f )
			{
				return vInValue > vMinValue ? 1.0f : 0.0f;
			}
			return saturate( ( vInValue - vMinValue ) / vRange );
		}

		float cam_distance( float vMin, float vMax )
		{
			return ( clamp( vCamPos.y, vMin, vMax ) - vMin ) / ( vMax - vMin );
		}

		float GetFoW( float3 vPos, in sampler2D TexFoW )
		{
			float vStrength = 1.0f - cam_distance( FOW_CAMERA_MIN, FOW_CAMERA_MAX );
			vStrength *= FOW_MAX;
			return tex2D( TexFoW, float2( ( ( vPos.x + 0.5f ) / MAP_SIZE_X ) * FOW_POW2_X, ( (vPos.z + 0.5f ) / MAP_SIZE_Y) ) * FOW_POW2_Y ).a * vStrength;
		}

		float CalculateDistanceFogFactor(float3 vPos)
		{
			float3 vDiff = vCamPos - vPos;
			float vFogFactor = 1.0f - abs( normalize( vDiff ).y ); // abs b/c of reflections
			float vSqDistance = dot( vDiff, vDiff );
			float vBegin = FOG_BEGIN;
			float vEnd = FOG_END;
			vBegin *= vBegin;
			vEnd *= vEnd;
			float vMaxFog = FOG_MAX;
			float vMin = min( ( vSqDistance - vBegin ) / ( vEnd - vBegin ), vMaxFog );
			return saturate( vMin ) * vFogFactor;
		}

		float3 ApplyDistanceFog( float3 vColor, float vFogFactor )
		{
			return lerp( vColor, FOG_COLOR, vFogFactor );
		}

		float3 ApplyDistanceFog( float3 vColor, float3 vPos )
		{
			return ApplyDistanceFog( vColor, CalculateDistanceFogFactor(vPos) );
		}
		
		float4 GetMudSnowColor( float3 vPos, in sampler2D MudSnowTexture)
		{
			return tex2D( MudSnowTexture, float2( ( ( vPos.x + 0.5f ) / MAP_SIZE_X ) * FOW_POW2_X, ( (vPos.z + 0.5f ) / MAP_SIZE_Y) ) * FOW_POW2_Y );
		}
		
		float3 GetMudColor( in float3 vResult, in float4 vMudSnowColor, in float3 vPos, inout float3 vNormal, inout float vGlossiness, inout float vSpec, in sampler2D MudDiffuseGlossSampler, in sampler2D MudNormalSpecSampler, in float3 TerrainColor, in sampler2D SnowNoise )
		{
			float vMudCurrent = lerp( vMudSnowColor.r, vMudSnowColor.a, vFoWOpacity_FoWTime_SnowMudFade_MaxGameSpeed.z );
			vMudCurrent *= 1.0 - saturate( saturate( vNormal.y - MUD_NORMAL_CUTOFF ) * ( ( 1.0 - MUD_NORMAL_CUTOFF ) * 1000.0 ) );
			// No mud here: vNoise is always >= 0.25, so the final amount is 0 exactly when this product is <= 0, and every lerp below would use weight 0. Skip the noise and both mud fetches (3 of them). Derivatives are taken before the branch; tex2Dgrad gives the same mip selection as tex2D did.
			float2 vMudDX = ddx( vPos.xz );
			float2 vMudDY = ddy( vPos.xz );
			if ( vMudCurrent * MUD_STRENGHTEN <= 0.0 )
			{
				vNormal = normalize( vNormal ); // what normalize( lerp( vNormal, x, 0 ) ) reduces to
				return vResult;
			}
			float vOpacity = cam_distance( MUD_CAM_MIN, MUD_CAM_MAX );
			float vNoise = lerp( 1.0, (0.5 + tex2Dgrad( SnowNoise, vPos.xz * 0.01f, vMudDX * 0.01f, vMudDY * 0.01f ).a) * 0.5, vOpacity);
			vMudCurrent = saturate( vMudCurrent * MUD_STRENGHTEN * vNoise );
			float4 vMudDiffuseGloss = tex2Dgrad( MudDiffuseGlossSampler, vPos.xz * MUD_TILING, vMudDX * MUD_TILING, vMudDY * MUD_TILING );
			float4 vMudNormalSpec = tex2Dgrad( MudNormalSpecSampler, vPos.xz * MUD_TILING, vMudDX * MUD_TILING, vMudDY * MUD_TILING );
			float3 vMudNormal = normalize( vMudNormalSpec.rbg - 0.5 );
			vMudNormal = normalize( RotateVectorByUnitVector( vMudNormal, vNormal ) );
			vNormal = normalize( lerp( vNormal, vMudNormal, vMudCurrent ) );
			vGlossiness = lerp( vGlossiness, vMudDiffuseGloss.a, vMudCurrent );
			vSpec = lerp( vSpec, vMudNormalSpec.a, vMudCurrent );
			float3 MudMix = GetOverlay( vMudDiffuseGloss.rgb, TerrainColor.rgb, COLORMAP_MUD_OVERLAY_STRENGTH );
			return lerp( vResult, MudMix, vMudCurrent );
		}

		float GetSnow( float4 vMudSnowColor )
		{
			return lerp( vMudSnowColor.b, vMudSnowColor.g, vFoWOpacity_FoWTime_SnowMudFade_MaxGameSpeed.z ); //Get winter;
		}

		float3 ApplySnow( float3 vColor, float3 vPos, inout float3 vNormal, float4 vMudSnowColor, in sampler2D SnowTextureSampler, in sampler2D SnowNoise, inout float vGlossiness, inout float vSnowAlphaOut )
		{
			float vIsSnow = GetSnow( vMudSnowColor );
			// No snow here: with vIsSnow == 0, vSnow, vFrost, vSnowAlpha and vMinSnow are all exactly 0, so the color is unchanged, the normal is only renormalized and glossiness is unchanged. Skip the snow texture and noise fetches. Derivatives are taken before the branch.
			float2 vSnowDX = ddx( vPos.xz );
			float2 vSnowDY = ddy( vPos.xz );
			if ( vIsSnow <= 0.0 )
			{
				vNormal = normalize( vNormal );
				vSnowAlphaOut = 0.0;
				return vColor;
			}
			float vSnowFade = saturate( vPos.y - SNOW_START_HEIGHT );
			float vNormalFade = saturate( saturate( vNormal.y - SNOW_NORMAL_START ) * SNOW_CLIFFS );
			float4 vSnowTexture = tex2Dgrad( SnowTextureSampler, vPos.xz * SNOW_TILING, vSnowDX * SNOW_TILING, vSnowDY * SNOW_TILING );
			float vNoise = tex2Dgrad( SnowNoise, vPos.xz * SNOW_NOISE_TILING, vSnowDX * SNOW_NOISE_TILING, vSnowDY * SNOW_NOISE_TILING ).a;
			float vTransp = vNoise; //Increase snow on ridges
			vTransp += saturate( vPos.y - SNOW_RIDGE_START_HEIGHT )*( saturate( (vNormal.y-0.9f) * 1000.0f )*vIsSnow );
			vTransp = saturate( vTransp );
			float vSnow = saturate( saturate( vTransp - ( 1.0f - vIsSnow ) ) * 5.0f );
			float vFrost = saturate( saturate( vTransp + 0.5f ) - ( 1.0f - vIsSnow ) );
			float vOpacity = cam_distance( SNOW_CAM_MIN, SNOW_CAM_MAX );
			vOpacity = SNOW_OPACITY_MIN + vOpacity * ( SNOW_OPACITY_MAX - SNOW_OPACITY_MIN );
			float vSnowAlpha = saturate( ( saturate( vSnow + vFrost ) * vSnowFade * vNormalFade * saturate(vIsSnow * 2.25) * vOpacity ) );
			float vMinSnow = smoothstep( 0.0f, 1.0f, vIsSnow );
			vColor = lerp( vColor, vSnowTexture.a * SNOW_COLOR, vSnowAlphaOut * saturate( vSnowAlpha + ( SNOW_FROST_MIN_EFFECT * vMinSnow ) ) );	
			float3 vSnowNormal = normalize( vSnowTexture.rbg - 0.5f );
			vSnowNormal = normalize( RotateVectorByUnitVector( vSnowNormal, vNormal ) );
			vNormal = normalize(lerp( vNormal, vSnowNormal, vSnowAlpha )); // mah physics!
			vSnowAlphaOut = vSnowAlpha;
			vGlossiness += vSnowTexture.a * vSnowAlpha * SNOW_SPEC_GLOSS_MULT;
			return vColor;
		}

		float3 UnpackNormal( in sampler2D NormalTex, float2 uv )
		{
			float3 vNormalSample = normalize( tex2D( NormalTex, uv ).rgb - 0.5f );
			vNormalSample.g = -vNormalSample.g;
			return vNormalSample;
		}

		float3 UnpackRRxGNormal(float4 NormalMapSample)
		{
			float x = NormalMapSample.g * 2.0 - 1.0;
			float y = NormalMapSample.a * 2.0 - 1.0;
			y = -y;
			float z = sqrt(saturate(1.0 - x * x - y * y));
			return float3(x, y, z);
		}

		//#define NO_NIGHT

		static const float GMT_OFFSET = 2793.0f; // X position on map, of Greenwitch GMT+0
		static const float FEATHER_MIN = -0.01f;
		static const float FEATHER_MAX = 0.01f;
		static const float MOON_FEATHER_MIN = -0.01f;
		static const float MOON_FEATHER_MAX = 0.01;
		static const float NIGHT_OPACITY = 0.85f;
		static const float NIGHT_DARKNESS = 0.5f;
		static const float SOUTH_POLE_OFFSET = 0.17f; // Our map is missing big parts of globe on north and south
		static const float NORTH_POLE_OFFSET = 0.93f;
		static const float GLOBE_NORMAL_LIMIT = 0.8f;

		float3 GlobeNormalToMapNormal( float3 vGlobeNormal, float3 vNormal )
		{
			float3 vOrigNormal = vNormal;
			float vTemp = vGlobeNormal.y;
			vGlobeNormal.y = clamp( abs( vGlobeNormal.z ), GLOBE_NORMAL_LIMIT, 1.0f );
			vGlobeNormal.z = vTemp;
			vGlobeNormal.x = -vGlobeNormal.x;
			vGlobeNormal = normalize( vGlobeNormal );
			vNormal = RotateVectorByVector( vNormal, vGlobeNormal );
			return lerp( vOrigNormal, normalize( vNormal ), vFoWOpacity_FoWTime_SnowMudFade_MaxGameSpeed.w );
		}

		float3 CalcGlobeNormal( float2 vWorldXZ )
		{
			float x = fmod_loop( ( vWorldXZ.x - GMT_OFFSET ) / MAP_SIZE_X + DayNight_Hour_SunDir.x, 1.0f );
			float y = vWorldXZ.y / MAP_SIZE_Y;
			y = SOUTH_POLE_OFFSET + ( NORTH_POLE_OFFSET - SOUTH_POLE_OFFSET ) * y;
			y = -cos( y * 3.1415f );
			float xzLen = 1.0f - abs( y );
			float3 vGlobeNormal = float3( sin( x * 6.2831f ) * xzLen, y, cos( x * 6.2831f ) * xzLen );
			return normalize( vGlobeNormal );
		}

		float DayNightFactorFromDot( float vDot, float vMin, float vMax )
		{
			return saturate( ( vDot - vMin ) / ( vMax - vMin ) ) * vFoWOpacity_FoWTime_SnowMudFade_MaxGameSpeed.w;
		}

		float DayNightFactor( float3 vGlobeNormal, float vMin, float vMax )
		{
			return DayNightFactorFromDot( dot( vGlobeNormal, DayNight_Hour_SunDir.yzw ), vMin, vMax );
		}

		float DayNightFactor( float3 vGlobeNormal )
		{
			return DayNightFactor( vGlobeNormal, FEATHER_MIN, FEATHER_MAX );
		}

		float3 NightifyColor( float3 vDayColor, float vBlend )
		{

			float vDesaturation = 0.8f * vBlend * vBlend * vBlend;
			float Grey = dot( vDayColor.rgb, float3( 0.4f, 0.3f, 0.05f ) );
			float3 vNightColor = saturate( Grey * float3( 0.8f, 0.925f, 1.05f ) );
			float3 vColor = lerp(vDayColor, vNightColor, vec3(vDesaturation));
			return vColor * NIGHT_DARKNESS;
		}

		float3 DayNightWithBlend( float3 vDayColor, float3 vGlobeNormal, float vBlend )
		{	
			#ifdef NO_NIGHT
				return vDayColor;
			#endif
			return lerp( vDayColor, NightifyColor(vDayColor, vBlend), DayNightFactor( vGlobeNormal ) * NIGHT_OPACITY );
		}

		float3 DayNight( float3 vDayColor, float3 vGlobeNormal )
		{	
			return DayNightWithBlend(vDayColor, vGlobeNormal, 1.0f);
		}

		float3 DayNightCityMask( float3 vDayColor, float3 vGlobeNormal, float vCityLightMask, float vFogFactor )
		{
			#ifdef NO_NIGHT
			return vDayColor;
			#endif
			float vNightFactor = DayNightFactor( vGlobeNormal );
			float3 Result = lerp( vDayColor, vDayColor * NIGHT_DARKNESS, vNightFactor * NIGHT_OPACITY ); // lerp between day and night. NightifyColor( vDayColor, 0.0f ) has zero desaturation, so it reduces to vDayColor * NIGHT_DARKNESS
			Result += vCityLightMask * float3(2.0f, 2.0f, 0.3f) * vNightFactor * (1.0f - vFogFactor * vFogFactor);
			return Result;
		}

		struct PointLight
		{
			float3 _Position;
			float _Radius;
			float3 _Color;
			float _Falloff;
		};

		PointLight GetPointLight(float4 PositionAndRadius, float4 ColorAndFalloff)
		{
			PointLight pointLight;
			pointLight._Position = PositionAndRadius.xyz;
			pointLight._Radius = PositionAndRadius.w;
			pointLight._Color = ColorAndFalloff.xyz;
			pointLight._Falloff = ColorAndFalloff.w;
			return pointLight;
		}

		struct LightingProperties
		{
			float3 _WorldSpacePos;
			float3 _ToCameraDir;
			float3 _Normal;
			float3 _Diffuse;
			float3 _SpecularColor;
			float _Glossiness;
			float _NonLinearGlossiness;
		};

		float3 AmbientLight( float3 WorldNormal, float vDayFactor, float3 DayAmbientColors_[6], float3 NightAmbientColors_[6] ) 
		{	
			WorldNormal = lerp( WorldNormal, normalize( WorldNormal - float3( 0.0, 0.9 * smoothstep( -0.6, 0.5, -WorldNormal.y ), 0.0 ) ), NegFogMultiplier ); // add more of bottom ambient below objects
			float3 Squared = WorldNormal * WorldNormal;
			// Select with constant indices instead of indexing the arrays with a per-pixel value. A runtime index forces the arrays into indexable temp / scratch memory on DX11 (FXC x# registers), SPIR-V (Function-storage arrays) and Metal (thread address space). Selects stay in registers.
			bool bNegX = WorldNormal.x < 0.0;
			bool bNegY = WorldNormal.y < 0.0;
			bool bNegZ = WorldNormal.z < 0.0;
			float3 DayX   = bNegX ? DayAmbientColors_[1]   : DayAmbientColors_[0];
			float3 DayY   = bNegY ? DayAmbientColors_[3]   : DayAmbientColors_[2];
			float3 DayZ   = bNegZ ? DayAmbientColors_[5]   : DayAmbientColors_[4];
			float3 NightX = bNegX ? NightAmbientColors_[1] : NightAmbientColors_[0];
			float3 NightY = bNegY ? NightAmbientColors_[3] : NightAmbientColors_[2];
			float3 NightZ = bNegZ ? NightAmbientColors_[5] : NightAmbientColors_[4];
			float3 Color = Squared.x * lerp( DayX, saturate( NIGHT_AMBIENT_BOOST * NightX ), vDayFactor ) + Squared.y * lerp( DayY, saturate( NIGHT_AMBIENT_BOOST * NightY ), vDayFactor ) + Squared.z * lerp( DayZ, saturate( NIGHT_AMBIENT_BOOST * NightZ ), vDayFactor );
			return Color;
		}

		float3 AmbientLight( float3 WorldNormal, float vDayFactor ) 
		{	
			float3 DayAmbientColors[6];
			DayAmbientColors[0] = DayAmbientMapPosX;
			DayAmbientColors[1] = DayAmbientMapNegX;
			DayAmbientColors[2] = DayAmbientMapPosY;
			DayAmbientColors[3] = DayAmbientMapNegY;
			DayAmbientColors[4] = DayAmbientMapPosZ;
			DayAmbientColors[5] = DayAmbientMapNegZ;
			float3 NightAmbientColors[6];
			NightAmbientColors[0] = NightAmbientMapPosX;
			NightAmbientColors[1] = NightAmbientMapNegX;
			NightAmbientColors[2] = NightAmbientMapPosY;
			NightAmbientColors[3] = NightAmbientMapNegY;
			NightAmbientColors[4] = NightAmbientMapPosZ;
			NightAmbientColors[5] = NightAmbientMapNegZ;
			return AmbientLight(WorldNormal, vDayFactor, DayAmbientColors, NightAmbientColors);
		}

		float Pow5( float x ) // x^5 with three multiplies instead of pow (log2 + mul + exp2), also slightly more precise
		{
			float x2 = x * x;
			return x2 * x2 * x;
		}

		float3 FresnelSchlick(float3 SpecularColor, float3 E, float3 H) // Direct lighting
		{
			return SpecularColor + (vec3(1.0f) - SpecularColor) * Pow5(1.0 - saturate(dot(E, H)));
		}

		float3 FresnelGlossy(float3 SpecularColor, float3 E, float3 N, float Smoothness) // Indirect lighting
		{
			return SpecularColor + (max(vec3(Smoothness), SpecularColor) - SpecularColor) * Pow5(1.0 - saturate(dot(E, N)));
		}

		float3 MetalnessToDiffuse(float Metalness, float3 DiffuseValue)
		{
			return lerp(DiffuseValue, vec3(0.0), Metalness);
		}

		float3 MetalnessToSpec(float Metalness, float3 DiffuseValue, float Spec)
		{
			return lerp(vec3(Spec), DiffuseValue, Metalness);
		}

		// Phong -----------------------
		float3 CalculatePBRSpecularPowerDir( float3 vToCameraDir, float3 vNormal, float3 vMaterialSpecularColor, float vSpecularPower, float3 vLightColor, float3 vLightDirIn ) // vToCameraDir == normalize( vCamPos - vPos ). Lets a light loop compute it once instead of once per light.
		{	
			float3 H = normalize( vToCameraDir + -vLightDirIn );
			float NdotH = saturate( dot( H, vNormal ) );
			float NdotL = saturate( dot( -vLightDirIn, vNormal ) );
			float vSpecTerm = saturate( pow( NdotH, vSpecularPower ) );
			return FresnelSchlick( vMaterialSpecularColor * SPECULAR_MULTIPLIER, -vLightDirIn, H ) * ( ( vSpecularPower + 2 ) / 8 ) * vSpecTerm * NdotL * vLightColor;
		}

		float3 CalculatePBRSpecularPower( float3 vPos, float3 vNormal, float3 vMaterialSpecularColor, float vSpecularPower, float3 vLightColor, float3 vLightDirIn )
		{
			return CalculatePBRSpecularPowerDir( normalize( vCamPos - vPos ), vNormal, vMaterialSpecularColor, vSpecularPower, vLightColor, vLightDirIn );
		}

		float3 CalculateLight( float3 vNormal, float3 vLightDirection, float3 vLightIntensity )
		{
			float NdotL = dot( vNormal, -vLightDirection );
			return max(NdotL, 0.0) * vLightIntensity;
		}

		bool PointLightInRange( float vDistSq, float vRadius ) // Light reaches the pixel exactly when distance < radius (for falloff >= 0), so test squared distance first and only take the sqrt for lights in range. Radius * abs( Radius ) keeps a radius <= 0 rejecting everything, as before.
		{
			return vDistSq < vRadius * abs( vRadius );
		}

		void PhongPointLight(PointLight aPointlight, LightingProperties aProperties, float3 vToCameraDir, inout float3 aDiffuseLightOut, inout float3 aSpecularLightOut)
		{
			float3 lightdir = aProperties._WorldSpacePos - aPointlight._Position;
			float lightDistSq = dot(lightdir, lightdir);
			if (PointLightInRange(lightDistSq, aPointlight._Radius))
			{
				float lightdist = sqrt(lightDistSq);
				float vLightIntensity = saturate((aPointlight._Radius - lightdist) / aPointlight._Falloff);
				lightdir /= lightdist;
				aDiffuseLightOut += CalculateLight(aProperties._Normal, lightdir, aPointlight._Color * vLightIntensity);
				aSpecularLightOut += CalculatePBRSpecularPowerDir(vToCameraDir, aProperties._Normal, aProperties._SpecularColor, aProperties._Glossiness, aPointlight._Color * vLightIntensity, lightdir);
			}
		}

		void PhongPointLight(PointLight aPointlight, LightingProperties aProperties, inout float3 aDiffuseLightOut, inout float3 aSpecularLightOut)
		{
			PhongPointLight(aPointlight, aProperties, normalize(vCamPos - aProperties._WorldSpacePos), aDiffuseLightOut, aSpecularLightOut);
		}

		// Blinn-Phong -----------------
		float GetNonLinearGlossiness(float aGlossiness)
		{
			return exp2(11.0 * aGlossiness); //exp2(GlossScale * Gloss + GlossBias)
		}

		float GetEnvmapMipLevel(float aGlossiness)
		{
			return (1.0 - aGlossiness) * (8.0);
		}

		void ImprovedBlinnPhong(float3 aLightColor, float3 aToLightDir, LightingProperties aProperties, out float3 aDiffuseLightOut, out float3 aSpecularLightOut)
		{
			float3 H = normalize(aProperties._ToCameraDir + aToLightDir);
			float NdotL = saturate(dot(aProperties._Normal, aToLightDir));
			float NdotH = saturate(dot(aProperties._Normal, H));
			float normalization = (aProperties._NonLinearGlossiness + 2.0) / 8.0;
			float3 specColor = normalization * pow(NdotH, aProperties._NonLinearGlossiness) * FresnelSchlick(aProperties._SpecularColor, aToLightDir, H);
			aDiffuseLightOut = aLightColor * NdotL;
			aSpecularLightOut = specColor * aLightColor * NdotL;
		}

		void ImprovedBlinnPhongPointLight(PointLight aPointlight, LightingProperties aProperties, inout float3 aDiffuseLightOut, inout float3 aSpecularLightOut)
		{
			float3 posToLight = aPointlight._Position - aProperties._WorldSpacePos;
			float lightDistSq = dot(posToLight, posToLight);
			if (PointLightInRange(lightDistSq, aPointlight._Radius))
			{
				float lightDistance = sqrt(lightDistSq);
				float lightIntensity = saturate((aPointlight._Radius - lightDistance) / aPointlight._Falloff);
				float3 toLightDir = posToLight / lightDistance;
				float3 diffLight;
				float3 specLight;
				ImprovedBlinnPhong(aPointlight._Color * lightIntensity, toLightDir, aProperties, diffLight, specLight);
				aDiffuseLightOut += diffLight;
				aSpecularLightOut += specLight;
			}
		}

		float WrapSourceX( float vWorldX, float vSourceX ) // Moves vSourceX by +/- MAP_SIZE_X when it is more than half a map away (same result as the old if/else chain)
		{
			float vHalf = MAP_SIZE_X * 0.5;
			float vDelta = vWorldX - vSourceX;
			return vSourceX + MAP_SIZE_X * ( float( vDelta > vHalf ) - float( vDelta < -vHalf ) );
		}

		float3 CalculateSunDirection( float3 vWorldPos, float3 vGlobeNormal, float3 SunPos, float3 SecondSunPos, float3 MoonPos, float3 SecondMoonPos )
		{
			float vSelected = DayNightFactor( vGlobeNormal, 0.0f, 0.0001f );
			float3 vSourcePos = lerp( SunPos, MoonPos, vSelected );
			float3 vSecondSourcePos = lerp( SecondSunPos, SecondMoonPos, vSelected );
			vSourcePos.x = WrapSourceX( vWorldPos.x, vSourcePos.x );
			vSecondSourcePos.x = WrapSourceX( vWorldPos.x, vSecondSourcePos.x );
			float lerpFactor = abs( vWorldPos.x - vSourcePos.x ) / (MAP_SIZE_X * 0.5);
			lerpFactor = smoothstep(0.5, 1.0, lerpFactor);
			vSourcePos = lerp( vSourcePos, vSecondSourcePos, lerpFactor );
			return normalize( vWorldPos - vSourcePos );
		}

		float3 CalculateSunDirection( float3 vWorldPos, float3 SunPos, float3 SecondSunPos, float3 MoonPos, float3 SecondMoonPos )
		{
			return CalculateSunDirection( vWorldPos, CalcGlobeNormal( vWorldPos.xz ), SunPos, SecondSunPos, MoonPos, SecondMoonPos );
		}

		float3 CalculateSunDirection( float3 vWorldPos, float3 vGlobeNormal ) // Pass a globe normal you already have from CalcGlobeNormal( vWorldPos.xz ) to avoid recomputing it
		{
			return CalculateSunDirection( vWorldPos, vGlobeNormal, vVirtualSunPos.xyz, vSecondVirtualSunPos.xyz, vVirtualMoonPos.xyz, vSecondVirtualMoonPos.xyz );
		}

		float3 CalculateSunDirection( float3 vWorldPos )
		{
			return CalculateSunDirection( vWorldPos, CalcGlobeNormal( vWorldPos.xz ) );
		}

		float3 CalculateSunDirectionWater( float3 vWorldPos, float3 vGlobeNormal )
		{
			return CalculateSunDirection( vWorldPos, vGlobeNormal, vVirtualSunPos.xwz, vSecondVirtualSunPos.xwz, vVirtualMoonPos.xwz, vSecondVirtualMoonPos.xwz );
		}

		float3 CalculateSunDirectionWater( float3 vWorldPos )
		{
			return CalculateSunDirectionWater( vWorldPos, CalcGlobeNormal( vWorldPos.xz ) );
		}

		// Common lighting functions ----
		void CalculateSunLight(LightingProperties aProperties, float aShadowTerm, float3 vLightSourceDirection, float3 vGlobeNormal, out float3 aDiffuseLightOut, out float3 aSpecularLightOut )
		{
			float vSunDot = dot( vGlobeNormal, DayNight_Hour_SunDir.yzw );
			float vDayFactor = 1.0f - DayNightFactorFromDot( vSunDot, FEATHER_MIN, FEATHER_MAX );
			float vNightFactor = DayNightFactorFromDot( vSunDot, MOON_FEATHER_MIN, MOON_FEATHER_MAX );
			aShadowTerm = aShadowTerm * saturate( vDayFactor + vNightFactor );
			float3 sunIntensity = SunDiffuseIntensity.rgb * SunDiffuseIntensity.a * aShadowTerm * vDayFactor + MoonDiffuseIntensity.rgb * MoonDiffuseIntensity.a * aShadowTerm * vNightFactor;
			#ifdef PDX_IMPROVED_BLINN_PHONG
				ImprovedBlinnPhong(sunIntensity, -vLightSourceDirection, aProperties, aDiffuseLightOut, aSpecularLightOut);
			#else
				aDiffuseLightOut = CalculateLight(aProperties._Normal, vLightSourceDirection, sunIntensity);
				aSpecularLightOut = CalculatePBRSpecularPower(aProperties._WorldSpacePos, aProperties._Normal, aProperties._SpecularColor, aProperties._Glossiness, sunIntensity, vLightSourceDirection);
			#endif
			aSpecularLightOut *= SunSpecularIntensity;
		}

		void CalculateSunLight(LightingProperties aProperties, float aShadowTerm, float3 vLightSourceDirection, out float3 aDiffuseLightOut, out float3 aSpecularLightOut )
		{
			CalculateSunLight( aProperties, aShadowTerm, vLightSourceDirection, CalcGlobeNormal( aProperties._WorldSpacePos.xz ), aDiffuseLightOut, aSpecularLightOut );
		}

		void CalculateSunLight(LightingProperties aProperties, float aShadowTerm, out float3 aDiffuseLightOut, out float3 aSpecularLightOut )
		{
			float3 vGlobeNormal = CalcGlobeNormal( aProperties._WorldSpacePos.xz );
			float3 vLightSourceDirection = CalculateSunDirection( aProperties._WorldSpacePos, vGlobeNormal );
			CalculateSunLight(aProperties, aShadowTerm, vLightSourceDirection, vGlobeNormal, aDiffuseLightOut, aSpecularLightOut );
		}

		void CalculatePointLight(PointLight aPointlight, LightingProperties aProperties, float3 vToCameraDir, inout float3 aDiffuseLightOut, inout float3 aSpecularLightOut) // vToCameraDir == normalize( vCamPos - aProperties._WorldSpacePos ). Only the Phong path needs it; improved Blinn-Phong already uses aProperties._ToCameraDir.
		{
			#ifdef PDX_IMPROVED_BLINN_PHONG
				ImprovedBlinnPhongPointLight(aPointlight, aProperties, aDiffuseLightOut, aSpecularLightOut);
			#else
				PhongPointLight(aPointlight, aProperties, vToCameraDir, aDiffuseLightOut, aSpecularLightOut);
			#endif
		}

		void CalculatePointLight(PointLight aPointlight, LightingProperties aProperties, inout float3 aDiffuseLightOut, inout float3 aSpecularLightOut)
		{
			#ifdef PDX_IMPROVED_BLINN_PHONG
				ImprovedBlinnPhongPointLight(aPointlight, aProperties, aDiffuseLightOut, aSpecularLightOut);
			#else
				PhongPointLight(aPointlight, aProperties, aDiffuseLightOut, aSpecularLightOut);
			#endif
		}

		float3 ComposeLight(LightingProperties aProperties, float3 aDiffuseLight, float3 aSpecularLight, float3 vGlobeNormal )
		{
			float vDayNight = DayNightFactor( vGlobeNormal );
			float3 vAmbientColor = AmbientLight(aProperties._Normal, vDayNight);
			float3 diffuse = ((vAmbientColor + aDiffuseLight) * aProperties._Diffuse) * HdrRange;
			float3 specular = aSpecularLight;
			return diffuse + specular;
		}

		float3 ComposeLight(LightingProperties aProperties, float3 aDiffuseLight, float3 aSpecularLight )
		{
			return ComposeLight( aProperties, aDiffuseLight, aSpecularLight, CalcGlobeNormal( aProperties._WorldSpacePos.xz ) );
		}

		float3 CalcSnowAmbient( float3 aDiffuseLight, float vSnowFactor )
		{
			return float3(0.2, 0.7, 1) * 0.07 * smoothstep(0.0, 0.1, vSnowFactor );
		}

		float3 ComposeLightSnow(LightingProperties aProperties, float3 aDiffuseLight, float3 aSpecularLight, float vSnowFactor, float3 vGlobeNormal )
		{
			float vDayNight = DayNightFactor( vGlobeNormal );
			float3 vAmbientColor = AmbientLight(aProperties._Normal, vDayNight);
			#ifdef LOW_END_GFX
				return (((vAmbientColor + aDiffuseLight) * aProperties._Diffuse) * HdrRange) + aSpecularLight;
			#else
				float3 SnowAmbient = CalcSnowAmbient(aDiffuseLight, vSnowFactor);
				return (((SnowAmbient + vAmbientColor + aDiffuseLight) * aProperties._Diffuse) * HdrRange) + aSpecularLight;
			#endif
		}

		float3 ComposeLightSnow(LightingProperties aProperties, float3 aDiffuseLight, float3 aSpecularLight, float vSnowFactor )
		{
			return ComposeLightSnow( aProperties, aDiffuseLight, aSpecularLight, vSnowFactor, CalcGlobeNormal( aProperties._WorldSpacePos.xz ) );
		}

		float3 ComposeLightMesh(LightingProperties aProperties, float3 aDiffuseLight, float3 aSpecularLight, float vSnowFactor, float3 vGlobeNormal )
		{
			float vDayNight = DayNightFactor( vGlobeNormal );
			float3 DayAmbientColors[6];
			DayAmbientColors[0] = AmbientPosX;
			DayAmbientColors[1] = AmbientNegX;
			DayAmbientColors[2] = AmbientPosY;
			DayAmbientColors[3] = AmbientNegY;
			DayAmbientColors[4] = AmbientPosZ;
			DayAmbientColors[5] = AmbientNegZ;
			float3 NightAmbientColors[6];
			NightAmbientColors[0] = NightAmbientPosX;
			NightAmbientColors[1] = NightAmbientNegX;
			NightAmbientColors[2] = NightAmbientPosY;
			NightAmbientColors[3] = NightAmbientNegY;
			NightAmbientColors[4] = NightAmbientPosZ;
			NightAmbientColors[5] = NightAmbientNegZ;
			float3 vAmbientColor = AmbientLight(aProperties._Normal, vDayNight, DayAmbientColors, NightAmbientColors);
			float3 SnowAmbient = CalcSnowAmbient(aDiffuseLight, vSnowFactor);
			float3 diffuse = ((SnowAmbient + vAmbientColor + aDiffuseLight) * aProperties._Diffuse) * HdrRange;
			float3 specular = aSpecularLight;
			return diffuse + specular;
		}

		float3 ComposeLightMesh(LightingProperties aProperties, float3 aDiffuseLight, float3 aSpecularLight, float vSnowFactor )
		{
			return ComposeLightMesh( aProperties, aDiffuseLight, aSpecularLight, vSnowFactor, CalcGlobeNormal( aProperties._WorldSpacePos.xz ) );
		}

		float4 gradient_border_multisample_alpha( in float4 vCh, in sampler2D TexCh, in float2 vUV )
		{
			#ifdef LOW_END_GFX
				return vCh;
			#elif defined( GB_FAST_MULTISAMPLE )
				// Opt-in approximation: 4 diagonal taps instead of a 3x3 box (8 fewer fetches per channel). 0.8165 = sqrt(2/3) gives the same blur width (variance) per axis as the 3-tap box. vCh is unused here, so the caller's center fetch is dead-code eliminated.
				float vOffsetX = 0.8165f * 0.5f / MAP_SIZE_X;
				float vOffsetY = 0.8165f * 0.5f / MAP_SIZE_Y;
				float4 vResult = tex2D( TexCh, vUV + float2( -vOffsetX, -vOffsetY ) );
				vResult += tex2D( TexCh, vUV + float2(  vOffsetX, -vOffsetY ) );
				vResult += tex2D( TexCh, vUV + float2( -vOffsetX,  vOffsetY ) );
				vResult += tex2D( TexCh, vUV + float2(  vOffsetX,  vOffsetY ) );
				return vResult * 0.25f;
			#else
				float vOffsetX = -0.5f / MAP_SIZE_X;
				float vOffsetY = -0.5f / MAP_SIZE_Y;
				float4 vResult = vCh;
				vResult += tex2D( TexCh, vUV + float2( -vOffsetX, 0 ) );
				vResult += tex2D( TexCh, vUV + float2( 0, -vOffsetY ) );
				vResult += tex2D( TexCh, vUV + float2( vOffsetX, 0 ) );
				vResult += tex2D( TexCh, vUV + float2( 0, vOffsetY ) );
				vResult += tex2D( TexCh, vUV + float2( -vOffsetX, -vOffsetY ) );
				vResult += tex2D( TexCh, vUV + float2(  vOffsetX, -vOffsetY ) );
				vResult += tex2D( TexCh, vUV + float2(  vOffsetX,  vOffsetY ) );
				vResult += tex2D( TexCh, vUV + float2( -vOffsetX,  vOffsetY ) );
				vResult /= 9;
				return vResult;
			#endif
		}

		float4 gradient_border_multisample_alpha_grad( in sampler2D TexCh, in float2 vUV, in float2 vDX, in float2 vDY ) // Same as gradient_border_multisample_alpha( tex2D( TexCh, vUV ), TexCh, vUV ), but every fetch uses the given gradients, so it can be called after a per-pixel early return or inside a branch.
		{
			#ifdef LOW_END_GFX
				return tex2Dgrad( TexCh, vUV, vDX, vDY );
			#elif defined( GB_FAST_MULTISAMPLE )
				float vOffsetX = 0.8165f * 0.5f / MAP_SIZE_X;
				float vOffsetY = 0.8165f * 0.5f / MAP_SIZE_Y;
				float4 vResult = tex2Dgrad( TexCh, vUV + float2( -vOffsetX, -vOffsetY ), vDX, vDY );
				vResult += tex2Dgrad( TexCh, vUV + float2(  vOffsetX, -vOffsetY ), vDX, vDY );
				vResult += tex2Dgrad( TexCh, vUV + float2( -vOffsetX,  vOffsetY ), vDX, vDY );
				vResult += tex2Dgrad( TexCh, vUV + float2(  vOffsetX,  vOffsetY ), vDX, vDY );
				return vResult * 0.25f;
			#else
				float vOffsetX = -0.5f / MAP_SIZE_X;
				float vOffsetY = -0.5f / MAP_SIZE_Y;
				float4 vResult = tex2Dgrad( TexCh, vUV, vDX, vDY );
				vResult += tex2Dgrad( TexCh, vUV + float2( -vOffsetX, 0 ), vDX, vDY );
				vResult += tex2Dgrad( TexCh, vUV + float2( 0, -vOffsetY ), vDX, vDY );
				vResult += tex2Dgrad( TexCh, vUV + float2( vOffsetX, 0 ), vDX, vDY );
				vResult += tex2Dgrad( TexCh, vUV + float2( 0, vOffsetY ), vDX, vDY );
				vResult += tex2Dgrad( TexCh, vUV + float2( -vOffsetX, -vOffsetY ), vDX, vDY );
				vResult += tex2Dgrad( TexCh, vUV + float2(  vOffsetX, -vOffsetY ), vDX, vDY );
				vResult += tex2Dgrad( TexCh, vUV + float2(  vOffsetX,  vOffsetY ), vDX, vDY );
				vResult += tex2Dgrad( TexCh, vUV + float2( -vOffsetX,  vOffsetY ), vDX, vDY );
				vResult /= 9;
				return vResult;
			#endif
		}

		float gradient_border_camera_distance()
		{
			return 1.0f - clamp( cam_distance( GB_CAM_MIN, GB_CAM_MAX ), 0, GB_CAM_MAX_FILLING_CLAMP );
		}

		float gradient_border_distance_to_alpha( float vDist, float vCamDist )
		{
			vDist = 1.0f - vDist;
			vDist *= ( vCamDist - GB_THRESHOLD ) / ( GB_THRESHOLD2 );
			return 1.0f - saturate( vDist );
		}

		float CalculateBorderStripes( in float2 uv )
		{
				float t = 3.14159 * 2 / 3; // diagonal
			float w = BORDER_MAP_TILE;			  // larger value gives smaller width
			float stripeVal = cos( ( uv.x * cos( t ) * w ) + ( uv.y * sin( t ) * w ) ); 
			float camDist = cam_distance( 100.0, 200.0 );
			stripeVal += .75f + camDist;
			stripeVal = smoothstep(0.0, 1.0, stripeVal * 2 ) * lerp(1.0, 0.3, camDist);
			stripeVal = lerp ( lerp( -.03, .01, stripeVal ), 0.f, camDist );
			return stripeVal;
		}	
		
		// vFXAlphaOut receives tex2D( gbTex2, uv ).g, which gradient_border_apply previously fetched a second time
		float gradient_border_process_channel( out float3 vCh, out float vFXAlphaOut, float3 vInit, float vCamDist, float3 vNormal, float2 uv, in sampler2D gbTex, in sampler2D gbTex2, float vOutlineMult, float vOutlineCutoff, float vStrength )
		{
			vCh = vInit;
			const float PulseSpeedMult = 3.5f;
			float2 FX_Alpha = tex2D( gbTex2, uv ).bg;
			vFXAlphaOut = FX_Alpha.g;
			vStrength *= lerp( lerp( 0.45f, 1.0f, 1.0f - FX_Alpha.r ), 1.0f, ( sin( vGlobalTime * PulseSpeedMult ) + 1.0f ) / 2 );
			float vFullWidth = 5.25f / 255.0f;//lerp( 5.25f, 0.01f, FX_Alpha.r ) / 255.f;
			float vGradientWidth = 0.5f / 255.0f;//lerp( 0.5f, 0.1f, FX_Alpha.r ) / 255.f;
			float4 vGBDist = gradient_border_multisample_alpha( tex2D( gbTex, uv ), gbTex, uv ); // Grab multisampled border color
			float Alpha = vGBDist.a;
			float vColorOpacity = Levels( Alpha, 0.0f, vOutlineCutoff ); // Check how much color and how much outline there is
			float vOutline = 1.0f - Levels( Alpha, vOutlineCutoff, 1.0f );
			float vOldOutline = vOutline;
			vOutline *= floor(vColorOpacity);
			vOutline *= vOutlineMult;
			vColorOpacity = gradient_border_distance_to_alpha( vColorOpacity, vCamDist ); // Convert "heightmap" to "fill" regarding camera distance (the whole magic in this function)
			vColorOpacity *= floor(vOldOutline); // Now when vOutline > 0 then vColorOpacity = 0, and other way around. Never both values will be > 0.
			float vThick = smoothstep( 0.f, 1.f, Levels( Alpha, vOutlineCutoff - vFullWidth, vOutlineCutoff - vFullWidth + vGradientWidth ) ) ;
			vThick *= floor(vOldOutline);
			float vMaxGradient = max( vColorOpacity, vOutline );
			vCh = lerp( vCh, vGBDist.rgb, max( vMaxGradient, vThick )* vStrength);
			vCh = lerp( vCh, vCh * .5, vThick ); // Make the outline edge darker
			return max( vMaxGradient, vThick ) * FX_Alpha.g;
		}

		float gradient_border_process_channel( out float3 vCh, float3 vInit, float vCamDist, float3 vNormal, float2 uv, in sampler2D gbTex, in sampler2D gbTex2, float vOutlineMult, float vOutlineCutoff, float vStrength )
		{
			float vUnused;
			return gradient_border_process_channel( vCh, vUnused, vInit, vCamDist, vNormal, uv, gbTex, gbTex2, vOutlineMult, vOutlineCutoff, vStrength );
		}

		void gradient_border_apply( inout float3 vColor, float3 vNormal, float2 vUV, in sampler2D TexCh1, in sampler2D TexCh2, float vOutlineMult, float2 vOutlineCutoff, float2 vCamDistOverride, inout float vBloomAlpha )
		{
			#ifndef GRADIENT_BORDERS
				vBloomAlpha = 1.0f;
			#else
				float vGBCamDist = gradient_border_camera_distance(); // Check the distance of camera (value 0-1)
				float vGBCamDistCh1 = saturate( ( vGBCamDist * int( 1.0f - vCamDistOverride.x ) ) + vCamDistOverride.x ); // Handle camera distance overriding (unique for each channel)
				float vGBCamDistCh2 = saturate( ( vGBCamDist * int( 1.0f - vCamDistOverride.y ) ) + vCamDistOverride.y );
				float HalfPix = 0.5f / GB_TextureHeight; // Split UV to correct offset in height, as 1st channel is the top half part of the texture, and 2nd channel is bottom half
				vUV.y *= 0.5f - HalfPix;
				float2 vUV2 = float2( vUV.x, vUV.y + 0.5f );
				float3 vGradMix; // Calculate color and transparency of both channels
				float TranspA;
				float TranspB;
				float vGBOpacity = GB_OPACITY_NEAR + ( 1.0f - vGBCamDist ) * ( GB_OPACITY_FAR - GB_OPACITY_NEAR );
				float vAlpha1 = gradient_border_process_channel( vGradMix, TranspA, vColor, vGBCamDistCh1, vNormal, vUV, TexCh1, TexCh2, vOutlineMult, vOutlineCutoff.x, GB_STRENGTH_CH1 );
				vColor = lerp( vColor, vGradMix, vGBOpacity * TranspA ); // Now mix, the resultat with background
				float vAlpha2 = gradient_border_process_channel( vGradMix, TranspB, vColor, vGBCamDistCh2, vNormal, vUV2, TexCh1, TexCh2, vOutlineMult, vOutlineCutoff.y, (1.0 - vAlpha1 * GB_STRENGTH_CH1 * GB_FIRST_LAYER_PRIORITY) * GB_STRENGTH_CH2 );
				vColor = lerp( vColor, vGradMix, vGBOpacity * TranspB );
				vBloomAlpha = 1.0f - max( vAlpha1, vAlpha2 ); // Return some alpha, so the postprocess will ignore gradient borders when applying season coloring overlay (we don't want to affect the colors especially when camera is zoomed out, and everything is 100% filled)
			#endif
		}

		float gradient_border_channel_params( out float3 vGBRgb, out float vMix, out float vThickOut, out float vFXAlphaOut, float vCamDist, float2 uv, in sampler2D gbTex, in sampler2D gbTex2, float vOutlineMult, float vOutlineCutoff, float vStrength ) // Everything gradient_border_process_channel computes that does NOT depend on the color being blended.
		{
			const float PulseSpeedMult = 3.5f;
			float2 FX_Alpha = tex2D( gbTex2, uv ).bg;
			vFXAlphaOut = FX_Alpha.g;
			vStrength *= lerp( lerp( 0.45f, 1.0f, 1.0f - FX_Alpha.r ), 1.0f, ( sin( vGlobalTime * PulseSpeedMult ) + 1.0f ) / 2 );
			float vFullWidth = 5.25f / 255.0f;
			float vGradientWidth = 0.5f / 255.0f;
			float4 vGBDist = gradient_border_multisample_alpha( tex2D( gbTex, uv ), gbTex, uv );
			float Alpha = vGBDist.a;
			float vColorOpacity = Levels( Alpha, 0.0f, vOutlineCutoff );
			float vOutline = 1.0f - Levels( Alpha, vOutlineCutoff, 1.0f );
			float vOldOutline = vOutline;
			vOutline *= floor(vColorOpacity);
			vOutline *= vOutlineMult;
			vColorOpacity = gradient_border_distance_to_alpha( vColorOpacity, vCamDist );
			vColorOpacity *= floor(vOldOutline);
			float vThick = smoothstep( 0.f, 1.f, Levels( Alpha, vOutlineCutoff - vFullWidth, vOutlineCutoff - vFullWidth + vGradientWidth ) ) ;
			vThick *= floor(vOldOutline);
			float vMaxGradient = max( vColorOpacity, vOutline );
			vGBRgb = vGBDist.rgb;
			vMix = max( vMaxGradient, vThick ) * vStrength;
			vThickOut = vThick;
			return max( vMaxGradient, vThick ) * FX_Alpha.g;
		}

		float3 gradient_border_blend_channel( float3 vColor, float3 vGBRgb, float vMix, float vThick, float vWeight ) // The color-dependent part of gradient_border_process_channel plus the final mix with the background
		{
			float3 vCh = lerp( vColor, vGBRgb, vMix );
			vCh = lerp( vCh, vCh * .5, vThick ); // Make the outline edge darker
			return lerp( vColor, vCh, vWeight );
		}

		void gradient_border_apply2( inout float3 vColorA, inout float3 vColorB, float3 vNormal, float2 vUV, in sampler2D TexCh1, in sampler2D TexCh2, float vOutlineMult, float2 vOutlineCutoff, float2 vCamDistOverride, inout float vBloomAlpha ) // Same as calling gradient_border_apply once on vColorA and once on vColorB with identical arguments, but the border textures (about 20 fetches) are sampled once instead of twice.
		{
			#ifndef GRADIENT_BORDERS
				vBloomAlpha = 1.0f;
			#else
				float vGBCamDist = gradient_border_camera_distance();
				float vGBCamDistCh1 = saturate( ( vGBCamDist * int( 1.0f - vCamDistOverride.x ) ) + vCamDistOverride.x );
				float vGBCamDistCh2 = saturate( ( vGBCamDist * int( 1.0f - vCamDistOverride.y ) ) + vCamDistOverride.y );
				float HalfPix = 0.5f / GB_TextureHeight;
				vUV.y *= 0.5f - HalfPix;
				float2 vUV2 = float2( vUV.x, vUV.y + 0.5f );
				float vGBOpacity = GB_OPACITY_NEAR + ( 1.0f - vGBCamDist ) * ( GB_OPACITY_FAR - GB_OPACITY_NEAR );
				float3 vGBRgb1, vGBRgb2;
				float vMix1, vMix2, vThick1, vThick2, TranspA, TranspB;
				float vAlpha1 = gradient_border_channel_params( vGBRgb1, vMix1, vThick1, TranspA, vGBCamDistCh1, vUV, TexCh1, TexCh2, vOutlineMult, vOutlineCutoff.x, GB_STRENGTH_CH1 );
				float vAlpha2 = gradient_border_channel_params( vGBRgb2, vMix2, vThick2, TranspB, vGBCamDistCh2, vUV2, TexCh1, TexCh2, vOutlineMult, vOutlineCutoff.y, (1.0 - vAlpha1 * GB_STRENGTH_CH1 * GB_FIRST_LAYER_PRIORITY) * GB_STRENGTH_CH2 );
				vColorA = gradient_border_blend_channel( gradient_border_blend_channel( vColorA, vGBRgb1, vMix1, vThick1, vGBOpacity * TranspA ), vGBRgb2, vMix2, vThick2, vGBOpacity * TranspB ); // Channel 2 blends on top of the result of channel 1, as in gradient_border_apply
				vColorB = gradient_border_blend_channel( gradient_border_blend_channel( vColorB, vGBRgb1, vMix1, vThick1, vGBOpacity * TranspA ), vGBRgb2, vMix2, vThick2, vGBOpacity * TranspB );
				vBloomAlpha = 1.0f - max( vAlpha1, vAlpha2 );
			#endif
		}
		
		float CalculateOccupationMask( in float2 uv )
		{
			float t = 3.14159 / 8.0; // diagonal
			float w = SEC_MAP_TILE; // larger value gives smaller width
			float stripeVal = cos( ( uv.x * cos( t ) * w ) + ( uv.y * sin( t ) * w ) ); 
			float camDist = cam_distance( 300.0, 1200.0 );
			stripeVal += camDist * 1.5;
			stripeVal = smoothstep(0.0, 1.0, stripeVal*1.7) * lerp(1.0, 0.3, camDist);
			return stripeVal;
		}	
		
		void secondary_color_mask( inout float3 vColor, float3 vNormal, float2 vUV, in sampler2D TexMaskSampler, inout float vBloomAlpha )
		{
			float4 vColorMask = tex2D( TexMaskSampler, vUV ).rgba;
			float vOccupationMask = CalculateOccupationMask( vUV );
			vOccupationMask *= vColorMask.a;
			vBloomAlpha = vBloomAlpha * ( 1.0f - vOccupationMask );
			vColor = lerp( vColor, vColorMask.rgb, vOccupationMask );
		}
		
		void dominance_fx_apply(inout float3 Color, float3 Normal, float2 UV, in sampler2D Texture1, in sampler2D Texture2, in sampler2D Texture3, float2 OutlineCutoff, float2 CameraDistOverride, float OutlineMult)
		{
			float HalfPix = 0.5f / GB_TextureHeight; // Since the gradient border texture is divided in two vertically, we need to map the UV to the expected part
			float2 GBUV = float2(UV.x, UV.y * 0.5f - HalfPix);
			float2 vUVdx = ddx( UV ); // Derivatives for the fetches that now come after the early return below (tex2Dgrad: same mips as tex2D)
			float2 vUVdy = ddy( UV );
			float2 vGBdx = float2( vUVdx.x, vUVdx.y * 0.5f );
			float2 vGBdy = float2( vUVdy.x, vUVdy.y * 0.5f );
			float4 Sample = tex2D( Texture2, GBUV );
			float ControlGamma = ToGamma( Sample.r ); // only .r of the old ColorMask was ever read
			const float FadeSpeed = 1.5f; // Some constants, defining them here probably isn't best practice, but they only impact this function, and it seems excessive to try to send any of these except potentially TexSize through the constant buffer.
			const float ContestedPulseSpeed = 2.5f;
			const float MinFade = 0.2;
			const float MaxFade = 0.23;
			// Mapped direction is whether the dominance is increasing or decreasing, where 1 is increasing, -1 is decreasing, and 0 is neither. ColorMask.a will be in 0-1 space, where 0-0.49999... will be neither. values of 0.5 - 1.0 will be mapped to -1 and 1. 
			// We do a bit of math magic to transpose it to the desired values. Control of the region is the same, but with the red channel instead of the alpha
			float ContestedBy = round(Sample.a) * ( Sample.a * 4.f - 3.f );
			float Control = round(ControlGamma) * ( ControlGamma * 4.f - 3.f );
			// IsRegionRelevant below is saturate( |Control| + |ContestedBy| ) * ( 1 - floor( Alpha ) ), and Alpha >= 0, so it can never exceed the first factor. When that is already under the 0.99 threshold the pixel returns anyway: do it now, before the team color, the 3x3 border fetches and the sines. That is almost every pixel.
			if ( saturate( abs(Control) + abs(ContestedBy) ) < 0.99f )
			{
				return;
			}
			float3 EnemyColor = tex2Dgrad( Texture3, float2(0,0), vGBdx, vGBdy ).rgb;
			float3 FriendlyColor = tex2Dgrad( Texture3, float2(1,0), vGBdx, vGBdy ).rgb;
			float Opacity = lerp( MinFade, MaxFade, ( sin( vGlobalTime * FadeSpeed ) + 1 ) * 0.5); // Calculate the pulsating effect, very simple sine function with some parameters.
			float ContestedIntensity = lerp( 0.8f, 1.5f, ( sin( vGlobalTime * FadeSpeed*2 ) + 1 ) * 0.5);
			float3 OverlayColor = abs(Control)*lerp(EnemyColor, FriendlyColor, (Control + 1)/2);
			float4 GBDist = gradient_border_multisample_alpha_grad( Texture1, GBUV, vGBdx, vGBdy ); // This part is taken from the gradient_border_apply function. It calculates the actual border gradient, and we use it for the alpha
			float Alpha = GBDist.a;
			float IsRegionRelevant = saturate(abs(Control) + abs(ContestedBy))* (1- floor(Alpha));
			if (IsRegionRelevant < 0.99)
			{
				return;
			}
			float ColorOpacity = Levels( Alpha, 0.0f, OutlineCutoff.x );
			float Outline = 1.0f - Levels( Alpha,OutlineCutoff.x, 1.0f );
			float OldOutline = Outline;
			Outline *= floor(ColorOpacity);
			if (Outline > 0)
			{
				return;
			}
			Outline *= OutlineMult;
			float GBCamDist = gradient_border_camera_distance();
			float SaturatedCamDistOveride = saturate( ( GBCamDist * int( 1.0f - CameraDistOverride.x ) ) + CameraDistOverride.x );
			ColorOpacity = gradient_border_distance_to_alpha( ColorOpacity, SaturatedCamDistOveride );
			ColorOpacity *= floor(OldOutline);
			float MaxGradient = max(ColorOpacity,Outline);
			float OuterFade = max(1.f - (MaxGradient + 0.05f), 0.0f);
			if (abs(ContestedBy) > 0.7f)
			{
				float3 ContestedColor = lerp(EnemyColor, FriendlyColor, (ContestedBy + 1)/2);
				OverlayColor = lerp(OverlayColor, ContestedColor,saturate(MaxGradient * ContestedIntensity));
				OuterFade = saturate(OuterFade * 2);
			}
			Color = lerp( Color, OverlayColor, Opacity * OuterFade); // Finally, we apply it to the input color by interpolating our resulting color, using our numerous alphas as the t value. Most of them are either 1 or 0, which essentially filters out the effect for regions that shouldn't be affected by it
		}

		void calculate_map_tex_index( float4 IDs, out float4 IndexU, out float4 IndexV, out float vAllSame ) // Taken out from pdxmap.lua so other shaders can have access to it
		{
			IDs *= 255.0f;
			vAllSame = saturate( IDs.z - 98.0f ); // we've added 100 to first if all IDs are same
			IDs.z -= vAllSame * 100.0f;
			IndexV = trunc( ( IDs + 0.5f ) / MAP_NUM_TILES );
			IndexU = trunc( IDs - ( IndexV * MAP_NUM_TILES ) + 0.5f );
		}

		float mipmapLevel( float2 uv )
		{
			float2 dx = ddx( uv * TEXELS_PER_TILE );
			float2 dy = ddy( uv * TEXELS_PER_TILE );
			float d = max( dot(dx, dx), dot(dy, dy) );
			return 0.5f * log2( d );
		}

		float4 sample_terrain( float IndexU, float IndexV, float2 vTileRepeat, float vMipTexels, float lod )
		{
			vTileRepeat = frac( vTileRepeat );
			#ifdef NO_SHADER_TEXTURE_LOD
				vTileRepeat *= 0.96;
				vTileRepeat += 0.02;
			#endif
			float vTexelsPerTile = vMipTexels / MAP_NUM_TILES;
			vTileRepeat *= ( vTexelsPerTile - 1.0f ) / vTexelsPerTile;
			return float4( ( float2( IndexU, IndexV ) + vTileRepeat ) / MAP_NUM_TILES + 0.5f / vMipTexels, 0.0f, lod );
		}

		float3 CalcWaterNormal( float2 uv, float vSpeed, in sampler2D NoiseSampler )
		{
			float2 time1 = vSpeed * float2( 0.3f, 0.7f ) * 2.0f;
			float2 uv1 = uv * 250.f;
			float2 time2 = vSpeed * float2( -0.6f, 0.45f ) * 2.0f;
			float2 uv2 = uv * 190.f;
			float2 time3 = vSpeed * float2( 0.3f, -0.7f ) * 2.0f;
			float2 uv3 = uv * 80.f;
			float2 time4 = vSpeed * float2( -0.2f, 0.5f ) * 3.75f;
			float2 uv4 = uv * 160.f;
			float3 noiseNormal1 = normalize( tex2D( NoiseSampler, uv1 + time1 ).rbg - 0.5f );
			float3 noiseNormal2 = normalize( tex2D( NoiseSampler, uv2 + time2 ).rbg - 0.5f );
			float3 noiseNormal3 = normalize( ( tex2D( NoiseSampler, uv3 + time3 ).rbg - 0.5f ) * float3( 1, 4, 1 ) );
			float3 noiseNormal4 = normalize( ( tex2D( NoiseSampler, uv4 + time4 ).rbg - 0.5f ) * float3( 1, 4, 1 ) );
			float3 normalNoise = lerp( noiseNormal1 + noiseNormal2, noiseNormal3 + noiseNormal4, saturate( vCamPos.y / 500.0f ) );
			return normalize( normalNoise );
		}

		void BlendLEAN( float t, float2 B1, float3 M1, float2 B2, float3 M2, out float2 Bout, out float3 Mout )
		{
			float u = t;
			t = 1.0f - t;
			float t2 = t * t;
			float u2 = u * u;
			Bout = B1 * t + B2 * u;
			Mout.x = M1.x*t2 + M2.x*u2 + 2*t*u*B1.x*B2.x;
			Mout.y = M1.y*t2 + M2.y*u2 + 2*t*u*B1.y*B2.y;
			Mout.z = M1.z*t2 + M2.z*u2 + t*u*B1.x*B2.y + t*u*B1.y*B2.x;
		}

		void DecodeLEAN( float4 lean1, float4 lean2, out float2 Bout, out float3 Mout )
		{
			float vScale = 1.7f;
			Bout = ( 2*lean2.xy - 1 ) * vScale;
			Mout = float3( lean2.zw, ( 2*lean1.w - 1 ) * 0.5) * vScale * vScale;
		}

		void SampleLEAN( float2 uv, out float2 Bout, out float3 Mout, in sampler2D LeanTexture1Sampler, in sampler2D LeanTexture2Sampler )
		{
			DecodeLEAN( tex2D( LeanTexture1Sampler, uv ), tex2D( LeanTexture2Sampler, uv ), Bout, Mout );
		}

		void SampleLEANGrad( float2 uv, float2 dx, float2 dy, out float2 Bout, out float3 Mout, in sampler2D LeanTexture1Sampler, in sampler2D LeanTexture2Sampler )
		{
			DecodeLEAN( tex2Dgrad( LeanTexture1Sampler, uv, dx, dy ), tex2Dgrad( LeanTexture2Sampler, uv, dx, dy ), Bout, Mout );
		}

		void SampleBlendLEAN( float t, float2 uv1, float2 uv2, out float2 Bout, out float3 Mout, in sampler2D Lean1, in sampler2D Lean2 )
		{
			float2 B1, B2;
			float3 M1, M2;
			SampleLEAN( uv1, B1, M1, Lean1, Lean2 );
			SampleLEAN( uv2, B2, M2, Lean1, Lean2 );
			BlendLEAN( t, B1, M1, B2, M2, Bout, Mout );
		}

		void SampleWater( float2 uv, float2 vUVMultipliers[4], float vTime, float2 vTimeMultipliers[4], out float2 B, out float3 M, out float3 normal, in sampler2D Lean1, in sampler2D Lean2 )
		{
			float2 B1;
			float2 B2;
			float3 M1;
			float3 M2;
			SampleBlendLEAN( 0.5f, uv * vUVMultipliers[0] + vTime * vTimeMultipliers[0], uv * vUVMultipliers[1] + vTime * vTimeMultipliers[1], B1, M1, Lean1, Lean2 );
			SampleBlendLEAN( 0.5f, uv * vUVMultipliers[2] + vTime * vTimeMultipliers[2], uv * vUVMultipliers[3] + vTime * vTimeMultipliers[3], B2, M2, Lean1, Lean2 );
			BlendLEAN( 0.5f, B1, M1, B2, M2, B, M );
			normal = float3( B.x, 1.0f, B.y );
			float vMultiplier = 1.0f / sqrt( normal.x * normal.x + normal.y * normal.y + normal.z * normal.z ); // because sometimes, normalize() crashes the compiler(and with sometimes, I mean always)
			normal *= vMultiplier;
		}

		void SampleWater( float2 uv, float vTime, out float2 B, out float3 M, out float3 normal, in sampler2D Lean1, in sampler2D Lean2 )
		{
			float2 vUVMultipliers[4];
			vUVMultipliers[0] = 1000.0f * float2( 0.9f, 1.0f );
			vUVMultipliers[1] = 700.0f * float2( 0.95f, 1.05f );
			vUVMultipliers[2] = 534.0f * float2( 1.05f, 0.95f );
			vUVMultipliers[3] = 300.0f * float2( 1.0f, 1.0f );
			float2 vTimeMultipliers[4];
			vTimeMultipliers[0] = float2( 1.0f, 0.1f );
			vTimeMultipliers[1] = float2( 0.1f, 2.0f );
			vTimeMultipliers[2] = float2( -0.2f, -2.0f );
			vTimeMultipliers[3] = float2( -1.0f, -0.1f );
			SampleWater( uv, vUVMultipliers, vTime * WATER_TIME_SCALE, vTimeMultipliers, B, M, normal, Lean1, Lean2 );
		}

		void SampleWater( float2 uv, float vTime, out float3 normal, in sampler2D Lean1, in sampler2D Lean2 )
		{
			float2 B;
			float3 M;
			SampleWater( uv, vTime, B, M, normal, Lean1, Lean2 );
		}

		void SampleWaterGrad( float2 uv, float2 dUVdx, float2 dUVdy, float2 vUVMultipliers[4], float vTime, float2 vTimeMultipliers[4], out float2 B, out float3 M, out float3 normal, in sampler2D Lean1, in sampler2D Lean2 ) // Gradient versions of SampleWater, for use inside per-pixel branches. Pass dUVdx = ddx( uv ), dUVdy = ddy( uv ), taken outside the branch. Each LEAN UV is uv * Multiplier + Offset, so its gradient is the uv gradient times the multiplier (same mips as tex2D).
		{
			float2 B1, B2, B3, B4, B12, B34;
			float3 M1, M2, M3, M4, M12, M34;
			SampleLEANGrad( uv * vUVMultipliers[0] + vTime * vTimeMultipliers[0], dUVdx * vUVMultipliers[0], dUVdy * vUVMultipliers[0], B1, M1, Lean1, Lean2 );
			SampleLEANGrad( uv * vUVMultipliers[1] + vTime * vTimeMultipliers[1], dUVdx * vUVMultipliers[1], dUVdy * vUVMultipliers[1], B2, M2, Lean1, Lean2 );
			SampleLEANGrad( uv * vUVMultipliers[2] + vTime * vTimeMultipliers[2], dUVdx * vUVMultipliers[2], dUVdy * vUVMultipliers[2], B3, M3, Lean1, Lean2 );
			SampleLEANGrad( uv * vUVMultipliers[3] + vTime * vTimeMultipliers[3], dUVdx * vUVMultipliers[3], dUVdy * vUVMultipliers[3], B4, M4, Lean1, Lean2 );
			BlendLEAN( 0.5f, B1, M1, B2, M2, B12, M12 );
			BlendLEAN( 0.5f, B3, M3, B4, M4, B34, M34 );
			BlendLEAN( 0.5f, B12, M12, B34, M34, B, M );
			normal = float3( B.x, 1.0f, B.y );
			float vMultiplier = 1.0f / sqrt( normal.x * normal.x + normal.y * normal.y + normal.z * normal.z ); // same manual normalize as SampleWater (normalize() has crashed a compiler here before)
			normal *= vMultiplier;
		}

		void SampleWaterGradBM( float2 uv, float2 dUVdx, float2 dUVdy, float vTime, out float2 B, out float3 M, out float3 normal, in sampler2D Lean1, in sampler2D Lean2 ) // Gradient version of SampleWater( uv, vTime, B, M, normal, ... )
		{
			float2 vUVMultipliers[4];
			vUVMultipliers[0] = 1000.0f * float2( 0.9f, 1.0f );
			vUVMultipliers[1] = 700.0f * float2( 0.95f, 1.05f );
			vUVMultipliers[2] = 534.0f * float2( 1.05f, 0.95f );
			vUVMultipliers[3] = 300.0f * float2( 1.0f, 1.0f );
			float2 vTimeMultipliers[4];
			vTimeMultipliers[0] = float2( 1.0f, 0.1f );
			vTimeMultipliers[1] = float2( 0.1f, 2.0f );
			vTimeMultipliers[2] = float2( -0.2f, -2.0f );
			vTimeMultipliers[3] = float2( -1.0f, -0.1f );
			SampleWaterGrad( uv, dUVdx, dUVdy, vUVMultipliers, vTime * WATER_TIME_SCALE, vTimeMultipliers, B, M, normal, Lean1, Lean2 );
		}

		void SampleWaterGrad( float2 uv, float2 dUVdx, float2 dUVdy, float vTime, out float3 normal, in sampler2D Lean1, in sampler2D Lean2 ) // Gradient version of SampleWater( uv, vTime, normal, ... )
		{
			float2 B;
			float3 M;
			SampleWaterGradBM( uv, dUVdx, dUVdy, vTime, B, M, normal, Lean1, Lean2 );
		}
	]]
}