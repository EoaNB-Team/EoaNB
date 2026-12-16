Includes = {
	"constants.fxh"
	"standardfuncsgfx.fxh"
}

PixelShader =
{
	Samplers =
	{
		DiffuseTexture =
		{
			Index = 0
			MagFilter = "Linear"
			MinFilter = "Linear"
			MipFilter = "Linear" 
			AddressU = "Clamp"
			AddressV = "Clamp"
		}
		NormalMap =
		{
			Index = 1
			MagFilter = "Linear"
			MinFilter = "Linear"
			MipFilter = "Linear"
			AddressU = "Clamp"
			AddressV = "Clamp"
		}
		SpecularMap =
		{
			Index = 2
			MagFilter = "Linear"
			MinFilter = "Linear"
			MipFilter = "Linear"
			AddressU = "Clamp"
			AddressV = "Clamp"
		}
	}
}

VertexStruct VS_INPUT
{
    float3 vPosition	: POSITION;
	float2 vTexCoord	: TEXCOORD0;
	float3 vTangent		: TEXCOORD1;
};
 
VertexStruct VS_OUTPUT
{
    float4 vPosition		: PDX_POSITION;
    float2 vTexCoord		: TEXCOORD0;
	float3 vTangent			: TEXCOORD3;
	float3 vBitangent		: TEXCOORD4;
};

ConstantBuffer( 1, 32 )
{
	float4x4 ViewProj;
	float3 vProgress_MoveArmy;
	float4 vDesaturationLengths; 
	float fOffsetX;
};

VertexShader =
{
	MainCode VertexShader
	[[ 
		VS_OUTPUT main(const VS_INPUT v )
		{
		 	VS_OUTPUT Out;
			float4 pos = float4( v.vPosition, 1.0f );
			pos.y -= 0.1f;//2.0f;
			pos.x += fOffsetX;
		   	Out.vPosition  = mul( ViewProj, pos );	
			Out.vTexCoord = v.vTexCoord;
			Out.vTangent = v.vTangent; 
			Out.vBitangent = normalize( cross( Out.vTangent, float3( 0, 1.0f, 0 ) ) );
			return Out;
		}
	]]
}

