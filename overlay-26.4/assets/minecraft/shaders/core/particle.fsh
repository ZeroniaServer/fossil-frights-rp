#version 330
#extension GL_ARB_separate_shader_objects : require

#include <minecraft:fog.glsl>
#include <minecraft:dynamictransforms.glsl>
#include <minecraft:oit.glsl>

// CUSTOM CODE
#include <minecraft:emissive_utils.glsl>
// END CUSTOM CODE

uniform sampler2D Sampler0;

layout(location = 0) in float sphericalVertexDistance;
layout(location = 1) in float cylindricalVertexDistance;
layout(location = 2) in vec2 texCoord0;
layout(location = 3) in vec4 vertexColor;

// CUSTOM CODE
#ifndef OIT_ALPHA_ONLY
layout(location = 4) in vec4 lightMapColor;
layout(location = 5) in vec4 maxLightMapColor;
#endif

// ShaderSelector
layout(location = 6) flat in int isMarker;
layout(location = 7) flat in ivec4 iColor;
layout(location = 8) flat in ivec2 markerPixel;

// END CUSTOM CODE

#ifndef OIT_ALPHA_ONLY
layout(location = 0) out vec4 fragColor;
#endif

vec4 calculateFinalColor(vec4 color) {
    color = apply_fog(color, sphericalVertexDistance, cylindricalVertexDistance, FogEnvironmentalStart, FogEnvironmentalEnd, FogRenderDistanceStart, FogRenderDistanceEnd, FogColor);

    #ifdef OIT_ACCUMULATE
    color = sampleColorForAccumulation(color);
    #endif

    return color;
}

void main() {
    // CUSTOM CODE
    float alpha = textureLod(Sampler0, texCoord0, 0.0).a * 255.0;

    // ShaderSelector
    if (isMarker == 1 && check_alpha(alpha, 1.0)) {
        // Output the marker color only at its exact target pixel.
        // The marker is written with alpha 1.0 so the engine's OIT pipeline treats it
        // as a fully opaque fragment (alpha > OIT_FULLY_OPAQUE_ALPHA) and composites it
        // straight into minecraft:main without fog/accumulation tinting. The data
        // pipeline (post_effect/end_of_frame.json) then reads it back out of main.
        if (ivec2(gl_FragCoord.xy) == markerPixel) {
            #ifdef OIT_ALPHA_ONLY
            executeAlphaOnlyPhase(gl_FragCoord.z, 1.0);
            #else
            #if defined(OIT_ACCUMULATE) && defined(RENDERPEARL_EXPLICIT_DEPTH_INVARIANCE)
            gl_FragDepth = gl_FragCoord.z;
            #endif
            fragColor = vec4(iColor.rgb, 255) / 255.0;
            #endif
        } else {
            discard;
        }
        return;
    }

    vec4 color = texture(Sampler0, texCoord0) * vertexColor * ColorModulator;
    
    // Discards color and boosts alpha on teleport pad particles
    if (check_alpha(alpha, 251.0)) {
        color = texture(Sampler0, texCoord0) * ColorModulator;
        if (color.a != 0) color.a = 1;
        color.a *= vertexColor.a + 0.4;
    }
    // Discards vertexColor (tint) on obsidian tear particles
    if (check_alpha(alpha, 250.0)) {
        color = texture(Sampler0, texCoord0) * ColorModulator;
        color.a = 1;
    }
    // Multiplies color for antigravity particles
    else if (check_alpha(alpha, 249.0)) {
        vec4 antiGravityColor = vec4(66/255., 29/255., 208/255., 1);
        #ifndef OIT_ALPHA_ONLY
        color = texture(Sampler0, texCoord0) * antiGravityColor * mix(lightMapColor, maxLightMapColor, 0.5) * ColorModulator;
        #endif
        color.a = 1;
    }
    // END CUSTOM CODE

    if (color.a < 0.1) {
        discard;
    }
    #ifdef OIT_ALPHA_ONLY
    executeAlphaOnlyPhase(gl_FragCoord.z, color.a);
    #else
    fragColor = calculateFinalColor(color);
    #endif
}