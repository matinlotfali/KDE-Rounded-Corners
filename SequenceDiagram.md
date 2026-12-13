# KDE-Rounded-Corners Sequence Diagram

## prePaintWindow()

```mermaid
sequenceDiagram
    Box KWin
        participant KWin
        participant EffectWindow
        participant OffscreenEffect
    end
    Box kwin4_effect_shapecorners
        participant Effect
        participant WindowManager
        participant Animation
        participant Window
        participant WindowConfig
    end

    loop approximately 60 frames per second
        KWin->>+Effect: prePaintWindow()
        Effect->>WindowManager: findWindow()
        Effect->>+Animation: update()
        Animation->>+WindowConfig: activeWindowConfig()<br>inactiveWindowConfig()
        WindowConfig-->>-Animation: configs
        Note over Animation: calculates<br>animation
        Animation-)Window: set currentConfig
        Animation-->>-Effect: done
        alt window is animating
            Effect-)EffectWindow: addRepaintFull()
        end
        Note over Effect: adjusts WindowPrePaintData<br>for round corners
        Effect->>+OffscreenEffect: OffscreenEffect::<br>prePaintWindow()
        OffscreenEffect-->>-Effect: done
        Effect-->>-KWin: done prePaint
    end
```

## drawWindow()

```mermaid
sequenceDiagram
    Box KWin
        participant KWin
        participant ShaderManager
        participant OffscreenEffect
    end
    Box kwin4_effect_shapecorners
        participant Effect
        participant WindowManager
        participant Shader
        participant frag as shapecorners(_core).frag
        participant Window
        participant WindowConfig
    end

    loop approximately 60 frames per second
        alt if painting is required
            KWin->>+Effect: drawWindow()
            Effect->>WindowManager: findWindow()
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
            Effect-->>-KWin: done draw
        end
    end
```
