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
    
    namespace KConfig {
        class KCModule {
            widget: QWidget
            +defaults()
            +load()
            +save()
        }
    }
    
    namespace kwin4_shapecorners_effect {
        class Effect {
            m_shaderManager
            m_windowManager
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
            -getRegionWithoutMenus()
            -checkTiled()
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
            activeWindowConfig()
            inactiveWindowConfig()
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
            UnBind()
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
    }
    
    namespace kwin4_shapecorners_config {
        class KCM {
            ui: UI::Form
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
    
    KWinEffect <|-- OffscreenEffect: Inherits
    ShaderManager *-- GLShader: Contains
    KWinEffect o-- EffectWindow: Manages
    OffscreenEffect ..> ShaderManager: Uses

    OffscreenEffect <|-- Effect: Inherits
    Effect ..> Animation: Has
    Effect --> Shader: Has
    Effect --> WindowManager: Has
    Shader --> GLShader: Has
    Shader ..> Window: Uses
    Shader ..> ShaderManager: Uses
    Animation --> WindowConfig: Has
    Animation ..> Window: Uses
    Window --> EffectWindow: Manages
    Window ..> WindowConfig: Uses
    Window ..> Config: Uses
    WindowConfig o-- OutlineConfig: Contains
    OutlineConfig o-- FloatColor: Contains
    WindowConfig ..> Config: Uses
    WindowManager o-- Window: Contains
    QDBusConnection <.. WindowManager: Registers
    
    KCModule <|-- KCM: Inherits
    KCM --> Config: Manages
    KCM ..> QDBusConnection: Reads
```