# KDE-Rounded-Corners Sequence Diagram

```mermaid
sequenceDiagram
    Box beige KWin
        participant KWin
        participant EffectWindow
        participant ShaderManager
        participant OffscreenEffect
    end
    Box kwin4_effect_shapecorners
        participant Effect
        participant WindowManager
        participant Shader
        participant frag as shapecorners(_core).frag
        participant Animation
        participant Window
        participant WindowConfig
    end

    loop approximately 60 frames per second
        KWin->>+Effect: prePaintWindow()
        Effect->>WindowManager: findWindow()
        alt shader valid, window managed and has effect
            Effect->>+Animation: update()
            alt active window changed
                Animation->>WindowManager: findWindow()
                alt animation duration is 0
                    Animation-)Window: set final currentConfig
                    Animation-)EffectWindow: addRepaintFull()<br>for both windows
                else animation duration above 0
                    Note over Animation: starts an animation for each<br>window not already animating
                end
            end
            Animation->>+WindowConfig: activeWindowConfig()<br>inactiveWindowConfig()
            WindowConfig-->>-Animation: configs
            Note over Animation: calculates<br>animation
            Animation-)Window: set currentConfig
            Animation-->>-Effect: done
            alt window is animating
                Effect-)EffectWindow: addRepaintFull()
            end
            alt window has round corners
                Note over Effect: adjusts WindowPrePaintData:<br>paint and opaque regions before KWin 6.6.80,<br>setTranslucent() if markWindowsTranslucent
            end
        end
        Effect->>+OffscreenEffect: OffscreenEffect::<br>prePaintWindow()
        OffscreenEffect-->>-Effect: done
        Effect-->>-KWin: done prePaint
        
        alt if painting is required
            KWin->>+Effect: drawWindow()
            Effect->>WindowManager: findWindow()
            alt shader valid, window managed and has effect
                Effect-)OffscreenEffect: redirect()<br>setShader()
                Effect->>+Shader: Bind(window, scale)
                Shader->>Window: read WindowConfig
                Window->>+WindowConfig:
                WindowConfig-->>-Shader: values
                Shader-)ShaderManager: pushShader()
                Shader->>+frag: setUniform()
                frag-->>-Shader: done
                Shader-->>-Effect: done
                Effect->>+OffscreenEffect: OffscreenEffect::<br>drawWindow()
                OffscreenEffect->>+ShaderManager: render window
                par parallel render each pixel
                    ShaderManager->>+frag: render shader
                    frag-->>-ShaderManager: done
                end
                ShaderManager-->>-OffscreenEffect: done
                OffscreenEffect-->>-Effect: done
                Effect->>+Shader: Unbind()
                Shader-)ShaderManager: popShader()
                Shader-->>-Effect: done
            else otherwise
                Effect-)OffscreenEffect: unredirect()
                Effect->>+OffscreenEffect: OffscreenEffect::<br>drawWindow()
                OffscreenEffect-->>-Effect: done
            end
            Effect-->>-KWin: done draw
        end
    end
```
