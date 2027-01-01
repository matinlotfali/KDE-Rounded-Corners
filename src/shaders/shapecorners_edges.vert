#version 140

in vec4 position;
in vec4 texcoord;
out vec2 texcoord0;
#if defined(TRAIT_ROUNDED_CORNERS) && TRAIT_ROUNDED_CORNERS
out vec2 position0;
#endif
flat out int transparentEdges;

uniform mat4 modelViewProjectionMatrix;
uniform sampler2D sampler;
uniform vec2 windowTopLeft;
uniform vec2 windowSize;
uniform bool skipTransparentEdges;
uniform bool usesNativeShadows;

bool allEdgesTransparent()
{
    ivec2 size = ivec2(round(windowSize));
    ivec2 first = ivec2(round(windowTopLeft));
    ivec2 extent = textureSize(sampler, 0);
    if ((position.y <= 0.0) != (texcoord.y < 0.5)) {
        first.y = extent.y - first.y - size.y;
    }
    ivec2 last = first + size - 1;
    if (any(lessThan(size, ivec2(3))) || any(lessThan(first, ivec2(0))) || any(greaterThanEqual(last, extent))) {
        return false;
    }

    ivec2 mid = first + size / 2;
    const float transparentAlphaLimit = 5.0 / 255.0;
    return texelFetch(sampler, ivec2(mid.x, first.y), 0).a < transparentAlphaLimit &&
           texelFetch(sampler, ivec2(mid.x, last.y), 0).a < transparentAlphaLimit &&
           texelFetch(sampler, ivec2(first.x, mid.y), 0).a < transparentAlphaLimit &&
           texelFetch(sampler, ivec2(last.x, mid.y), 0).a < transparentAlphaLimit;
}

void main()
{
    texcoord0 = texcoord.st;
#if defined(TRAIT_ROUNDED_CORNERS) && TRAIT_ROUNDED_CORNERS
    position0 = position.xy;
#endif
    transparentEdges = int(skipTransparentEdges && !usesNativeShadows && allEdgesTransparent());
    gl_Position = modelViewProjectionMatrix * position;
}
