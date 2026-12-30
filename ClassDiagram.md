# KDE-Rounded-Corners Class Diagram
```mermaid
---
config:
  layout: dagre
  flowchart:
    curve: step
  
---
classDiagram
    direction LR
    
    namespace KWin {
        class KWinEffect {
            prePaintWindow()
        }
        
        class EffectWindow {
            addRepaintFull()
        }
        
        class OffscreenEffect {
            drawWindow()
            setShader()
        }
        
        class GLShader {
            setUniform()
        }
        
        class ShaderManager {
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
            +postPaintScreen()
            +prePaintWindow()
            +drawWindow()
            windowAdded()
            windowVisibleChanged()
        }
        
        class Animation {
            -currentActiveWindow: QPointer~Window~
            -lastActiveWindow: QPointer~Window~
            +setActiveWindowChanged(window: Window*)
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
            supports_edge_sampling()
            windowVisibleChanged()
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
        }

        class OutlineConfig {
            size: float
            angle: float
            color1: FloatColor
            color2: FloatColor
        }
        
        class Window {
            currentConfig: WindowConfig
            isTiled: bool
            isMaximized: bool
            -shapeSelected: bool
            -shadowSelected: bool
            -shadowPadding: unique_ptr~Item~
            isActive()
            hasRoundCorners()
            hasOutline()
            hasCustomShadow()
            expandsShadow()
            updateShadowPadding()
            hasEffect()
            toJson()
            captionAfterDash()
            configChanged()
        }
        
        class Shader {
            m_shader: GLShader
            IsValid()
            GetShader()
            supportsEdgeSampling()
            Bind()
            Unbind()
        }
        
        class FloatColor {
            r: float
            g: float
            b: float
            a: float
            toQColor()
            toString()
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
            -updateEdgeSamplingStatus()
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
            ExpandShadow: Bool
            SkipTransparentEdges: Bool
            ShadowFollowRules: Bool
            ShadowIncludeNormalWindows: Bool
            ShadowIncludeDialogs: Bool
            ShadowInclusions: StringList
            ShadowExclusions: StringList
            DisableRoundTile: Bool
            DisableRoundMaximize: Bool
        }

        note for Config "Generated from src/kcm/options.kcfg.\nThe effect builds its own singleton copy, which the effect classes read."
    }
    
    KWinEffect <|-- OffscreenEffect: Inherits
    ShaderManager *-- GLShader: Contains
    KWinEffect o-- EffectWindow: Manages
    OffscreenEffect ..> ShaderManager: Uses

    OffscreenEffect <|-- Effect: Inherits
    Effect *-- Animation: Owns
    Effect *-- Shader: Owns
    Effect *-- WindowManager: Owns
    Animation ..> WindowConfig: Uses
    Animation ..> Window: Uses
    Shader *-- GLShader: Owns
    Shader ..> Window: Uses
    Shader ..> ShaderManager: Uses
    Window --> EffectWindow: Manages
    Window *-- WindowConfig: currentConfig
    Config <.. WindowConfig: Uses
    Window ..> Config: Uses
    WindowConfig *-- OutlineConfig: Contains
    OutlineConfig *-- FloatColor: Contains
    WindowManager *-- Window: Contains
    WindowManager ..> TileChecker: Uses
    TileChecker ..> Window: Marks isTiled
    QDBusConnection <.. WindowManager: Registers
    Effect ..> QDBusConnection: Sends reloadConfig
    
    KCModule <|-- KCM: Inherits
    KCM *-- Config: Manages
    KCM ..> QDBusConnection: Gets titles, reloads
```