#pragma once

#include <QByteArray>
#include <QElapsedTimer>
#include <QObject>
#include <QProcess>
#include <QString>
#include <QTimer>

namespace ShapeCorners
{
    /**
     * @brief Listens to the music that is playing by running `cava` and exposes its loudness.
     *
     * Cava is started with a generated configuration that prints one line of bar heights per frame to its standard
     * output, so the user's own cava configuration is never touched. The bars are reduced to a smoothed overall
     * level and a smoothed bass level that the animated border effects use to react to the music.
     */
    class Audio final : public QObject
    {
        Q_OBJECT

    public:
        Audio();
        ~Audio() override;

        Audio(const Audio &)            = delete;
        Audio &operator=(const Audio &) = delete;

        /**
         * @brief The running instance, or null while the effect is not loaded.
         */
        static const Audio *current();

        /**
         * @brief Starts or stops cava so it matches the settings.
         * @param enabled True when the music reaction is turned on.
         */
        void setEnabled(bool enabled);

        /// The smoothed loudness of the whole spectrum from 0.0 to 1.0. It is 0.0 while nothing is listening.
        [[nodiscard]]
        float level() const
        {
            return m_level;
        }

        /// The smoothed loudness of the lowest frequencies from 0.0 to 1.0. It is 0.0 while nothing is listening.
        [[nodiscard]]
        float bass() const
        {
            return m_bass;
        }

    private:
        void start();
        void stop();
        void readOutput();
        void onFinished();

        QProcess       m_process;
        QTimer         m_restartTimer;
        QElapsedTimer  m_runTime;
        QByteArray     m_buffer;
        QString        m_configPath;
        bool           m_receiving = false;
        bool           m_enabled = false;
        float          m_level   = 0.F;
        float          m_bass    = 0.F;
    };
} // namespace ShapeCorners
