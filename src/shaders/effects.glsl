/*
 *  Animated border effects: pulse, flame, rainbow, chase, aurora, electric and neon.
 *
 *  The effect is drawn as a separate layer over the result of `shape_window()`:
 *    - a crisp band of `effectThickness` pixels just inside the window edge, and
 *    - a glow that fades out over `effectGlowSize` pixels outside the window edge.
 *  The outside part can only be as large as the window's shadow area, because that is the
 *  only region outside the frame that KWin hands to this shader.
 *
 *  Effects that travel around the window (rainbow, chase, aurora, electric, neon) are driven by the
 *  distance walked along the border, not by an angle around the window center. This keeps their speed
 *  and size even on wide windows, where an angle-based mapping would stretch them along the long edges.
 *
 *  Only GLSL features that exist in both the 1.10 and 1.40 variants of the shader are used.
 */

uniform int   effectType;      // 0 = none, 1 = pulse, 2 = flame, 3 = rainbow, 4 = chase, 5 = aurora, 6 = electric, 7 = neon.
uniform float effectTime;      // Animation clock in seconds, already multiplied by the speed setting and wrapped to 1 hour.
uniform float effectIntensity; // Overall opacity of the effect from 0.0 to 1.0, including the focus fade.
uniform float effectGlowSize;  // How far the glow reaches outside the window, in pixels.
uniform float effectThickness; // The thickness of the crisp border band inside the window edge, in pixels.
uniform vec4  effectColor1;    // Primary effect color. Its alpha multiplies the effect's opacity.
uniform vec4  effectColor2;    // Secondary effect color (the "hot" color of flames).

const float EFFECT_TAU     = 6.28318530718;
const float EFFECT_HALF_PI = 1.57079632679;

/*
 *  \brief Pseudo-random value from a 2D point. Unlike the usual `fract(p * big)` hashes, the point is scaled
 *         down first, so the result stays well distributed when the animation clock reaches large values.
 *  \return A value from 0.0 to 1.0.
 */
float effect_hash(vec2 p)
{
    vec3 q = fract(vec3(p.x * 0.1183, p.y * 0.1097, p.x * 0.1231));
    q += dot(q, q.yzx + vec3(33.33));
    return fract((q.x + q.y) * q.z);
}

