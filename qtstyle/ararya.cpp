// "Ararya", a Qt style: Breeze with Material 3 shapes for everything that can be selected.
// Dolphin's sidebar gets tall rows with a pill, files get large round corners.
// Colors come from the palette, so every theme works.
#include <QApplication>
#include <QEvent>
#include <QListView>
#include <QMenu>
#include <QPainter>
#include <QPainterPath>
#include <QProxyStyle>
#include <QStyleFactory>
#include <QStyleOption>
#include <QStylePlugin>
#include <QTimer>
#include <QWidget>

#include <QtMath>
#include "vlc.h"

static bool isPlaces(const QWidget *w)
{
    for (; w; w = w->parentWidget())
        if (w->inherits("KFilePlacesView")) return true;
    return false;
}

static bool isFiles(const QWidget *w)
{
    for (; w; w = w->parentWidget())
        if (w->inherits("KItemListContainer")) return true;
    return false;
}

class Ararya : public QProxyStyle
{
public:
    explicit Ararya(QStyle *base) : QProxyStyle(base) {}

    // tall things get large corners, rows become pills
    static qreal corner(const QRectF &r) { return r.height() > 56 ? 20 : r.height() / 2; }

    void drawPrimitive(PrimitiveElement e, const QStyleOption *o, QPainter *p, const QWidget *w) const override
    {
        if (e == PE_PanelItemViewItem) {
            const auto *v = qstyleoption_cast<const QStyleOptionViewItem *>(o);
            if (!v) return QProxyStyle::drawPrimitive(e, o, p, w);
            const QWidget *owner = w ? w : v->widget;
            const bool places = isPlaces(owner);
            const bool on = v->state & State_Selected, over = (v->state & State_MouseOver) && (v->state & State_Enabled);
            // whole rows are drawn cell by cell in tables; leave those to Breeze
            if (!places && v->viewItemPosition != QStyleOptionViewItem::OnlyOne && v->viewItemPosition != QStyleOptionViewItem::Invalid) return QProxyStyle::drawPrimitive(e, o, p, w);
            const QRectF r = QRectF(v->rect).adjusted(0.5, places ? 1.5 : 0.5, -0.5, places ? -1.5 : -0.5);
            p->save();
            p->setRenderHint(QPainter::Antialiasing);
            p->setPen(Qt::NoPen);
            if (v->backgroundBrush.style() != Qt::NoBrush) { p->setBrush(v->backgroundBrush); p->drawRoundedRect(r, corner(r), corner(r)); }
            if (on || over) {
                const auto group = !(v->state & State_Enabled) ? QPalette::Disabled : v->state & State_Active ? QPalette::Active : QPalette::Inactive;
                QColor c = on ? v->palette.color(group, QPalette::Highlight) : v->palette.color(QPalette::Text);
                if (!on) c.setAlphaF(0.08f);
                else if (over) c = c.lighter(112);
                p->setBrush(c);
                p->drawRoundedRect(r, corner(r), corner(r));
            }
            p->restore();
            if (places) {
                // The sidebar puts its icon 4 px from the edge. Move what it draws next into the pill;
                // it restores the painter itself, and the option is its own copy.
                p->translate(inset, 0);
                const_cast<QStyleOptionViewItem *>(v)->rect.setWidth(v->rect.width() - 2 * inset);
            }
            return;
        }
        if (e == PE_FrameFocusRect) {
            const QRectF r = QRectF(o->rect).adjusted(1, 1, -1, -1);
            if (r.height() > 56 && r.width() > 56) {
                if (!(o->state & State_KeyboardFocusChange) && isFiles(w)) return;      // a file only gets a ring from the keyboard
                p->save();
                p->setRenderHint(QPainter::Antialiasing);
                p->setBrush(Qt::NoBrush);
                p->setPen(QPen(o->palette.color(QPalette::Highlight), 1.5));
                p->drawRoundedRect(r, corner(r), corner(r));
                p->restore();
                return;
            }
        }
        QProxyStyle::drawPrimitive(e, o, p, w);
    }

    QSize sizeFromContents(ContentsType t, const QStyleOption *o, const QSize &s, const QWidget *w) const override
    {
        QSize r = QProxyStyle::sizeFromContents(t, o, s, w);
        if (t == CT_ItemViewItem && isPlaces(w)) r.setHeight(qMax(r.height(), 42));
        return r;
    }

    int pixelMetric(PixelMetric m, const QStyleOption *o = nullptr, const QWidget *w = nullptr) const override
    {
        // the pictures in menus are as large as the text is high
        if (m == PM_SmallIconSize && w && !VlcLook::here() && (qobject_cast<const QMenu *>(w) || (w->parentWidget() && qobject_cast<const QMenu *>(w->window())))) return 20;
        return QProxyStyle::pixelMetric(m, o, w);
    }

    using QProxyStyle::polish;
    using QProxyStyle::unpolish;

