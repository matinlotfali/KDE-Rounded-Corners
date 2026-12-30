
#include "Window.h"
#include <algorithm>
#include <effect/effecthandler.h>
#if KWIN_EFFECT_API_VERSION >= 237
#include <scene/windowitem.h>
#endif
#include "Config.h"
#include "WindowConfig.h"

ShapeCorners::Window::Window(KWin::EffectWindow *kwindow) :
    w(kwindow), lastAnimationDuration(Config::animationDuration()), currentConfig(WindowConfig::inactiveWindowConfig())
{
    connect(Config::self(), &Config::configChanged, this, &Window::configChanged);
    configChanged();
}

bool ShapeCorners::Window::isActive() const { return KWin::effects->activeWindow() == w; }

ShapeCorners::Window::~Window() = default;

bool ShapeCorners::Window::hasCustomShadow() const
{
    return shadowSelected && !Config::useNativeDecorationShadows() && !w->isFullScreen() && !isMaximized && !isTiled;
}

bool ShapeCorners::Window::expandsShadow() const
{
#if KWIN_EFFECT_API_VERSION >= 237
    return hasCustomShadow() && Config::expandShadow() && (w->isNormalWindow() || w->isDialog()) &&
           !w->isPopupWindow() && !w->isOutline() && !w->isLockScreen();
#else
    return false;
#endif
}

void ShapeCorners::Window::updateShadowPadding()
{
#if KWIN_EFFECT_API_VERSION >= 237
    // 焦点动画期间保持同一纹理尺寸。空子项只扩展场景边界，不改变客户区和输入区域。
    constexpr unsigned maxPadding = 256;
    const auto margin = std::min(maxPadding, std::max(Config::shadowSize(), Config::inactiveShadowSize()));
    if (!expandsShadow() || !margin || w->frameGeometry().isEmpty()) {
        shadowPadding.reset();
        return;
    }
    const qreal pad = margin;
    if (!shadowPadding) {
        const auto required = w->frameGeometry().adjusted(-pad, -pad, pad, pad);
        if (w->expandedGeometry().contains(required)) {
            return;
        }
        shadowPadding = std::make_unique<KWin::Item>(w->windowItem());
    }
    shadowPadding->setPosition(QPointF(-pad, -pad));
    shadowPadding->setSize(w->frameGeometry().size() + QSizeF(2 * pad, 2 * pad));
#endif
}

bool ShapeCorners::Window::hasEffect(const bool isPainting) const
{
    if (!w->expandedGeometry().isValid()) {
        return false;
    }
    if (!hasRoundCorners() && !hasOutline() && !hasCustomShadow()) {
        return false;
    }
    // Paint passes keep windows KWin still draws while they animate out, such as a window being minimized.
    if (!isPainting && !w->isVisible()) {
        return false;
    }
    // Outside paint passes, windows hidden by Show Desktop have no effect.
    if (!isPainting && w->isHiddenByShowDesktop()) {
        return false;
    }
    return true;
}

bool ShapeCorners::Window::hasRoundCorners() const
{
    if (!shapeSelected || currentConfig.cornerRadius <= 0) {
        return false;
    }
    if (w->isFullScreen()) {
        return !Config::disableRoundFullScreen();
    }
    if (isMaximized) {
        return !Config::disableRoundMaximize();
    }
    if (isTiled) {
        return !Config::disableRoundTile();
    }
    return true;
}

bool ShapeCorners::Window::hasOutline() const
{
    if (!shapeSelected) {
        return false;
    }
    if (w->isFullScreen()) {
        return !Config::disableOutlineFullScreen();
    }
    if (isMaximized) {
        return !Config::disableOutlineMaximize();
    }
    if (isTiled) {
        return !Config::disableOutlineTile();
    }
    return true;
}

#ifdef QT_DEBUG
QDebug KWin::operator<<(const QDebug &debug, const EffectWindow &kwindow)
{
    return (debug << kwindow.windowType() << kwindow.windowClass() << kwindow.caption());
}
#endif

void ShapeCorners::Window::configChanged()
{
    const auto matches = [cls = w->windowClass(), caption = captionAfterDash()](const QString &entry) {
        return !entry.isEmpty() &&
               (cls.contains(entry, Qt::CaseInsensitive) || caption.contains(entry, Qt::CaseInsensitive));
    };
    const auto selected = [&](bool normal, bool dialogs, const QStringList &include, const QStringList &exclude) {
        return !std::ranges::any_of(exclude, matches) &&
               ((normal && w->isNormalWindow()) || (dialogs && w->isDialog()) || std::ranges::any_of(include, matches));
    };
    shapeSelected = selected(Config::includeNormalWindows(), Config::includeDialogs(),
                             Config::inclusions(), Config::exclusions());
    shadowSelected = Config::shadowFollowRules()
                         ? shapeSelected
                         : selected(Config::shadowIncludeNormalWindows(), Config::shadowIncludeDialogs(),
                                    Config::shadowInclusions(), Config::shadowExclusions());
#ifdef DEBUG_INCLUSIONS
    qDebug() << "ShapeCorners: shape:" << shapeSelected << "shadow:" << shadowSelected << *this;
#endif
}

QJsonObject ShapeCorners::Window::toJson() const
{
    QJsonObject json;
    json.insert(QStringLiteral("class"), w->windowClass());
    json.insert(QStringLiteral("caption"), w->caption());
    return json;
}

QString ShapeCorners::Window::captionAfterDash() const
{
    const auto sep   = QStringLiteral(" — ");
    const auto index = w->caption().indexOf(sep);
    if (index == -1) {
        return w->caption();
    }
    return w->caption().mid(index + sep.size());
}
