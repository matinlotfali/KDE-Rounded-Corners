
#include "Window.h"
#include <effect/effecthandler.h>
#include "Config.h"
#include "WindowConfig.h"

#if KWIN_EFFECT_API_VERSION >= 237 && KWIN_PLUGIN_VERSION_NUM >= QT_VERSION_CHECK(6, 7, 0)
#include <wayland/surface.h>
#include <window.h>
#endif

ShapeCorners::Window::Window(KWin::EffectWindow *kwindow) :
    w(kwindow), lastAnimationDuration(Config::animationDuration()), currentConfig(WindowConfig::inactiveWindowConfig())
{
#if KWIN_EFFECT_API_VERSION >= 237 && KWIN_PLUGIN_VERSION_NUM >= QT_VERSION_CHECK(6, 7, 0)
    // KWin redraws the window only on damage, so a new border radius has to count as damage.
    connect(w->window(), &KWin::Window::borderRadiusChanged, this, [this] { Q_EMIT w->windowDamaged(w); });
#endif
    connect(Config::self(), &Config::configChanged, this, &Window::configChanged);
    configChanged();
}

bool ShapeCorners::Window::isActive() const { return KWin::effects->activeWindow() == w; }

bool ShapeCorners::Window::hasEffect(const bool isPainting) const
{
    if (!w->expandedGeometry().isValid()) {
        return false;
    }
    if (!(w->isNormalWindow() && Config::includeNormalWindows()) && !(w->isDialog() && Config::includeDialogs()) &&
        !isIncluded) {
        return false;
    }
    if (isExcluded) {
        return false;
    }
    if (!hasRoundCorners() && !hasOutline()) {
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
    if (currentConfig.cornerRadius <= 0) {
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
    isExcluded = false;
    isIncluded = false;
    for (const auto &exclusion: Config::exclusions()) {
        if (w->windowClass().contains(exclusion, Qt::CaseInsensitive) ||
            captionAfterDash().contains(exclusion, Qt::CaseInsensitive)) {
            isExcluded = true;
#ifdef DEBUG_INCLUSIONS
            qDebug() << "ShapeCorners: Excluded window:" << *this;
#endif
            return;
        }
    }
    for (const auto &inclusion: Config::inclusions()) {
        if (w->windowClass().contains(inclusion, Qt::CaseInsensitive) ||
            captionAfterDash().contains(inclusion, Qt::CaseInsensitive)) {
            isIncluded = true;
#ifdef DEBUG_INCLUSIONS
            qDebug() << "ShapeCorners: Included window:" << *this;
#endif
            return;
        }
    }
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

#if KWIN_EFFECT_API_VERSION >= 237 && KWIN_PLUGIN_VERSION_NUM >= QT_VERSION_CHECK(6, 7, 0)
namespace
{
    /**
     * @brief Checks whether a Wayland client asked for background blur through ext-background-effect-v1.
     *
     * KWin stores the protocol's blur region on the window's main surface. An empty region means
     * the client did not request blur (unlike the X11 property, where an empty region covers the
     * whole window), so only a non-empty region is treated as a blur request.
     */
    bool hasClientBlurRegion(const KWin::EffectWindow *kwindow)
    {
        const auto *surface = kwindow->surface();
        return surface != nullptr && !surface->blurRegion().isEmpty();
    }
} // namespace

void ShapeCorners::Window::syncBorderRadius(const bool enabled)
{
    auto *const kwindow = w->window();

    // A closing window's surface is already gone, but KWin still draws its blur until the fade ends.
    const bool wantsBlur          = w->isDeleted() ? m_borderRadiusApplied : hasClientBlurRegion(w);
    const bool wantsRoundedBorder = enabled && hasRoundCorners() && wantsBlur;

    if (!wantsRoundedBorder) {
        if (m_borderRadiusApplied) {
            // Only restore if KWin has not assigned a different radius in the meantime, so a
            // decoration update that happened after ours is not overwritten with a stale value.
            if (kwindow->borderRadius() == m_appliedBorderRadius) {
                kwindow->setBorderRadius(m_savedBorderRadius);
            }
            m_borderRadiusApplied = false;
        }
        return;
    }

    qreal radius = currentConfig.cornerRadius;
    if (Config::useSquircleShape()) {
        // KWin only cuts circles, so this radius makes the circle touch the squircle at the middle of the corner.
        const qreal diagonal = std::lerp(std::sqrt(2.0), std::pow(2.0, 0.25), Config::squircleness());
        radius *= (2.0 + std::sqrt(2.0)) * (1.0 - 1.0 / diagonal);
    }
    const auto target  = KWin::BorderRadius(radius);
    const auto current = kwindow->borderRadius();
    if (!m_borderRadiusApplied) {
        m_savedBorderRadius    = current;
        m_borderRadiusApplied  = true;
    } else if (current != m_appliedBorderRadius) {
        // KWin changed the radius while the effect was active, e.g. a decoration change.
        // Remember the new value as the base to restore later.
        m_savedBorderRadius = current;
    }
    kwindow->setBorderRadius(target);
    m_appliedBorderRadius = target;
}
#endif
