// What Qt 5 calls differently. VLC still comes with Qt 5 on some distributions.
#pragma once
#include <QApplication>
#include <QFont>
#include <QFontDatabase>
#include <QIcon>
#include <QLabel>
#include <QPalette>

inline QPixmap iconPixmap(const QIcon &i, const QSize &s)
{
#if QT_VERSION >= QT_VERSION_CHECK(6, 0, 0)
    return i.pixmap(s, 1.0, QIcon::Normal, QIcon::Off);
#else
    return i.pixmap(s, QIcon::Normal, QIcon::Off);
#endif
}
inline QPixmap labelPixmap(const QLabel *l)
{
#if QT_VERSION >= QT_VERSION_CHECK(6, 0, 0)
    return l->pixmap();
#else
    return l->pixmap(Qt::ReturnByValue);
#endif
}
inline bool hasFamily(const QString &name)
{
#if QT_VERSION >= QT_VERSION_CHECK(6, 0, 0)
    return QFontDatabase::hasFamily(name);
#else
    return QFontDatabase().hasFamily(name);
#endif
}
// Qt 5 knows no axes of variable fonts: symbols stay outlined there
inline void axis(QFont &f, const char *tag, float value)
{
#if QT_VERSION >= QT_VERSION_CHECK(6, 7, 0)
    if (const auto t = QFont::Tag::fromString(QLatin1String(tag))) f.setVariableAxis(*t, value);
#else
    Q_UNUSED(f) Q_UNUSED(tag) Q_UNUSED(value)
#endif
}
