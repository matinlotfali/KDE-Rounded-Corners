#include "shapecorners_shadows.glsl"

#ifdef SAMPLE_WINDOW_EDGES
flat in int transparentEdges;
#else
const int transparentEdges = 0;
#endif

bool is_within(float point, float a, float b) { return (point >= min(a, b) && point <= max(a, b)); }
bool is_within(vec2 point, vec2 corner_a, vec2 corner_b)
{
    return is_within(point.x, corner_a.x, corner_b.x) && is_within(point.y, corner_a.y, corner_b.y);
}

/*
 *  \brief Distance from a point to a corner center, as a circular arc or a squircle curve.
 *  \param point: The XY point being shaded.
 *  \param center: The XY center of the corner roundness.
 *  \param radius: The corner radius in pixels.
 *  \return A field whose value equals `radius` on the corner boundary.
 */
float shape_distance(vec2 point, vec2 center, float radius)
{
    if (!useSquircleShape) {
        return distance(point, center);
    }

    // Pure circle/superellipse blend: on a straight edge the offset is axis-aligned, so this
    // equals distance(point, center) and leaves the edge undistorted; only the corners curve.
    float dist = squircle_distance(point, center);

    // Renormalize to ~unit gradient so the outline and antialiasing bands keep a uniform
    // width at the corners, where the raw superellipse gradient would otherwise dip below 1.
    float grad = squircle_gradient(point, center);
    return radius + (dist - radius) / max(grad, 1e-4);
}

/*
 *  \brief Linear gradient color sampled along an axis across the window frame.
 *  \param c1: The color at the start of the gradient.
 *  \param c2: The color at the end of the gradient. When equal to c1 this returns a solid color.
 *  \param angleDeg: The gradient direction in degrees. 0 = left->right, 90 = top->bottom.
 *  \param coord0: The XY pixel being shaded, in window-frame pixels (see tex_to_pixel).
 *  \return The interpolated RGBA color at that pixel.
 */
vec4 gradientColor(vec4 c1, vec4 c2, float angleDeg, vec2 coord0)
{
    vec2  dir = vec2(cos(radians(angleDeg)), sin(radians(angleDeg)));
    float t   = dot(coord0 / windowSize - 0.5, dir) + 0.5;
    return mix(c1, c2, clamp(t, 0.0, 1.0));
}

/*
 *  \brief This function is used to choose the pixel color based on its distance to the center input.
 *  \param coord0: The XY point
 *  \param tex: The RGBA color of the pixel in XY
 *  \param start: The reference XY point to determine the center of the corner roundness.
 *  \param angle: The angle in radians to move away from the start point to determine the center of the corner roundness.
 *  \param is_corner: Boolean to know if its a corner or an edge
 *  \param coord_shadowColor: The RGBA color of the shadow of the pixel behind the window.
 *  \return The RGBA color to be used instead of tex input.
 */
