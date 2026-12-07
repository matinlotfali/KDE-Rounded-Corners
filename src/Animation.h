//
// Created by matin on 8/3/25.
//

#pragma once

#include <QPointer>

namespace ShapeCorners
{
    class Window;
    /**
     * @brief Manages animation state and configuration for window corner effects.
     *
     * Handles the transition between active and inactive window configurations,
     * updating animation progress and responding to window activation changes.
     */
    class Animation
    {
    public:
        /**
         * @brief Initializes the animation state.
         */
        Animation();

        /**
         * @brief Updates the animation state and interpolates configurations.
         * @param window The Window object to update.
         * Should be called regularly to progress the animation.
         */
        void update(Window &window);

        /**
         * @brief Handles changes to the active window.
         * @param window The newly activated managed window. Null if no managed window is active.
         */
        void setActiveWindowChanged(Window *window);

    private:
        /// Pointer to the current active window.
        /// QPointer automatically becomes null when the Window is deleted.
        QPointer<Window> currentActiveWindow;

        /// Pointer to the last active window.
        /// QPointer automatically becomes null when the Window is deleted.
        QPointer<Window> lastActiveWindow;
    };
} // namespace ShapeCorners
