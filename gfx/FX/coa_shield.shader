PixelShader =
{
	Samplers =
	{
		BaseTexture =
		{
			Index = 0
			MagFilter = "Linear"
			MinFilter = "Linear"
			MipFilter = "None"
			AddressU = "Clamp"
			AddressV = "Clamp"
		}
		MaskTexture =
		{
			Index = 1
			MagFilter = "Point"
			MinFilter = "Point"
			MipFilter = "None"
			AddressU = "Clamp"
			AddressV = "Clamp"
		}
		EmblemTexture =
		{
			Index = 2
			MagFilter = "Linear"
			MinFilter = "Linear"
			MipFilter = "Linear"
			AddressU = "Clamp"
			AddressV = "Clamp"
		}
		SealMaskTexture =
		{
			Index = 3
			MagFilter = "Point"
			MinFilter = "Point"
			MipFilter = "None"
			AddressU = "Clamp"
			AddressV = "Clamp"
		}
	}
}

VertexStruct VS_INPUT
{
    float4 vPosition  : POSITION;
    float2 vTexCoord  : TEXCOORD0;
    float2 vMaskCoord  : TEXCOORD1;
};

VertexStruct VS_OUTPUT
{
    float4  vPosition : PDX_POSITION;
    float2  vTexCoord0 : TEXCOORD0;
    float2  vTexCoord1 : TEXCOORD1;
	float2  vTexCoord2 : TEXCOORD2;
};

VertexStruct VS_OUTPUT_FRAME
{
    float4  vPosition : PDX_POSITION;
    float2  vTexCoord0 : TEXCOORD0;
};

ConstantBuffer( 0, 0 )
{
	float4x4 WorldViewProjectionMatrix	; 
	float4	 FlagCoords					;
	float4	 EmblemTemplateCoords		;
	float4	 EmblemCoords				;
	float4	Color1						;
	float4	Color2						;
	float4	Color3						;
	float2	Over_Alpha					;
};

VertexShader =
{
	MainCode GeneralVertexShader
	[[
		VS_OUTPUT main(const VS_INPUT v )
		{
			VS_OUTPUT Out;
			Out.vPosition  = mul( WorldViewProjectionMatrix, v.vPosition );
			Out.vTexCoord1 = v.vMaskCoord;
			Out.vTexCoord0.x = v.vTexCoord.x / FlagCoords.x + FlagCoords.z;
			Out.vTexCoord0.y = v.vTexCoord.y / FlagCoords.y + FlagCoords.w;
			Out.vTexCoord2.x = (v.vTexCoord.x - EmblemTemplateCoords.x) / (EmblemTemplateCoords.z * EmblemCoords.y) + EmblemCoords.x / EmblemCoords.y;
			Out.vTexCoord2.y = (v.vTexCoord.y - EmblemTemplateCoords.y) / (EmblemTemplateCoords.w * EmblemCoords.w) + EmblemCoords.z / EmblemCoords.w ;
			return Out;
		}
	]]

	MainCode GeneralVertexShaderFrame
	[[
		VS_OUTPUT_FRAME main(const VS_INPUT v )
		{
			VS_OUTPUT_FRAME Out;
			Out.vPosition  = mul( WorldViewProjectionMatrix, v.vPosition );
			Out.vTexCoord0 = v.vTexCoord;
			return Out;
		}
	]]
}