    void polish(QWidget *w) override
    {
        QProxyStyle::polish(w);
        if (VlcLook::here()) { if (!vlc) vlc = new VlcLook(const_cast<Ararya *>(this)); vlc->polish(w); return; }
        // menus and tips have round corners, so what is behind them must show there
        if (qobject_cast<QMenu *>(w) || w->inherits("QTipLabel")) { w->setAttribute(Qt::WA_TranslucentBackground); return; }
        if (w->inherits("DolphinMainWindow")) { qApp->removeEventFilter(this); qApp->installEventFilter(this); QTimer::singleShot(0, this, [this] { quiet(); }); return; }
        if (!w->inherits("KFilePlacesView")) return;
        w->removeEventFilter(this);
        w->installEventFilter(this);
        later(w);
    }

    void unpolish(QWidget *w) override
    {
        if (w->inherits("KFilePlacesView")) w->removeEventFilter(this);
        QProxyStyle::unpolish(w);
    }

    bool eventFilter(QObject *o, QEvent *e) override
    {
        const auto t = e->type();
        if (o == qApp) {
            if (t == QEvent::ApplicationPaletteChange) QTimer::singleShot(0, this, [this] { quiet(); });
            return false;
        }
        if (t == QEvent::Show || t == QEvent::Resize || t == QEvent::FontChange || t == QEvent::StyleChange) later(static_cast<QWidget *>(o));
        return QProxyStyle::eventFilter(o, e);
    }

private:
    // Dolphin: what is selected gets a soft tone of the accent instead of the full color, so a thumbnail stays the main thing.
    // Dolphin takes these colors from the palette of the app, and sets that itself when the theme changes.
    void quiet()
    {
        QPalette p = QGuiApplication::palette();
        const QColor base = p.color(QPalette::Base), a = p.color(QPalette::Active, QPalette::Highlight);
        if (a == soft) return;
        const auto mix = [&](qreal t) { return QColor::fromRgbF(base.redF() + (a.redF() - base.redF()) * t, base.greenF() + (a.greenF() - base.greenF()) * t, base.blueF() + (a.blueF() - base.blueF()) * t); };
        for (auto g : {QPalette::Active, QPalette::Inactive}) {
#if QT_VERSION >= QT_VERSION_CHECK(6, 6, 0)
            p.setColor(g, QPalette::Accent, a);         // folders keep the full color
#endif
            p.setColor(g, QPalette::Highlight, mix(g == QPalette::Active ? 0.36 : 0.22));
            p.setColor(g, QPalette::HighlightedText, p.color(QPalette::Text));
        }
        soft = p.color(QPalette::Active, QPalette::Highlight);
        QApplication::setPalette(p);
    }
    QColor soft;

    // after the view has laid itself out
    void later(QWidget *w) const
    {
        QTimer::singleShot(0, w, [this, w] { if (auto *v = qobject_cast<QListView *>(w)) fit(v); });
    }

    // The sidebar can not get narrower than its longest name
    void fit(QListView *v) const
    {
        const auto *m = v->model();
        if (!m) return;
        if (v->property("araryaModel").value<quintptr>() != quintptr(m)) {
            v->setProperty("araryaModel", QVariant::fromValue(quintptr(m)));
            const auto again = [v] { QEvent e(QEvent::StyleChange); QCoreApplication::sendEvent(v, &e); };
            connect(m, &QAbstractItemModel::rowsInserted, v, again);
            connect(m, &QAbstractItemModel::rowsRemoved, v, again);
            connect(m, &QAbstractItemModel::modelReset, v, again);
            connect(m, &QAbstractItemModel::dataChanged, v, again);
        }
        int text = 0;
        for (int i = 0; i < m->rowCount(); ++i)
            if (!v->isRowHidden(i)) text = qMax(text, v->fontMetrics().horizontalAdvance(m->index(i, 0).data().toString()));
        // as KFilePlacesView lays out a row: 4 px around the icon, the text and the eject button
        const int icon = v->iconSize().isValid() ? v->iconSize().width() : 22, eject = pixelMetric(PM_SmallIconSize, nullptr, v);
        const int width = text + 2 + icon + eject + 4 * 4 + 2 * inset + v->width() - v->viewport()->width();
        if (v->minimumWidth() != width) v->setMinimumWidth(width);
    }

    VlcLook *vlc = nullptr;
    static constexpr int inset = 10;
};

class Plugin : public QStylePlugin
{
    Q_OBJECT
    Q_PLUGIN_METADATA(IID QStyleFactoryInterface_iid FILE "ararya.json")
public:
    QStyle *create(const QString &key) override
    {
        if (key.compare(QLatin1String("ararya"), Qt::CaseInsensitive) != 0) return nullptr;
        QStyle *base = QStyleFactory::create(QStringLiteral("Breeze"));
        return new Ararya(base ? base : QStyleFactory::create(QStringLiteral("Fusion")));
    }
};

#include "ararya.moc"
#include "vlc.moc"