vec4 shapeCorner(vec2 coord0, vec4 tex, vec2 start, float angle, vec4 coord_shadowColor)
{
    // Resolve each outline's gradient once; the logic below then treats them as solid colors.
    // When an outline is not a gradient its two stops are equal, so these collapse to plain solids.
    vec4 outlineColor       = gradientColor(outlineColor1, outlineColor2, outlineAngle, coord0);
    vec4 secondOutlineColor = gradientColor(secondOutlineColor1, secondOutlineColor2, secondOutlineAngle, coord0);
    vec4 outerOutlineColor  = gradientColor(outerOutlineColor1, outerOutlineColor2, outerOutlineAngle, coord0);

    vec2  angle_vector         = vec2(cos(angle), sin(angle));
    float corner_length        = (abs(angle_vector.x) < 0.1 || abs(angle_vector.y) < 0.1) ? 1.0 : sqrt(2.0);
    vec2  roundness_center     = start + radius * angle_vector * corner_length;
    vec2  outlineStart         = start + outlineThickness * angle_vector * corner_length;
    vec2  secondOutlineStart   = start + (outlineThickness + secondOutlineThickness) * angle_vector * corner_length;
    vec2  outerOutlineEnd      = start - outerOutlineThickness * angle_vector * corner_length;
    float distance_from_center = shape_distance(coord0, roundness_center, radius);
    bool  inOutlineZone =
            (hasPrimaryOutline() && outlineThickness >= radius && is_within(coord0, outlineStart, start)) ||
            (hasSecondOutline() && outlineThickness + secondOutlineThickness >= radius &&
             is_within(coord0, secondOutlineStart, start));

    if (hasOuterOutline()) {
        vec4 outerOutlineOverlay = mix(coord_shadowColor, outerOutlineColor, outerOutlineColor.a);
        if (distance_from_center > radius + outerOutlineThickness - 0.5) {
            // antialiasing for the outer outline to shadow
            float antialiasing = clamp(distance_from_center - radius - outerOutlineThickness + 0.5, 0.0, 1.0);
            return mix(outerOutlineOverlay, coord_shadowColor, antialiasing);
        } else if (!inOutlineZone && distance_from_center > radius - 0.5) {
            // antialiasing for the outer outline to the window edge
            float antialiasing = clamp(distance_from_center - radius + 0.5, 0.0, 1.0);
            if (hasPrimaryOutline()) {
                // if the primary outline is present
                vec4 outlineOverlay = vec4(mix(tex.rgb, outlineColor.rgb, outlineColor.a), 1.0);
                return mix(outlineOverlay, outerOutlineOverlay, antialiasing);
            } else if (hasSecondOutline()) {
                // if the second outline is present
                vec4 secondOutlineOverlay = vec4(mix(tex.rgb, secondOutlineColor.rgb, secondOutlineColor.a), 1.0);
                return mix(secondOutlineOverlay, outerOutlineOverlay, antialiasing);
            } else {
                // if the no other outline is not present
                return mix(tex, outerOutlineOverlay, antialiasing);
            }
        }
    } else {
        if (!inOutlineZone && distance_from_center > radius - 0.5) {
            // antialiasing for the outer outline to the window edge
            float antialiasing = clamp(distance_from_center - radius + 0.5, 0.0, 1.0);
            if (hasPrimaryOutline()) {
                // if the primary outline is present
                vec4 outlineOverlay = vec4(mix(tex.rgb, outlineColor.rgb, outlineColor.a), 1.0);
                return mix(outlineOverlay, coord_shadowColor, antialiasing);
            } else if (hasSecondOutline()) {
                // if the second outline is present
                vec4 secondOutlineOverlay = vec4(mix(tex.rgb, secondOutlineColor.rgb, secondOutlineColor.a), 1.0);
                return mix(secondOutlineOverlay, coord_shadowColor, antialiasing);
            } else {
                // if the no other outline is not present
                return mix(tex, coord_shadowColor, antialiasing);
            }
        }
    }

    if (hasPrimaryOutline()) {
        vec4 outlineOverlay = vec4(mix(tex.rgb, outlineColor.rgb, outlineColor.a), 1.0);

        if (outlineThickness >= radius && is_within(coord0, outlineStart, start)) {
            // when the outline is bigger than the roundness radius
            // from the window to the outline is sharp
            // no antialiasing is needed because it is not round
            return outlineOverlay;
        } else if (distance_from_center > radius - outlineThickness - 0.5) {
            // from the window to the outline
            float antialiasing = clamp(distance_from_center - radius + outlineThickness + 0.5, 0.0, 1.0);
            if (hasSecondOutline()) {
                vec4 secondOutlineOverlay = vec4(mix(tex.rgb, secondOutlineColor.rgb, secondOutlineColor.a), 1.0);
                return mix(secondOutlineOverlay, outlineOverlay, antialiasing);
            } else {
                return mix(tex, outlineOverlay, antialiasing);
            }
        }
    }

    if (hasSecondOutline()) {
        vec4 secondOutlineOverlay = vec4(mix(tex.rgb, secondOutlineColor.rgb, secondOutlineColor.a), 1.0);

        if (outlineThickness + secondOutlineThickness >= radius && is_within(coord0, secondOutlineStart, start)) {
            // when the outline is bigger than the roundness radius
            // from the window to the outline is sharp
            // no antialiasing is needed because it is not round
            return secondOutlineOverlay;
        } else if (distance_from_center > radius - outlineThickness - secondOutlineThickness - 0.5) {
            // from the window to the outline
            float antialiasing =
                    clamp(distance_from_center - radius + outlineThickness + secondOutlineThickness + 0.5, 0.0, 1.0);
            return mix(tex, secondOutlineOverlay, antialiasing);
        }
    }

    // if other conditions don't apply, just don't draw an outline, from the window to the shadow
    float antialiasing = clamp(radius - distance_from_center + 0.5, 0.0, 1.0);
    return mix(coord_shadowColor, tex, antialiasing);
}