PixelShader =
{
	MainCode PixelShader
	[[

		float3 CalculateLighting( float3 prepos, float4 vScreenCoord, float3 vNormal, float4 vColor )
		{
			float3 diffuseLight = vec3(0.0); // Using the general lighting system makes the arrows looks terrible, especially at night. Let's use much simplified lighting against some static light.
			float3 vLightSourceDirection = normalize( float3( 0.4, -1, -0.55 ) );
			float NdotL = dot( vNormal, -vLightSourceDirection );
			NdotL = clamp( NdotL + 0.55f, 0.0f, 1.0f );
			diffuseLight = lerp( vColor.xyz, vec3( 1 ), 1.0f - NdotL );
			return diffuseLight;
		}

		float4 main( VS_OUTPUT v ) : PDX_COLOR
		{
			float2 vTexDX = ddx( v.vTexCoord ); // Screen-space derivatives of everything that feeds the texture coordinates, taken before the clips and the branches below so tex2Dgrad reproduces the mip selection that the old tex2D calls had.
			float2 vTexDY = ddy( v.vTexCoord );
			clip( vProgress_MoveArmy.x - v.vTexCoord.y );
			clip( v.vTexCoord.y - vProgress_MoveArmy.z );
			float vPassed = v.vTexCoord.y < vProgress_MoveArmy.y ? 1.0f : 0.0f;
			float vArrowPart = 12.0f;
			float vArrowDiff = v.vTexCoord.y - ( vProgress_MoveArmy.x - vArrowPart );
			float vArrow = saturate( vArrowDiff * 10000.0f );
			float BODY = 0.125f;
			float ARROW = 1.0f - BODY;
			float vBodyV = frac( v.vTexCoord.y * 0.00001f ) * BODY;
			float vArrowV = BODY + ( vArrowDiff / vArrowPart ) * ARROW;
			// The texture is two rows: not passed (v = x * 0.5) and passed (v = 0.5 + x * 0.5). vPassed is exactly 0 or 1, so only one row is ever needed. vArrow is also 0 or 1 except in a band 0.0001 units wide, so only body or arrow is needed too. That is 2 fetches (diffuse + normal) instead of 12 per pixel.
			float vRow = v.vTexCoord.x * 0.5f + vPassed * 0.5f;
			float2 vBodyUV = float2( vBodyV, vRow );
			float2 vArrowUV = float2( vArrowV, vRow );
			float2 vBodyDX = float2( ddx( vBodyV ), vTexDX.x * 0.5f ); // Gradients of the smooth quantities (not of vRow, which jumps where vPassed flips)
			float2 vBodyDY = float2( ddy( vBodyV ), vTexDY.x * 0.5f );
			float2 vArrowDX = float2( ddx( vArrowV ), vTexDX.x * 0.5f );
			float2 vArrowDY = float2( ddy( vArrowV ), vTexDY.x * 0.5f );
			float4 OutColor;
			float3 vNormal;
			if ( vArrow <= 0.0f )
			{
				OutColor = tex2Dgrad( DiffuseTexture, vBodyUV, vBodyDX, vBodyDY );
				vNormal = normalize( tex2Dgrad( NormalMap, vBodyUV, vBodyDX, vBodyDY ).rbg - 0.5f );
			}
			else if ( vArrow >= 1.0f )
			{
				OutColor = tex2Dgrad( DiffuseTexture, vArrowUV, vArrowDX, vArrowDY );
				vNormal = normalize( tex2Dgrad( NormalMap, vArrowUV, vArrowDX, vArrowDY ).rbg - 0.5f );
			}
			else
			{
				float4 OutColorBody = tex2Dgrad( DiffuseTexture, vBodyUV, vBodyDX, vBodyDY ); // The thin transition band: blend both, as before
				float4 OutColorArrow = tex2Dgrad( DiffuseTexture, vArrowUV, vArrowDX, vArrowDY );
				OutColor = lerp( OutColorBody, OutColorArrow, vArrow );
				float3 NormalBody = normalize( tex2Dgrad( NormalMap, vBodyUV, vBodyDX, vBodyDY ).rbg - 0.5f );
				float3 NormalArrow = normalize( tex2Dgrad( NormalMap, vArrowUV, vArrowDX, vArrowDY ).rbg - 0.5f );
				vNormal = lerp( NormalBody, NormalArrow, vArrow );
			}
			vNormal = normalize( vNormal ); //Calculate normal
			float3x3 TBN = Create3x3( v.vTangent, v.vBitangent, float3( 0, 1, 0 ) );
			vNormal = normalize( mul( TBN, vNormal ) );
			OutColor.rgb = CalculateLighting( float3( 0, 0, 0 ), float4( 0,0,0,0 ), vNormal, OutColor ); //Lightning
			float vFadeLength = vProgress_MoveArmy.z + 0.5f;
			float vAlpha = v.vTexCoord.y - vFadeLength;
			vAlpha = vAlpha * saturate( 1.0f - ( vAlpha/-vFadeLength ) );
			vAlpha = OutColor.a * saturate( vAlpha ) * 0.75f; 
			return float4( ToLinear(OutColor.rgb), vAlpha );
		}
	]]
}

BlendState BlendState
{
	BlendEnable = yes
	AlphaTest = no
	SourceBlend = "SRC_ALPHA"
	DestBlend = "INV_SRC_ALPHA"
}

DepthStencilState NoDepthStencilState
{
	DepthEnable = no
	StencilEnable = no
}

Effect ArrowEffect
{
	VertexShader = "VertexShader"
	PixelShader = "PixelShader"
	DepthStencilState = "NoDepthStencilState"
}