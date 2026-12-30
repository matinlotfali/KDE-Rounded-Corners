#include <KCModule>
#include <KPluginFactory>
#include <KPluginMetaData>
#include <QApplication>
#include <QCheckBox>
#include <QComboBox>
#include <QDir>
#include <QLabel>
#include <QListWidget>
#include <QPushButton>
#include <QRadioButton>
#include <QTableWidget>
#include <QTemporaryDir>
#include <memory>

int main(int argc, char **argv)
{
    // 使用空配置并断开会话总线，测试保存时不触发当前桌面的特效重载。
    QTemporaryDir state(QDir::current().filePath(QStringLiteral("shadow-test-XXXXXX")));
    if (!state.isValid() || argc != 2) {
        qFatal("Expected the settings module path and a writable test directory");
    }
    qputenv("XDG_CONFIG_HOME", state.path().toUtf8());
    qputenv("XDG_CONFIG_DIRS", state.path().toUtf8());
    qputenv("DBUS_SESSION_BUS_ADDRESS", QStringLiteral("unix:path=%1/unused").arg(state.path()).toUtf8());
    qputenv("QT_QPA_PLATFORM", "offscreen");
    QApplication app(argc, argv);
    const KPluginMetaData meta(QString::fromLocal8Bit(argv[1]));
    const auto result = KPluginFactory::instantiatePlugin<KCModule>(meta);
    if (!result) {
        qFatal("Cannot load settings: %s", qPrintable(result.errorString));
    }
    std::unique_ptr<KCModule> module(result.plugin);
    module->load();
    auto *form = module->widget();
    auto *linked = form->findChild<QCheckBox *>(QStringLiteral("kcfg_ShadowFollowRules"));
    auto *extend = form->findChild<QCheckBox *>(QStringLiteral("kcfg_ExpandShadow"));
    auto *skipEdges = form->findChild<QCheckBox *>(QStringLiteral("kcfg_SkipTransparentEdges"));
    auto *notice = form->findChild<QLabel *>(QStringLiteral("edgeSamplingNotice"));
    auto *target = form->findChild<QComboBox *>(QStringLiteral("ruleTarget"));
    auto *shadow = form->findChild<QListWidget *>(QStringLiteral("ShadowExclusionList"));
    auto *shape = form->findChild<QListWidget *>(QStringLiteral("ExclusionList"));
    auto *table = form->findChild<QTableWidget *>(QStringLiteral("currentWindowList"));
    auto *normal = form->findChild<QCheckBox *>(QStringLiteral("kcfg_ShadowIncludeNormalWindows"));
    if (!linked || !extend || !target || !shadow || !shape || !table || !normal ||
        !linked->isChecked() || target->isEnabled() || extend->isEnabled()) {
        qFatal("Invalid default shadow controls");
    }
    if (!skipEdges || !notice || skipEdges->isChecked() || skipEdges->isEnabled() || !notice->isHidden()) {
        qFatal("Invalid transparent edge defaults");
    }
    form->findChild<QRadioButton *>(QStringLiteral("UseCustomShadows"))->click();
    if (!extend->isEnabled() || !extend->isChecked()) {
        qFatal("Custom shadows failed to enable extension");
    }
    extend->click();
    skipEdges->click();
    app.processEvents();
    if (!skipEdges->isChecked() || notice->isHidden() || notice->text().isEmpty()) {
        qFatal("Expected a warning when KWin is unreachable");
    }
    skipEdges->click();
    if (!notice->isHidden()) {
        qFatal("Stale warning after disabling the option");
    }
    skipEdges->click();
    linked->click();
    target->setCurrentIndex(1);
    normal->click();
    table->setRowCount(1);
    table->setItem(0, 0, new QTableWidgetItem(QStringLiteral("sample")));
    table->setCurrentCell(0, 0);
    auto *exclude = form->findChild<QPushButton *>(QStringLiteral("excludeButton"));
    exclude->click();
    exclude->click();
    if (!target->isEnabled() || shadow->isHidden() || !shape->isHidden() || shadow->count() != 1 || shape->count()) {
        qFatal("Shadow exclusions leaked into shape rules");
    }
    module->save();
    shadow->clear();
    skipEdges->click();
    module->load();
    if (!skipEdges->isChecked() || !skipEdges->isEnabled() || notice->isHidden()) {
        qFatal("Transparent edge setting failed to reload");
    }
    if (linked->isChecked() || normal->isChecked() || shadow->count() != 1 || !extend->isEnabled() || extend->isChecked()) {
        qFatal("Shadow rules did not survive save and reload");
    }
    linked->click();
    if (target->currentIndex() != 0 || target->isEnabled() || !shadow->isHidden() || shape->isHidden()) {
        qFatal("Relinking did not restore shape rules");
    }
    exclude->click();
    module->save();
    module->load();
    if (!linked->isChecked() || shadow->count() != 1 || shape->count() != 1) {
        qFatal("Shared rules overwrote the saved independent rules");
    }
    module->defaults();
    if (skipEdges->isChecked() || !notice->isHidden()) {
        qFatal("Transparent edge defaults did not clear the warning");
    }
    if (!linked->isChecked() || !normal->isChecked() || shadow->count() || shape->count() || !extend->isChecked()) {
        qFatal("Defaults failed to reset shadow settings");
    }
    return 0;
}
