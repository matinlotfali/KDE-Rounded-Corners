
#include "Audio.h"
#include <QCoreApplication>
#include <QDebug>
#include <QFile>
#include <QStandardPaths>
#include <algorithm>
#include "Config.h"

namespace
{
    constexpr int   BassBars      = 3;
    constexpr float MaxRange      = 1000.F;
    constexpr float LevelGain     = 2.0F; // Averages over all bars sit low, so scale them up to fill the range.
    constexpr float ReleasePerFrame = 0.88F; // The level falls to this fraction each frame (cava sends 60 per second).

    ShapeCorners::Audio *instance = nullptr;

    /// The cava configuration: one ASCII line of bar heights per frame on standard output, nothing else.
    QByteArray cavaConfig()
    {
        return QByteArrayLiteral("[general]\n"
                                 "bars = 16\n"
                                 "framerate = 60\n"
                                 "[input]\n"
                                 "method = pulse\n"
                                 "source = auto\n"
                                 "[output]\n"
                                 "method = raw\n"
                                 "raw_target = /dev/stdout\n"
                                 "data_format = ascii\n"
                                 "ascii_max_range = 1000\n"
                                 "bar_delimiter = 59\n"
                                 "frame_delimiter = 10\n");
    }
} // namespace

ShapeCorners::Audio::Audio()
{
    instance = this;

    m_restartTimer.setSingleShot(true);
    m_restartTimer.setInterval(5000);
    connect(&m_restartTimer, &QTimer::timeout, this, [this] {
        if (m_enabled) {
            start();
        }
    });
    connect(&m_process, &QProcess::readyReadStandardOutput, this, &Audio::readOutput);
    connect(&m_process, &QProcess::finished, this, &Audio::onFinished);
    connect(&m_process, &QProcess::errorOccurred, this, [this](const QProcess::ProcessError error) {
        if (error == QProcess::FailedToStart) {
            qWarning() << "ShapeCorners: cava could not be started. Is it installed?";
            m_level = m_bass = 0.F;
        }
    });
}

ShapeCorners::Audio::~Audio()
{
    m_enabled = false;
    stop();
    instance = nullptr;
}

const ShapeCorners::Audio *ShapeCorners::Audio::current() { return instance; }

void ShapeCorners::Audio::setEnabled(const bool enabled)
{
    if (enabled == m_enabled) {
        return;
    }
    m_enabled = enabled;
    if (enabled) {
        start();
    } else {
        stop();
    }
}

void ShapeCorners::Audio::start()
{
    if (m_process.state() != QProcess::NotRunning) {
        return;
    }
    const auto executable = QStandardPaths::findExecutable(QStringLiteral("cava"));
    if (executable.isEmpty()) {
        qWarning() << "ShapeCorners: cava was not found in PATH, so the effects cannot react to music.";
        return;
    }

    m_configPath = QStandardPaths::writableLocation(QStandardPaths::TempLocation) +
                   QStringLiteral("/shapecorners-cava-%1.conf").arg(QCoreApplication::applicationPid());
    QFile file(m_configPath);
    if (!file.open(QIODevice::WriteOnly | QIODevice::Truncate) || file.write(cavaConfig()) < 0) {
        qWarning() << "ShapeCorners: could not write the cava configuration to" << m_configPath;
        return;
    }
    file.close();

    m_buffer.clear();
    m_receiving = false;
    m_runTime.start();
    m_process.setProgram(executable);
    m_process.setArguments({QStringLiteral("-p"), m_configPath});
    m_process.setStandardErrorFile(QProcess::nullDevice());
    m_process.start();
    qInfo() << "ShapeCorners: listening to music through" << executable;
}

void ShapeCorners::Audio::stop()
{
    m_restartTimer.stop();
    if (m_process.state() != QProcess::NotRunning) {
        m_process.terminate();
        if (!m_process.waitForFinished(500)) {
            m_process.kill();
            m_process.waitForFinished(500);
        }
    }
    if (!m_configPath.isEmpty()) {
        QFile::remove(m_configPath);
        m_configPath.clear();
    }
    m_level = m_bass = 0.F;
}

void ShapeCorners::Audio::onFinished()
{
    m_level = m_bass = 0.F;
    if (!m_enabled) {
        return;
    }
    // Cava that quits right away has a problem that a restart would not fix, such as a missing audio source.
    if (m_runTime.elapsed() < 2000) {
        qWarning() << "ShapeCorners: cava quit right after it started (exit code" << m_process.exitCode()
                   << "). Check that your audio setup works with cava.";
        return;
    }
    m_restartTimer.start();
}

void ShapeCorners::Audio::readOutput()
{
    m_buffer += m_process.readAllStandardOutput();

    // Only the newest complete frame matters; older ones are already out of date.
    const auto end = m_buffer.lastIndexOf('\n');
    if (end < 0) {
        return;
    }
    const auto start = (end > 0) ? m_buffer.lastIndexOf('\n', end - 1) : -1;
    const auto line  = m_buffer.mid(start + 1, end - start - 1);
    m_buffer.remove(0, end + 1);

    const auto bars = line.split(';');
    float      sum  = 0.F;
    float      bass = 0.F;
    int        n    = 0;
    for (const auto &bar: bars) {
        bool      ok    = false;
        const int value = bar.trimmed().toInt(&ok);
        if (!ok) {
            continue;
        }
        sum += static_cast<float>(value);
        if (n < BassBars) {
            bass += static_cast<float>(value);
        }
        ++n;
    }
    if (n == 0) {
        return;
    }
    if (!m_receiving) {
        m_receiving = true;
        qInfo() << "ShapeCorners: receiving audio data from cava.";
    }

    const auto sensitivity = static_cast<float>(Config::audioSensitivity());
    const float newLevel   = std::clamp(sum / (static_cast<float>(n) * MaxRange) * sensitivity * LevelGain, 0.F, 1.F);
    const float newBass    = std::clamp(bass / (static_cast<float>(std::min(n, BassBars)) * MaxRange) * sensitivity, 0.F, 1.F);

    // Rise at once and fall slowly, so beats punch in and fade out instead of flickering.
    m_level = std::max(newLevel, m_level * ReleasePerFrame);
    m_bass  = std::max(newBass, m_bass * ReleasePerFrame);
}
