/**
 * @file Shader.h
 * @brief Declares the ShapeCorners::Shader class for managing OpenGL shaders in the KWin effect.
 *
 * This file provides the Shader class, which loads, manages, and binds OpenGL shaders for the ShapeCorners KWin effect.
 */

#pragma once

#include <effect/offscreeneffect.h>
#include <memory>

namespace KWin
{
    class GLShader;
}

namespace ShapeCorners
{
    class Window;

#if KWIN_EFFECT_API_VERSION >= 237 && KWIN_PLUGIN_VERSION_NUM >= QT_VERSION_CHECK(6, 8, 80)
    /**
     * @class FragmentShaderInfo
     * @brief Describes the shader to KWin, which compiles it and sets its uniforms while drawing a window.
     *
     * The description offers the same uniform calls as KWin::GLShader, so Shader uses both types alike.
     */
    class FragmentShaderInfo final : public KWin::FragmentShaderInfo
    {
    public:
        /**
         * @brief Registers a uniform of the shader.
         * @param name The uniform's name in the shader.
         * @return The index that setUniform() takes for this uniform.
         */
        int uniformLocation(const char *name)
        {
            m_names.append(name);
            return static_cast<int>(m_names.size()) - 1;
        }

        void setUniform(const int location, const float value) { m_floatUniforms[m_names[location]] = value; }
        void setUniform(const int location, const QVector2D &value) { m_vector2DUniforms[m_names[location]] = value; }
        void setUniform(const int location, const QColor &value) { m_colorUniforms[m_names[location]] = value; }

        /**
         * @note KWin's description holds no integers, so the value becomes a float. OpenGL accepts a float for a
         *       `bool` uniform, but rejects it for an `int` uniform.
         */
        void setUniform(const int location, const int value) { setUniform(location, static_cast<float>(value)); }

    private:
        /**
         * @brief The names of the registered uniforms.
         */
        QByteArrayList m_names;
    };
#else
    // Before KWin 6.8.80, setShader() takes the compiled shader itself.
    using FragmentShaderInfo = KWin::GLShader;
#endif

    /**
     * @class Shader
     * @brief Manages the OpenGL shader program for the ShapeCorners KWin effect.
     *
     * Loads the correct shader based on the GL platform in KWin, assigns uniform variable locations,
     * and provides methods to bind and unbind the shader during rendering.
     */
    class Shader
    {
    public:
        /**
         * \brief Loads the correct shader based on the GL platform in KWin.
         *        Then it assigns the location references for all its uniform variables so they could be written in.
         */
        explicit Shader();

        /**
         * @brief Checks if the shader is valid and loaded.
         * \return True if the shader is valid and loaded
         */
        [[nodiscard]]
        bool IsValid() const;

        [[nodiscard]]
        bool supportsEdgeSampling() const { return m_shader_skipTransparentEdges >= 0; }

        /**
         * \brief This function assigns the required variables to the shader.
         *        Before KWin 6.8.80, it then pushes the shader to the stack of rendering.
         * \note  This needs to be called before each window is rendered.
         * \note  Every geometry uniform describes the offscreen texture that the shader samples, so
         *        all of them have to be derived exactly as KWin derives that texture. From KWin
         *        6.3.4 onwards that means snapping the logical geometry onto the device pixel grid
         *        first: raw geometry leaves the window frame up to a device pixel off inside the
         *        texture, by an amount that varies with the window's sub-pixel position, which drags
         *        the outline onto the window's own content as it moves on a fractionally scaled
         *        screen. KWin X11 keeps the older effect API and does not snap.
         * \param window The window that the effect will be rendering on
         * \param scale The scale of the screen the window belongs to,
         *        which is the scale KWin renders the offscreen texture at
         */
        void Bind(const Window &window, double scale) const;

        /**
         * \brief Pop the shader from the stack of rendering.
         * \note  This needs to be called after each window is rendered.
         * \note  From KWin 6.8.80 onwards it does nothing, because KWin binds and unbinds the shader itself.
         */
        void Unbind() const;

        /**
         * @brief Gets a reference to the unique pointer of the loaded shader.
         * \return Reference to the unique pointer of the loaded shader.
         */
        std::unique_ptr<FragmentShaderInfo> &GetShader() { return m_shader; }

    private:
        /**
         * \brief A pointer to the loaded shader used to assign the value of uniform variables.
         */
        std::unique_ptr<FragmentShaderInfo> m_shader;

        /**
         * \brief Reference to `uniform vec2 windowSize;`
         *        Containing `window->frameGeometry().size()`
         */
        int m_shader_windowSize = 0;

