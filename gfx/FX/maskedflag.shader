PixelShader =
{
	Samplers =
	{
		BaseTexture =
		{
			Index = 0
			MagFilter = "Point"
			MinFilter = "Linear"
			MipFilter = "Linear"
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
	}
}

VertexStruct VS_INPUT
{
    float3 vPosition  : POSITION;
    float2 vTexCoord  : TEXCOORD0;
};

VertexStruct VS_OUTPUT
{
    float4  vPosition : PDX_POSITION;
    float4  vTexCoord : TEXCOORD0;
};

ConstantBuffer( 0, 0 )
{
	float4x4 WorldViewProjectionMatrix; 
	float4	 FlagCoords; // xy = offset on texture, zw = size on the texture
};

VertexShader =
{
	MainCode VertexShader
	[[
		VS_OUTPUT main(const VS_INPUT v )
		{
			VS_OUTPUT Out;
			Out.vPosition  = mul( WorldViewProjectionMatrix, float4( v.vPosition.xyz, 1 ) );
			Out.vTexCoord.zw = v.vTexCoord.xy;
			Out.vTexCoord.xy = FlagCoords.xy;
			Out.vTexCoord.xy += v.vTexCoord.xy * FlagCoords.zw;
			return Out;
		}
	]]
}

PixelShader =
{
	MainCode PixelShader
	[[
		float4 main( VS_OUTPUT v ) : PDX_COLOR
		{
			// Blending is SRC_ALPHA / INV_SRC_ALPHA, so alpha 0 leaves the target unchanged: read the (point sampled) mask first and skip the base texture where it is 0. Derivatives are taken before the discard (tex2Dgrad = same mip as tex2D).
			float4 MaskColor = tex2D( MaskTexture, v.vTexCoord.zw );
			float2 vBaseDX = ddx( v.vTexCoord.xy );
			float2 vBaseDY = ddy( v.vTexCoord.xy );
			clip( MaskColor.a <= 0.0f ? -1.0f : 1.0f );
			float4 OutColor = tex2Dgrad( BaseTexture, v.vTexCoord.xy, vBaseDX, vBaseDY );
			OutColor.a = MaskColor.a;
			return OutColor;
		}
	]]

	MainCode PixelShaderOver
	[[
		float4 main( VS_OUTPUT v ) : PDX_COLOR
		{
			// Blending is SRC_ALPHA / INV_SRC_ALPHA, so alpha 0 leaves the target unchanged: read the (point sampled) mask first and skip the base texture where it is 0. Derivatives are taken before the discard (tex2Dgrad = same mip as tex2D).
			float4 MaskColor = tex2D( MaskTexture, v.vTexCoord.zw );
			float2 vBaseDX = ddx( v.vTexCoord.xy );
			float2 vBaseDY = ddy( v.vTexCoord.xy );
			clip( MaskColor.a <= 0.0f ? -1.0f : 1.0f );
			float4 OutColor = tex2Dgrad( BaseTexture, v.vTexCoord.xy, vBaseDX, vBaseDY );
			OutColor.a = MaskColor.a;
			OutColor.rgb += float3(0.1, 0.1, 0.1);
			return OutColor;
		}
	]]

	MainCode PixelShaderDown
	[[
		float4 main( VS_OUTPUT v ) : PDX_COLOR
		{
			// Blending is SRC_ALPHA / INV_SRC_ALPHA, so alpha 0 leaves the target unchanged: read the (point sampled) mask first and skip the base texture where it is 0. Derivatives are taken before the discard (tex2Dgrad = same mip as tex2D).
			float4 MaskColor = tex2D( MaskTexture, v.vTexCoord.zw );
			float2 vBaseDX = ddx( v.vTexCoord.xy );
			float2 vBaseDY = ddy( v.vTexCoord.xy );
			clip( MaskColor.a <= 0.0f ? -1.0f : 1.0f );
			float4 OutColor = tex2Dgrad( BaseTexture, v.vTexCoord.xy, vBaseDX, vBaseDY );
			OutColor.a = MaskColor.a;
			OutColor.rgb -= float3(0.1, 0.1, 0.1);
			return OutColor;
		}
	]]

	MainCode PixelShaderDisable
	[[
		float4 main( VS_OUTPUT v ) : PDX_COLOR
		{
			// Blending is SRC_ALPHA / INV_SRC_ALPHA, so alpha 0 leaves the target unchanged: read the (point sampled) mask first and skip the base texture where it is 0. Derivatives are taken before the discard (tex2Dgrad = same mip as tex2D).
			float4 MaskColor = tex2D( MaskTexture, v.vTexCoord.zw );
			float2 vBaseDX = ddx( v.vTexCoord.xy );
			float2 vBaseDY = ddy( v.vTexCoord.xy );
			clip( MaskColor.a <= 0.0f ? -1.0f : 1.0f );
			float4 OutColor = tex2Dgrad( BaseTexture, v.vTexCoord.xy, vBaseDX, vBaseDY );
			OutColor.a = MaskColor.a;
			float Grey = dot( OutColor.rgb, float3( 0.212671f, 0.715160f, 0.072169f ) ); 
		    OutColor.rgb = float3(Grey, Grey, Grey);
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

Effect Up
{
	VertexShader = "VertexShader"
	PixelShader = "PixelShader"
}

Effect Down
{
	VertexShader = "VertexShader"
	PixelShader = "PixelShaderDown"
}

Effect Disable
{
	VertexShader = "VertexShader"
	PixelShader = "PixelShaderDisable"
}

Effect Over
{
	VertexShader = "VertexShader"
	PixelShader = "PixelShaderOver"
}