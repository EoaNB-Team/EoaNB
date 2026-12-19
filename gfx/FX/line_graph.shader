PixelShader =
{
	Samplers =
	{
		TextureOne =
		{
		    Index = 0
		    MagFilter = "Linear"
		    MinFilter = "Linear"
		    MipFilter = "Linear"
		    AddressU = "Clamp"
		    AddressV = "Clamp"
		}
		TextureTwo =
		{
		    Index = 1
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
    float4 vPosition  : POSITION;
    float2 vTexCoord  : TEXCOORD0;
};

VertexStruct VS_OUTPUT
{
    float4  vPosition : PDX_POSITION;
    float2  vTexCoord0 : TEXCOORD0;
};

ConstantBuffer( 0, 0 )
{
	float4x4 WorldViewProjectionMatrix; 
	float4 vFirstColor;
	float4 vSecondColor;
	float CurrentState;
};

VertexShader =
{
	MainCode VertexShader
	[[
		VS_OUTPUT main(const VS_INPUT v )
		{
			VS_OUTPUT Out;
		   	Out.vPosition  = mul( WorldViewProjectionMatrix, v.vPosition );
			Out.vTexCoord0  = v.vTexCoord;
			return Out;
		}
	]]
}

PixelShader =
{
	MainCode PixelColor
	[[
		float4 main( VS_OUTPUT v ) : PDX_COLOR
		{
			if( v.vTexCoord0.x <= CurrentState / 2.f )
				return vFirstColor;
			else
				return vSecondColor;
		}
	]]

	MainCode PixelTexture
	[[
		
		float4 main( VS_OUTPUT v ) : PDX_COLOR
		{
			float2 vUVdx = ddx( v.vTexCoord0.xy ); // Derivatives for the line texture, which is now only fetched near the line (tex2Dgrad = same mip as tex2D)
			float2 vUVdy = ddy( v.vTexCoord0.xy );
			float4 bgColor   = tex2D( TextureTwo, v.vTexCoord0.xy );
			float y1 = 0.5f / 20.f;
			float y2 = CurrentState / 20.f;
			float slope = y2 - y1;
			float yPos  = v.vTexCoord0.y / 20.f;
			float denom = rsqrt( slope * slope + 1.f ); // Cache the shared denominator — currently recomputed identically 4 times
			float xPos  = v.vTexCoord0.x - 0.04f;
			float xPos2 = v.vTexCoord0.x;
			float xPos3 = v.vTexCoord0.x + 0.04f;
			float xPos4 = v.vTexCoord0.x + 0.08f;
			float dist  = abs( slope * xPos  - yPos + y1 ) * denom;
			float dist2 = abs( slope * xPos2 - yPos + y1 ) * denom;
			float dist3 = abs( slope * xPos3 - yPos + y1 ) * denom;
			float dist4 = abs( slope * xPos4 - yPos + y1 ) * denom;
			float minDist = min( min( dist, dist2 ), min( dist3, dist4 ) );
			float lineAlpha = 1.0f - smoothstep( 0.0002f, 0.0005f, minDist ); // Soft anti-aliased edge instead of hard cutoff
			if ( lineAlpha <= 0.0f ) // Away from the line lineAlpha is exactly 0 and lerp( bg, line, 0 ) is bg, so the line texture isn't needed
			{
				return bgColor;
			}
			float4 lineColor = tex2Dgrad( TextureOne, v.vTexCoord0.xy, vUVdx, vUVdy );
			return lerp( bgColor, lineColor, lineAlpha );
		}
	]]
}

BlendState BlendState
{
	BlendEnable = yes
	SourceBlend = "SRC_ALPHA"
	DestBlend = "INV_SRC_ALPHA"
}

Effect Color
{
	VertexShader = "VertexShader"
	PixelShader = "PixelColor"
}

Effect Texture
{
	VertexShader = "VertexShader"
	PixelShader = "PixelTexture"
}