        /**
         * \brief Reference to `uniform vec2 windowExpandedSize;`
         *        Containing `window->expandedGeometry().size()`
         * \note  When `expandedGeometry = frameGeometry`, it means there is no shadow.
         */
        int m_shader_windowExpandedSize = 0;

        /**
         * \brief Reference to `uniform vec2 windowTopLeft;`
         *        Containing the distance between the top-left of `expandedGeometry` and the top-left of
         * `frameGeometry`.
         * \note  When `windowTopLeft = {0,0}`, it means `expandedGeometry = frameGeometry` and there is no shadow.
         */
        int m_shader_windowTopLeft = 0;

        /**
         * \brief Reference to `uniform float displayScale;`
         *        Containing the scale of the screen the window belongs to, which converts logical pixels to the
         *        pixels of the offscreen texture.
         */
        int m_shader_displayScale = 0;

        /**
         * \brief Reference to `uniform float radius;`
         *        Containing the corner radius in pixels specified in settings.
         */
        int m_shader_radius = 0;

        /**
         * \brief Reference to `uniform bool useSquircleShape;`
         *        Whether corners should use a superellipse/squircle curve instead of a circular arc.
         */
        int m_shader_useSquircleShape = 0;

        /**
         * \brief Reference to `uniform float squircleBlend;`
         *        Controls how strongly the corner distance blends from circular to squircle.
         */
        int m_shader_squircleBlend = 0;

        /**
         * \brief Reference to `uniform bool usesNativeShadows;`
         *        Whether the window has custom shadows.
         */
        int m_shader_usesNativeShadows = 0;

        /**
         * \brief Reference to `uniform vec4 shadowColor;`
         *        Containing the RGBA of the shadow color specified in settings.
         */
        int m_shader_shadowColor = 0;

        /**
         * \brief Reference to `uniform float shadowSize;`
         *        Containing the shadow size specified in settings.
         */
        int m_shader_shadowSize = 0;

        /**
         * \brief Reference to `uniform vec4 outlineColor1;` and `uniform vec4 outlineColor2;`
         *        Containing the RGBA of the outline's two gradient stops specified in settings.
         *        The two stops are equal when the outline is a solid color.
         */
        int m_shader_outlineColor1 = 0;
        int m_shader_outlineColor2 = 0;

        /**
         * \brief Reference to `uniform float outlineAngle;`
         *        Containing the outline gradient angle in degrees.
         */
        int m_shader_outlineAngle = 0;

        /**
         * \brief Reference to `uniform float outlineThickness;`
         *        Containing the thickness of the outline in pixels specified in settings.
         */
        int m_shader_outlineThickness = 0;

        /**
         * \brief Reference to `uniform vec4 secondOutlineColor1;` and `uniform vec4 secondOutlineColor2;`
         *        Containing the RGBA of the second outline's two gradient stops specified in settings.
         *        The two stops are equal when the second outline is a solid color.
         */
        int m_shader_secondOutlineColor1 = 0;
        int m_shader_secondOutlineColor2 = 0;

        /**
         * \brief Reference to `uniform float secondOutlineAngle;`
         *        Containing the second outline gradient angle in degrees.
         */
        int m_shader_secondOutlineAngle = 0;

        /**
         * \brief Reference to `uniform float secondOutlineThickness;`
         *        Containing the thickness of the outline in pixels specified in settings.
         */
        int m_shader_secondOutlineThickness = 0;

        /**
         * \brief Reference to `uniform vec4 outerOutlineColor1;` and `uniform vec4 outerOutlineColor2;`
         *        Containing the RGBA of the outer outline's two gradient stops specified in settings.
         *        The two stops are equal when the outer outline is a solid color.
         */
        int m_shader_outerOutlineColor1 = 0;
        int m_shader_outerOutlineColor2 = 0;

        /**
         * \brief Reference to `uniform float outerOutlineAngle;`
         *        Containing the outer outline gradient angle in degrees.
         */
        int m_shader_outerOutlineAngle = 0;

        /**
         * \brief Reference to `uniform float outerOutlineThickness;`
         *        Containing the thickness of the outline in pixels specified in settings.
         */
        int m_shader_outerOutlineThickness = 0;

        /**
         * \brief Reference to `uniform float outerOutlineDarkAlpha;`
         * \note  The outer outline's alpha around dark windows, in [0, 1].
         */
        int m_shader_outerOutlineDarkAlpha = 0;

        /**
         * \brief Reference to `uniform sampler2D front;`
         *        Containing the active texture. When assigned to zero, it will contain the painted contents of the
         * window.
         */
        int m_shader_front = 0;
        int m_shader_skipTransparentEdges = -1;
    };
} // namespace ShapeCorners
