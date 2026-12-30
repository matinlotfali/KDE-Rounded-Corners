# KDE-Rounded-Corners Sequence Diagram

## prePaintWindow()

```mermaid
---
config:
  sequence:
    boxMargin: 20
    actorMargin: 70
---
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
        Effect->>Window: updateShadowPadding()
        Effect->>+Animation: update()
        Animation->>+WindowConfig: activeWindowConfig()<br>inactiveWindowConfig()
        WindowConfig-->>-Animation: configs
        Note over Animation: calculates<br>animation
        Animation-)Window: set currentConfig
        Animation-->>-Effect:
        alt window is animating
            Effect-)EffectWindow: addRepaintFull()
        end
        Note over Effect: adjusts WindowPrePaintData<br>for round corners
        Effect->>+OffscreenEffect: OffscreenEffect::<br>prePaintWindow()
        OffscreenEffect-->>-Effect:
        Effect-->>-KWin:
    end
```

## drawWindow()

```mermaid
---
config:
  sequence:
    boxMargin: 20
    actorMargin: 70
---
sequenceDiagram
    Box KWin
        participant KWin
        participant EffectWindow
        participant ShaderManager
        participant OffscreenEffect
    end
    Box kwin4_effect_shapecorners
        participant Effect
        participant WindowManager
        participant Shader
        participant vert as shapecorners_edges.vert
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
            frag-->>-Shader:
            Shader-->>-Effect:
            Effect->>+OffscreenEffect: OffscreenEffect::<br>drawWindow()
            OffscreenEffect->>+ShaderManager: render window
            opt SkipTransparentEdges && supportsEdgeSampling()
                ShaderManager->>vert: allEdgesTransparent()
                vert-->>frag: transparentEdges
            end
            par parallel render each pixel
                ShaderManager->>+frag: render shader
                frag-->>-ShaderManager:
            end
            ShaderManager-->>-OffscreenEffect:
            OffscreenEffect-->>-Effect:
            Effect->>+Shader: Unbind()
            Shader-)ShaderManager: popShader()
            Shader-->>-Effect:
            Effect-->>-KWin:
        end
        KWin->>+Effect: postPaintScreen()
        Effect-)EffectWindow: addRepaintFull()<br>for each animating window
        Effect-->>-KWin:
    end
```