const float ownCornerReach = 24.0; // How far from a window corner `fillOwnCorner()` fills, in logical pixels.
const float ownCornerDepth = 4.0;  // How far inside an edge `fillOwnCorner()` needs opaque contents, in logical pixels.

/*
 *  \brief Fills the corner of a window that rounds its own corners with a larger radius than this effect, like
 *         a client-side decorated window (Chromium, Electron and libadwaita apps draw their own frame). Between
 *         the app's corner and this effect's corner the app leaves its own shadow or nothing, which would show as
 *         a gap between the window and its outline. Such a pixel takes the color the app draws along the nearer
 *         edge of the window, just past the corner and as deep inside the edge as the pixel is inside this
 *         effect's shape. So a border the app draws along its edge, often a translucent one, goes on around the
 *         corner. Beside a bar along the top or bottom edge, or a strip along the side, it takes the color of the
 *         edge that the bar or strip runs along. Nothing changes unless the app leaves the very corner empty, and
 *         both edges there are opaque `ownCornerDepth` inside and not empty at the very edge. So square and
 *         translucent windows and windows with a transparent margin inside their frame stay as they are.
 *  \param coord0: The XY point, in window-frame pixels (see tex_to_pixel).
 *  \param tex: The RGBA color of the pixel, premultiplied.
 *  \return The RGBA color to use instead of tex.
 */
vec4 fillOwnCorner(vec2 coord0, vec4 tex)
{
    if (!is_within(coord0, vec2(0.0), windowSize)) {
        // the shadow
        return tex;
    }
    if (windowSize.x < 2.0 * radius || windowSize.y < 2.0 * radius) {
        // too small for this effect's corners, and the `clamp()` below would be undefined
        return tex;
    }

    vec2 center = clamp(coord0, vec2(radius), windowSize - vec2(radius));
    if (shape_distance(coord0, center, radius) > radius + 0.5) {
        // outside this effect's corner
        return tex;
    }

    // the nearest window corner, the way into the window from it, and the pixel's distance from the two edges there
    vec2 far    = step(windowSize * 0.5, coord0);
    vec2 corner = far * windowSize;
    vec2 inward = 1.0 - 2.0 * far;
    vec2 depth  = abs(coord0 - corner);
    vec2 reach  = min(vec2(max(radius, ownCornerReach * displayScale)), windowSize * 0.5);
    if (depth.x > reach.x || depth.y > reach.y) {
        // away from the corners, where an app that rounds its own corners draws straight edges
        return tex;
    }

    vec4 cornerPixel = texture2D(sampler, pixel_to_tex(corner + inward * 0.5));
    if (cornerPixel.a > 0.3) {
        // a square corner, because an app that rounds its own corners leaves this pixel empty except for its shadow
        return tex;
    }

    // what the app draws along both edges, just past the corner
    vec2 inside     = min(vec2(ownCornerDepth * displayScale), reach - 0.5);
    vec4 horizontal = texture2D(sampler, pixel_to_tex(corner + inward * vec2(reach.x + 0.5, inside.y)));
    vec4 vertical   = texture2D(sampler, pixel_to_tex(corner + inward * vec2(inside.x, reach.y + 0.5)));
    if (horizontal.a < 0.996 || vertical.a < 0.996) {
        // a translucent window, or a transparent margin inside the frame
        return tex;
    }

    // what the app draws between the pixel and the nearer edge, as deep inside the edge as both samples
    vec2 outward = depth.y <= depth.x ? vec2(depth.x, inside.y) : vec2(inside.x, depth.y);
    if (all(greaterThan(depth, inside)) && texture2D(sampler, pixel_to_tex(corner + inward * outward)).a >= 0.996) {
        // the contents of a translucent window, inside its opaque border
        return tex;
    }

    // the window's outermost pixels beside both samples, which a transparent margin leaves empty
    vec4 horizontalEdge = texture2D(sampler, pixel_to_tex(corner + inward * vec2(reach.x + 0.5, 0.5)));
    vec4 verticalEdge   = texture2D(sampler, pixel_to_tex(corner + inward * vec2(0.5, reach.y + 0.5)));
    if (horizontalEdge.a < 0.004 || verticalEdge.a < 0.004) {
        // a transparent margin thinner than `ownCornerDepth`
        return tex;
    }

    // how deep the pixel is inside this effect's shape, at least half a pixel to not pick up the shadow
    float pixelDepth = center == coord0 ? min(depth.x, depth.y) : radius - shape_distance(coord0, center, radius);
    pixelDepth       = max(pixelDepth, 0.5);

    // the nearer edge at that depth, so a border the app draws along its edge goes on around the corner
    vec2 horizontalAt   = vec2(reach.x + 0.5, pixelDepth);
    vec2 verticalAt     = vec2(pixelDepth, reach.y + 0.5);
    bool nearHorizontal = depth.y <= depth.x;
    vec4 edge = texture2D(sampler, pixel_to_tex(corner + inward * (nearHorizontal ? horizontalAt : verticalAt)));
    if (tex.a >= edge.a) {
        // already as opaque as the app draws that edge, such as its straight edge beside its own corner
        return tex;
    }

    if (any(greaterThan(abs(horizontal - vertical), vec4(0.004)))) {
        // a bar or a side strip narrower than the reach, which ends before one of the samples, so take the edge it
        // runs along: it is a bar if the top or bottom edge differs from the contents further inside
        vec4 further = texture2D(sampler, pixel_to_tex(corner + inward * (reach + 0.5)));
        bool bar     = any(greaterThan(abs(horizontal - further), vec4(0.004)));
        if (bar != nearHorizontal) {
            edge = texture2D(sampler, pixel_to_tex(corner + inward * (bar ? horizontalAt : verticalAt)));
        }
    }

    // plainly: blending the pixel over the edge would let the app's own shadow darken it
    return tex.a < edge.a ? edge : tex;
}