float effect_noise(vec2 p)
{
    vec2 i = floor(p);
    vec2 f = fract(p);
    f      = f * f * (3.0 - 2.0 * f);

    float a = effect_hash(i);
    float b = effect_hash(i + vec2(1.0, 0.0));
    float c = effect_hash(i + vec2(0.0, 1.0));
    float d = effect_hash(i + vec2(1.0, 1.0));
    return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float effect_fbm(vec2 p)
{
    float value     = 0.0;
    float amplitude = 0.5;
    for (int i = 0; i < 4; ++i) {
        value += amplitude * effect_noise(p);
        p = p * 2.03 + vec2(17.0, 9.0);
        amplitude *= 0.5;
    }
    return value;
}

vec3 effect_hue(float h)
{
    vec3 k = abs(fract(vec3(h) + vec3(1.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0);
    return clamp(k - 1.0, 0.0, 1.0);
}

/*
 *  \brief Signed distance from a point in a corner to the window edge, using the same curve as the window.
 *  \param delta: The offset from the corner's center of roundness, with both components positive.
 *  \param r: The corner radius in pixels.
 *  \return Negative inside the window, positive outside, zero on the edge.
 */
float effect_corner_distance(vec2 delta, float r)
{
    if (!useSquircleShape) {
        return length(delta) - r;
    }
    // Same renormalized superellipse as `shape_distance()`, so the effect hugs squircle corners.
    float dist = squircle_distance(delta, vec2(0.0));
    float grad = squircle_gradient(delta, vec2(0.0));
    return (dist - r) / max(grad, 1e-4);
}

/*
 *  \brief Signed distance from a point to the window's rounded rectangle.
 *  \param p: The point, relative to the window center.
 *  \param halfSize: Half of the window size.
 *  \param r: The corner radius in pixels.
 *  \param normal: Receives the outward direction at the closest edge point.
 *  \return Negative inside the window, positive outside, zero on the edge.
 */
float effect_distance(vec2 p, vec2 halfSize, float r, out vec2 normal)
{
    r      = min(r, min(halfSize.x, halfSize.y));
    vec2 q = abs(p) - (halfSize - vec2(r));
    if (q.x > 0.0 && q.y > 0.0) {
        normal = sign(p) * normalize(q);
        return effect_corner_distance(q, r);
    }
    if (q.x > q.y) {
        normal = vec2(sign(p.x), 0.0);
    } else {
        normal = vec2(0.0, sign(p.y));
    }
    return max(q.x, q.y) - r;
}

/*
 *  \brief How far along the window border the point is, measured clockwise from the middle of the top edge.
 *  \param p: The point, relative to the window center.
 *  \param halfSize: Half of the window size.
 *  \param r: The corner radius in pixels.
 *  \param total: Receives the length of the whole border in pixels.
 *  \return 0.0 at the middle of the top edge, growing to 1.0 after one full lap.
 */
float effect_perimeter(vec2 p, vec2 halfSize, float r, out float total)
{
    r          = min(max(r, 1.0), min(halfSize.x, halfSize.y));
    vec2  keep = halfSize - vec2(r);    // Half of the straight part of each side.
    float arc  = EFFECT_HALF_PI * r;    // The length of one corner.

    // Where each part of the border starts, going clockwise from the top middle.
    float topRightCorner    = keep.x;
    float rightSide         = topRightCorner + arc;
    float bottomRightCorner = rightSide + 2.0 * keep.y;
    float bottomSide        = bottomRightCorner + arc;
    float bottomLeftCorner  = bottomSide + 2.0 * keep.x;
    float leftSide          = bottomLeftCorner + arc;
    float topLeftCorner     = leftSide + 2.0 * keep.y;
    total                   = topLeftCorner + arc + keep.x;

    vec2  q = abs(p) - keep;
    float s;
    if (q.x > 0.0 && q.y > 0.0) {
        // In a corner: psi runs from 0 at the vertical axis of the corner circle to a quarter turn at the horizontal one.
        float psi = atan(q.x, q.y);
        if (p.y < 0.0) {
            s = (p.x > 0.0) ? topRightCorner + r * psi : topLeftCorner + r * (EFFECT_HALF_PI - psi);
        } else {
            s = (p.x > 0.0) ? bottomRightCorner + r * (EFFECT_HALF_PI - psi) : bottomLeftCorner + r * psi;
        }
    } else if (q.x > q.y) {
        // On the right side the border runs down, on the left side it runs up.
        s = (p.x > 0.0) ? rightSide + clamp(p.y + keep.y, 0.0, 2.0 * keep.y)
                        : leftSide + clamp(keep.y - p.y, 0.0, 2.0 * keep.y);
    } else if (p.y > 0.0) {
        s = bottomSide + clamp(keep.x - p.x, 0.0, 2.0 * keep.x);
    } else {
        s = (p.x >= 0.0) ? clamp(p.x, 0.0, keep.x) : total + clamp(p.x, -keep.x, 0.0);
    }
    return s / total;
}

/*
 *  \brief Draws the selected animated effect over an already shaped window pixel.
 *  \param coord0: The XY pixel being shaded, in window-frame pixels (see tex_to_pixel).
 *  \param base: The premultiplied RGBA of the pixel after corners, outlines and shadows were applied.
 *  \return The premultiplied RGBA of the pixel with the effect composited over it.
 */
vec4 apply_effect(vec2 coord0, vec4 base)
{
    if (effectType == 0 || effectIntensity <= 0.0) {
        return base;
    }

    vec2  halfSize = windowSize * 0.5;
    vec2  p        = coord0 - halfSize;
    float r        = max(radius, 0.0);
    vec2  normal;
    float d = effect_distance(p, halfSize, r, normal);

    // Only pixels near the border can be touched by the effect. Leaving early keeps the noise based
    // effects away from the window interior, which is by far the largest part of the texture.
    float reach = (effectType == 2) ? effectGlowSize * 1.5 : effectGlowSize; // Flames lick out further than the glow.
    if (d > reach + 1.0 || d < -(effectThickness + 1.5)) {
        return base;
    }

    float t = effectTime;

    // Crisp band just inside the window edge, antialiased on both sides.
    float bandCoverage = 0.0;
    if (effectThickness > 0.0) {
        bandCoverage = clamp(0.5 - d, 0.0, 1.0) * clamp(d + effectThickness + 0.5, 0.0, 1.0);
    }

    // Soft glow outside the window edge.
    float outsideDist = max(d, 0.0);
    float outsideMask = clamp(d + 0.5, 0.0, 1.0);
    float glowShape   = 0.0;
    if (effectGlowSize > 0.0) {
        float f   = clamp(1.0 - outsideDist / effectGlowSize, 0.0, 1.0);
        glowShape = f * f * outsideMask;
    }

    // Fade the glow out before the edge of the texture so a big glow is not cut off sharply.
    vec2  bottomRight = windowExpandedSize - windowSize - windowTopLeft;
    float room        = min(min(coord0.x + windowTopLeft.x, windowSize.x + bottomRight.x - coord0.x),
                            min(coord0.y + windowTopLeft.y, windowSize.y + bottomRight.y - coord0.y));
    float edgeFade    = clamp(room / max(effectGlowSize * 0.25, 4.0), 0.0, 1.0);

    // How far along the border this pixel is. Only the effects that travel around the window need it.
    float perimeter = 0.0;
    float total     = 1.0;
    if (effectType >= 3) {
        perimeter = effect_perimeter(p, halfSize, r, total);
    }

    vec3  bandColor = effectColor1.rgb;
    vec3  glowColor = effectColor1.rgb;
    float bandAlpha = 0.0; // How opaque the border band is, before the band's coverage.
    float glowAlpha = 0.0; // How opaque the glow is, before the glow's edge fade.

    if (effectType == 1) {
        // Pulse: the whole border breathes between the two colors.
        float k   = 0.5 + 0.5 * sin(t * EFFECT_TAU * 0.5);
        bandColor = mix(effectColor1.rgb, effectColor2.rgb, k);
        glowColor = bandColor;
        bandAlpha = (0.55 + 0.45 * k) * bandCoverage;
        glowAlpha = (0.2 + 0.8 * k) * glowShape;
    } else if (effectType == 2) {
        // Flame: noise scrolls upward and licks further out of the top edge than the sides or bottom.
        float up     = -normal.y; // 1 at the top edge, -1 at the bottom edge, since y grows downward.
        float tReach = effectGlowSize * mix(0.2, 1.0, smoothstep(-1.0, 1.0, up));
        float n      = effect_fbm(vec2(coord0.x * 0.06, coord0.y * 0.03 + t * 1.4));
        float tongue = max(tReach * (0.3 + 1.1 * n), 1.0);
        float f      = clamp(1.0 - outsideDist / tongue, 0.0, 1.0);
        f            = f * f * (3.0 - 2.0 * f) * outsideMask;
        bandColor    = mix(effectColor1.rgb, effectColor2.rgb, f * f); // Only the base of a flame is hot.
        glowColor    = bandColor;
        bandAlpha    = (0.75 + 0.25 * n) * bandCoverage;
        glowAlpha    = pow(f, 1.3);
    } else if (effectType == 3) {
        // Rainbow: one hue wheel wraps once around the border and rotates over time.
        bandColor = effect_hue(perimeter + t * 0.15);
        glowColor = bandColor;
        bandAlpha = 0.9 * bandCoverage;
        glowAlpha = 0.65 * glowShape;
    } else if (effectType == 4) {
        // Chase: a comet of light travels clockwise around the border.
        float head  = fract(t * 0.2);
        float lead  = 0.04; // The head fades in over this much of the border so it does not end in a hard edge.
        float ahead = fract(head + lead - perimeter);
        float delta = max(ahead - lead, 0.0); // How far this pixel is behind the head, from 0.0 to 1.0.
        float comet = exp(-delta * 7.0) * smoothstep(0.0, lead, ahead);
        bandColor   = mix(effectColor2.rgb, effectColor1.rgb, clamp(delta * 3.0, 0.0, 1.0));
        glowColor   = bandColor;
        bandAlpha   = (0.12 + 0.88 * comet) * bandCoverage;
        glowAlpha   = (0.04 + 0.96 * comet) * glowShape;
    } else if (effectType == 5) {
        // Aurora: soft curtains of both colors drift around the border and each reaches out a different distance.
        float wave1   = sin(EFFECT_TAU * (2.0 * perimeter - t * 0.1));
        float wave2   = sin(EFFECT_TAU * (3.0 * perimeter + t * 0.07) + 1.7);
        float k       = 0.5 + 0.25 * wave1 + 0.25 * wave2;
        float curtain = max(effectGlowSize * (0.35 + 0.65 * k), 1.0);
        float f       = clamp(1.0 - outsideDist / curtain, 0.0, 1.0);
        f             = f * f * outsideMask;
        bandColor     = mix(effectColor1.rgb, effectColor2.rgb, smoothstep(0.0, 1.0, k));
        glowColor     = bandColor;
        bandAlpha     = (0.6 + 0.4 * k) * bandCoverage;
        glowAlpha     = (0.3 + 0.7 * k) * f;
    } else if (effectType == 6) {
        // Electric: two crackling arcs wander along the border. Each follows a noise curve that is read around a
        // circle, so it has no seam where the border starts and ends.
        float scale  = max(total / (EFFECT_TAU * 36.0), 0.5);
        vec2  ring   = vec2(cos(perimeter * EFFECT_TAU), sin(perimeter * EFFECT_TAU)) * scale;
        float wander = max(effectGlowSize * 0.35, 2.0);
        float arc1   = effect_fbm(ring + vec2(t * 2.3, t * 1.7)) * wander - effectThickness * 0.5;
        float arc2   = effect_fbm(ring + vec2(41.0 - t * 1.9, 13.0 + t * 2.9)) * wander - effectThickness * 0.5;
        float width  = max(effectThickness * 0.35, 0.8);
        float dist1  = d - arc1;
        float dist2  = d - arc2;
        float core   = max(exp(-dist1 * dist1 / (width * width)), 0.7 * exp(-dist2 * dist2 / (width * width)));
        float halo   = 0.45 * max(exp(-abs(dist1) / (width * 3.0)), exp(-abs(dist2) / (width * 3.0)));
        float flick  = 0.75 + 0.25 * effect_noise(vec2(t * 19.0, 3.7));
        float surge  = 1.0 + 0.6 * step(0.9, effect_hash(vec2(mod(floor(t * 7.0), 997.0), 5.3)));
        float inside = clamp(d + effectThickness + 1.5, 0.0, 1.0);
        float fade   = mix(1.0, edgeFade, outsideMask); // Arcs reach into the shadow area, so they need the edge fade.
        bandColor    = mix(effectColor1.rgb, vec3(1.0), 0.7 * core); // White-hot center.
        glowColor    = effectColor1.rgb;
        bandAlpha    = min(core * flick * surge, 1.0) * inside * fade;
        glowAlpha    = halo * flick * surge * inside * fade / max(edgeFade, 0.001);
    } else {
        // Neon: a glass tube sign. Parts of the tube buzz and drop out for an instant, and now and then the whole sign
        // stutters.
        float segment   = perimeter * 12.0;
        float index     = floor(segment);
        float gap       = smoothstep(0.0, 0.06, fract(segment)) * smoothstep(0.0, 0.06, 1.0 - fract(segment));
        float slot      = mod(floor(t * 8.0), 997.0);
        float dying     = step(0.9, effect_hash(vec2(index + 0.5, slot)));
        float stutter   = step(0.96, effect_hash(vec2(mod(floor(t * 5.0), 997.0), 91.7)));
        float buzz      = 0.9 + 0.1 * sin(t * EFFECT_TAU * 12.0 + index);
        float level     = buzz * (1.0 - 0.8 * dying) * (1.0 - 0.55 * stutter) * mix(0.6, 1.0, gap);
        bandColor       = mix(effectColor1.rgb, vec3(1.0), 0.55); // The hot core of the tube is nearly white.
        glowColor       = effectColor1.rgb;
        bandAlpha       = level * bandCoverage;
        glowAlpha       = level * glowShape;
    }

    // The glow of effects that sit inside the texture's shadow area fades out before the texture's edge.
    // The electric effect already includes the fade in its alpha values.
    if (effectType != 6) {
        glowAlpha *= edgeFade;
    }

    float opacity = effectIntensity * effectColor1.a;
    bandAlpha     = clamp(bandAlpha * opacity, 0.0, 1.0);
    glowAlpha     = clamp(glowAlpha * opacity, 0.0, 1.0);

    // The band sits over the glow, and both sit over the shaped window.
    vec3  premultiplied = bandColor * bandAlpha + glowColor * glowAlpha * (1.0 - bandAlpha);
    float alpha         = bandAlpha + glowAlpha * (1.0 - bandAlpha);

    // Pixels without alpha can still carry stray RGB, which would break the premultiplied math below.
    vec4 under = (base.a > 0.0) ? base : vec4(0.0);
    return vec4(premultiplied, alpha) + under * (1.0 - alpha);
}
