#pragma once

#include <QCheckBox>
#include <QPainter>
#include <QToolButton>
#include <QToolTip>

namespace ShapeCorners
{
inline void setupShadowHelp(QCheckBox *option, QToolButton *button)
{
    QPixmap pixmap(64, 64);
    pixmap.fill(Qt::transparent);
    QPainter painter(&pixmap);
    painter.setRenderHint(QPainter::Antialiasing);
    painter.setWindow(0, 0, 16, 16);
    const QColor gray(128, 128, 128);
    painter.setPen(QPen(gray, 1.25));
    painter.drawEllipse(QPointF(8, 8), 6.5, 6.5);
    painter.setPen(QPen(gray, 1.6, Qt::SolidLine, Qt::RoundCap));
    painter.drawLine(QPointF(8, 4.5), QPointF(8, 8.5));
    painter.drawPoint(QPointF(8, 11.5));
    painter.end();
    button->setIcon(QIcon(pixmap));

    button->setAccessibleName(option->text());
    button->setAccessibleDescription(option->toolTip());
    const QString tip = QStringLiteral("<qt>%1</qt>").arg(option->toolTip().toHtmlEscaped());
    option->setToolTip(tip);
    button->setToolTip(tip);
    QObject::connect(button, &QToolButton::clicked, button, [button] {
        QToolTip::showText(button->mapToGlobal(QPoint(0, button->height())), button->toolTip(), button);
    });
}
} // namespace ShapeCorners
