# KDE-Rounded-Corners Class Diagram
```mermaid
classDiagram
    direction LR
    
    namespace KWin {
        class KWinEffect {
            prePaintWindow()
        }
        
        class EffectWindow {
            frameGeometry
            expandedGeometry
            screen
            windowClass
            windowType
            addRepaintFull()
            windowFrameGeometryChanged()
        }
        
        class OffscreenEffect {
            drawWindow()
            setShader()
        }
        
        class GLShader {
            isValid()
            uniformLocation()
            setUniform()
        }
        
        class ShaderManager {
            generateShaderFromFile()
            pushShader()
            popShader()
        }
    }

    namespace DBus {
        class QDBusConnection {
            sessionBus()
            isConnected()
            registerService()
            registerObject()
        }
    }
    
    namespace KCMUtils {
        class KCModule {
            +widget()
            +defaults()
            +load()
            +save()
        }
    }
    
    namespace kwin4_effect_shapecorners {
        class Effect {
            m_shaderManager
            m_windowManager
            m_animation
            +prePaintWindow()
            +drawWindow()
            windowAdded()
        }
        
        class Animation {
            -currentActiveWindow: QPointer~Window~
            -lastActiveWindow: QPointer~Window~
            -setActiveWindowChanged(window: Window*)
            +Animation()
            +update(window: Window&)
        }
        
        class WindowManager {
            -m_managed: WindowList
            -m_menuBars: MenuBarList
            -registerDBus()
            -checkTiled()$
            -checkMaximized()
            -windowRemoved()
            -windowResized()
            -windowMaximizedStateChanged()
            findWindow()
            addWindow()
            get_window_titles()
        }
        
        class WindowConfig {
            cornerRadius: float
            shadowSize: float
            shadowColor: FloatColor
            outline: OutlineConfig
            secondOutline: OutlineConfig
            outerOutline: OutlineConfig
            activeWindowConfig()$
            inactiveWindowConfig()$
            operator+()
            operator-()
            operator*()
            operator/()
            operator!()
            operator+=()
            round()
            clamp()
        }

        class OutlineConfig {
            size: float
            angle: float
            color1: FloatColor
            color2: FloatColor
            operator+()
            operator-()
            operator*()
            operator/()
            operator!()
            operator+=()
            round()
            clamp()
        }
        
        class Window {
            currentConfig: WindowConfig
            isTiled: bool
            isMaximized: bool
            -isIncluded: bool
            -isExcluded: bool
            isActive()
            hasRoundCorners()
            hasOutline()
            hasEffect()
            toJson()
            captionAfterDash()
            configChanged()
        }
        
        class Shader {
            m_shader: GLShader
            IsValid()
            GetShader()
            Bind()
            Unbind()
        }
        
        class FloatColor {
            r: float
            g: float
            b: float
            a: float
            operator-(other: FloatColor)
            operator+(other: FloatColor)
            operator+=(other: FloatColor)
            operator*(scalar: float)
            operator/(scalar: float)
            operator!()
            toQColor()
            toString()
            round()
            clamp()
        }

        class TileChecker {
            -screen_end: double
            -gap: double
            +clearTiles()$
            +checkTiles(screen_rect: QRectF)
            -checkTiled_Recursive()
        }
    }
    
    namespace kwin_shapecorners_config {
        class KCM {
            -ui: shared_ptr~Ui::Form~
            +defaults()
            +load()
            +save()
            update_windows()
        }
        
        class Config {
            Size: UInt
            ShadowSize: UInt
            ShadowColor: Color
            AnimationDuration: UInt
            OutlineThickness: Double
            OutlineColor: Color
            .
            .
            .
            Inclusions: StringList
            Exclusions: StringList
            IncludeNormalWindows: Bool
            IncludeDialogs: Bool
            DisableRoundTile: Bool
            DisableRoundMaximize: Bool
        }
    }

    note for Config "Generated from src/kcm/options.kcfg. The effect builds its own singleton copy, which the effect classes read."
    
    KWinEffect <|-- OffscreenEffect: Inherits
    ShaderManager *-- GLShader: Contains
    KWinEffect o-- EffectWindow: Manages
    OffscreenEffect ..> ShaderManager: Uses

    OffscreenEffect <|-- Effect: Inherits
    Effect *-- Animation: Owns
    Effect *-- Shader: Owns
    Effect *-- WindowManager: Owns
    Shader *-- GLShader: Owns
    Shader ..> Window: Uses
    Shader ..> ShaderManager: Uses
    Animation ..> WindowConfig: Uses
    Animation ..> Window: Uses
    Window --> EffectWindow: Manages
    Window *-- WindowConfig: currentConfig
    Window ..> Config: Uses
    WindowConfig *-- OutlineConfig: Contains
    OutlineConfig *-- FloatColor: Contains
    WindowConfig ..> Config: Uses
    WindowManager *-- Window: Contains
    WindowManager ..> TileChecker: Uses
    TileChecker ..> Window: Marks isTiled
    QDBusConnection <.. WindowManager: Registers
    Effect ..> QDBusConnection: Sends reloadConfig
    
    KCModule <|-- KCM: Inherits
    KCM *-- Config: Manages
    KCM ..> QDBusConnection: Reads window titles, reloads effect
```