PixelShader =
{
	MainCode GeneralPixelShader
	[[
		float4 main( VS_OUTPUT v ) : PDX_COLOR
		{
			// Blending is SRC_ALPHA / INV_SRC_ALPHA, so a pixel with final alpha 0 leaves the target unchanged. The mask is point sampled and usually zero around the shield, so test it first and skip the other fetches. Emblem derivatives are taken before the discard (tex2Dgrad = same mip as tex2D).
			float vAlpha = tex2D( MaskTexture, v.vTexCoord1.xy ).r * Over_Alpha.y;
			float2 vEmbDX = ddx( v.vTexCoord2.xy );
			float2 vEmbDY = ddy( v.vTexCoord2.xy );
			clip( vAlpha <= 0.0f ? -1.0f : 1.0f );
			float4 OutColor = tex2D( BaseTexture, v.vTexCoord0.xy );
			float4 EmblemColor = tex2Dgrad( EmblemTexture, v.vTexCoord2.xy, vEmbDX, vEmbDY );
			OutColor = lerp( OutColor, EmblemColor, EmblemColor.a );
			OutColor.a = vAlpha;
			return OutColor;
		}
	]]

	MainCode GeneralPixelShaderColor
	[[
		float4 main( VS_OUTPUT v ) : PDX_COLOR
		{
			float2 vEmb = v.vTexCoord2.xy;
			vEmb.x = clamp(v.vTexCoord2.x, EmblemCoords.x / EmblemCoords.y, (EmblemCoords.x + 1) / EmblemCoords.y );
			// Blending is SRC_ALPHA / INV_SRC_ALPHA, so a pixel with final alpha 0 leaves the target unchanged. The mask is point sampled and usually zero around the shield, so test it first and skip the other fetches. Emblem derivatives are taken before the discard (tex2Dgrad = same mip as tex2D).
			float vAlpha = tex2D( MaskTexture, v.vTexCoord1.xy ).r * Over_Alpha.y;
			float2 vEmbDX = ddx( vEmb );
			float2 vEmbDY = ddy( vEmb );
			clip( vAlpha <= 0.0f ? -1.0f : 1.0f );
			float4 OutColor = tex2D( BaseTexture, v.vTexCoord0.xy );
			float4 EmblemColor = tex2Dgrad( EmblemTexture, vEmb, vEmbDX, vEmbDY );
			OutColor = OutColor.r * Color1 + OutColor.g * Color2 + OutColor.b * Color3;
			OutColor = lerp( OutColor, EmblemColor, EmblemColor.a );
			OutColor.a = vAlpha;
			OutColor += Over_Alpha.x * float4( 0.1, 0.1, 0.1, 0.0 );
			return OutColor;
		}
	]]

	MainCode GeneralPixelShaderColorSeal
	[[
		float4 main( VS_OUTPUT v ) : PDX_COLOR
		{
			float2 vEmb = v.vTexCoord2.xy;
			vEmb.x = clamp(v.vTexCoord2.x, EmblemCoords.x / EmblemCoords.y, (EmblemCoords.x + 1) / EmblemCoords.y );
			// Blending is SRC_ALPHA / INV_SRC_ALPHA, so a pixel with final alpha 0 leaves the target unchanged. The mask is point sampled and usually zero around the shield, so test it first and skip the other fetches. Emblem derivatives are taken before the discard (tex2Dgrad = same mip as tex2D).
			float vAlpha = tex2D( MaskTexture, v.vTexCoord1.xy ).r * Over_Alpha.y * tex2D( SealMaskTexture, v.vTexCoord1.xy ).a;
			float2 vEmbDX = ddx( vEmb );
			float2 vEmbDY = ddy( vEmb );
			clip( vAlpha <= 0.0f ? -1.0f : 1.0f );
			float4 OutColor = tex2D( BaseTexture, v.vTexCoord0.xy );
			float4 EmblemColor = tex2Dgrad( EmblemTexture, vEmb, vEmbDX, vEmbDY );
			OutColor = OutColor.r * Color1 + OutColor.g * Color2 + OutColor.b * Color3;
			OutColor = lerp( OutColor, EmblemColor, EmblemColor.a );
			OutColor -= tex2D( BaseTexture, v.vTexCoord0.xy-0.0009)*2.7f;
			OutColor += tex2D( BaseTexture, v.vTexCoord0.xy+0.0009)*2.7f;
			float vC = ( ( OutColor.r*0.212671+OutColor.g*0.715160+OutColor.b*0.072169)/3.0f );
			OutColor.rgb = float3(vC, vC, vC);
			OutColor.rgb *= float3( 3.0f, 1.0f, 1.0f );
			OutColor.a = vAlpha;
			OutColor += Over_Alpha.x * float4( 0.1, 0.1, 0.1, 0.0 );
			return OutColor;
		}
	]]

	MainCode GeneralPixelShaderFrame
	[[
		float4 main( VS_OUTPUT_FRAME v ) : PDX_COLOR
		{
			float4 OutColor = tex2D( BaseTexture, v.vTexCoord0.xy );
			OutColor.a *= Over_Alpha.y;
			OutColor += Over_Alpha.x * float4( 0.1, 0.1, 0.1, 0.0 );
			return OutColor;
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

Effect Standard
{
	VertexShader = "GeneralVertexShader"
	PixelShader = "GeneralPixelShader"
}

Effect Color
{
	VertexShader = "GeneralVertexShader"
	PixelShader = "GeneralPixelShaderColor"
}

Effect Seal
{
	VertexShader = "GeneralVertexShader"
	PixelShader = "GeneralPixelShaderColorSeal"
}

Effect Frame
{
	VertexShader = "GeneralVertexShaderFrame"
	PixelShader = "GeneralPixelShaderFrame"
}