vec4 run(vec2 texcoord0, vec4 tex)
{
    /* Since `texcoord0` is ranging from {0.0, 0.0} to {1.0, 1.0} is not pixel intuitive,
     * I am changing the range to become from {0.0, 0.0} to {width, height}
     * in a way that {0,0} is the top-left of the window and not its shadow.
     * This means areas with negative numbers and areas beyond windowSize is considered part of the shadow. */
    vec2 coord0 = tex_to_pixel(texcoord0);

    bool outside = any(lessThan(coord0, vec2(0.0))) || any(greaterThanEqual(coord0, windowSize));
    if (!outside && tex.a < 1.0 && radius > 0.0) {
        tex = fillOwnCorner(coord0, tex);
    }

    if (tex.a == 0.0 && !(expandShadow && outside && transparentEdges == 0)) {
        return tex;
    }

    float r = max(radius, outlineThickness);

    // 只跳过插件阴影。保留客户自行绘制的外侧像素，内侧仍参与圆角裁切。
    vec4 coord_shadowColor = transparentEdges != 0 ? (outside ? tex : vec4(0.0)) : getShadow(coord0, r, tex);
    if (r == 0.0 && !hasSecondOutline() && !hasOuterOutline()) {
        return outside ? coord_shadowColor : tex;
    }

    /*
        Split the window into these sections below. They will have a different center of circle for rounding.

        TL  T   T   TR
        L   x   x   R
        L   x   x   R
        BL  B   B   BR
    */
    if (coord0.y < r) {
        if (coord0.x < r) {
            return shapeCorner(coord0, tex, vec2(0.0, 0.0), radians(45.0), coord_shadowColor); // Section TL
        } else if (coord0.x > windowSize.x - r) {
            return shapeCorner(coord0, tex, vec2(windowSize.x, 0.0), radians(135.0), coord_shadowColor); // Section TR
        } else if (coord0.y < outlineThickness + secondOutlineThickness) {
            return shapeCorner(coord0, tex, vec2(coord0.x, 0.0), radians(90.0), coord_shadowColor); // Section T
        }
    } else if (coord0.y > windowSize.y - r) {
        if (coord0.x < r) {
            return shapeCorner(coord0, tex, vec2(0.0, windowSize.y), radians(315.0), coord_shadowColor); // Section BL
        } else if (coord0.x > windowSize.x - r) {
            return shapeCorner(coord0, tex, vec2(windowSize.x, windowSize.y), radians(225.0),
                               coord_shadowColor); // Section BR
        } else if (coord0.y > windowSize.y - outlineThickness - secondOutlineThickness) {
            return shapeCorner(coord0, tex, vec2(coord0.x, windowSize.y), radians(270.0),
                               coord_shadowColor); // Section B
        }
    } else {
        if (coord0.x < r) {
            return shapeCorner(coord0, tex, vec2(0.0, coord0.y), radians(0.0), coord_shadowColor); // Section L
        } else if (coord0.x > windowSize.x - r) {
            return shapeCorner(coord0, tex, vec2(windowSize.x, coord0.y), radians(180.0),
                               coord_shadowColor); // Section R
        }
        // For section x, the tex is not changing
    }
    return tex;
}
