// VLC in Material 3: the controls are painted by us, VLC keeps doing the work.
// Its widgets are found by class name, its icons by comparing them with the ones it carries.
#pragma once
#include <QAbstractSlider>
#include <QApplication>
#include <QBoxLayout>
#include <QDateTime>
#include <QEnterEvent>
#include <QFontDatabase>
#include <QGuiApplication>
#include <QHash>
#include <QLabel>
#include <QGridLayout>
#include <QLayout>
#include <QMainWindow>
#include <QMenu>
#include <QMenuBar>
#include <QPropertyAnimation>
#include <QSlider>
#include <QSplitter>
#include <QStyleOptionSlider>
#include <QTimer>
#include <QToolButton>
#include <QTreeWidget>
#include <QVariantAnimation>

class VlcLook : public QObject
{
    Q_OBJECT
public:
    using QObject::QObject;

    static bool here() { static const bool is = QCoreApplication::applicationName() == QLatin1String("vlc") || QCoreApplication::applicationFilePath().endsWith(QLatin1String("/vlc")); return is; }

    void polish(QWidget *w)
    {
        sheet();
        if (auto *b = qobject_cast<QToolButton *>(w); b && inBar(w)) {
            const bool play = w->inherits("PlayButton"), full = !!up(w, "FullscreenControllerWidget");
            b->setFixedSize(play ? 84 : 48, full ? 42 : 48);
            b->setCursor(Qt::PointingHandCursor);
            b->setAttribute(Qt::WA_Hover);
            b->setAutoRaise(true);
        } else if (auto *b = qobject_cast<QToolButton *>(w); b && w->parentWidget() && w->parentWidget()->inherits("SPrefsCatList")) {
            // the pages of the settings, in the order VLC has them
            static const char *const pages[] = {"palette", "volume_up", "movie", "subtitles", "memory", "keyboard"};
            const auto n = w->parentWidget()->findChildren<QToolButton *>(QString(), Qt::FindDirectChildrenOnly).indexOf(b);
            if (n < 0 || n > 5) return;
            b->setProperty("araryaSign", QLatin1String(pages[n]));
            b->setMinimumSize(104, 84); b->setCursor(Qt::PointingHandCursor); b->setAttribute(Qt::WA_Hover);
        } else if (w->inherits("SeekSlider")) w->setFixedHeight(28);
        else if (w->inherits("SoundSlider")) w->setFixedSize(112, 28);
        else if (qobject_cast<QLabel *>(w) && w->parentWidget() && w->parentWidget()->inherits("SoundWidget")) w->setFixedSize(36, 36);
        else if (w->inherits("SoundWidget")) {
            // speaker and slider in one container, as high as the buttons
            w->setFixedSize(36 + 112 + 34, up(w, "FullscreenControllerWidget") ? 42 : 48);
            if (auto *l = w->layout()) {
                l->setContentsMargins(8, 0, 18, 0); l->setSpacing(8);
                for (int i = 0; i < l->count(); ++i) l->itemAt(i)->setAlignment(Qt::AlignVCenter);
            }
        } else if (auto *l = qobject_cast<QLabel *>(w); l && w->inherits("SpeedLabel")) {
            l->setFixedSize(72, up(w, "FullscreenControllerWidget") ? 42 : 48); l->setAlignment(Qt::AlignCenter); l->setCursor(Qt::PointingHandCursor);
        }
        else if (w->inherits("FullscreenControllerWidget")) {
            if (!w->testAttribute(Qt::WA_WState_Created)) w->setAttribute(Qt::WA_TranslucentBackground);
            if (w->layout()) w->layout()->setContentsMargins(18, 8, 18, 10);
            bars(w);
        } else if (w->inherits("ControlsWidget") || w->inherits("InputControlsWidget")) {
            // together they are one card with round corners
            const bool foot = w->inherits("ControlsWidget");
            if (w->layout()) w->layout()->setContentsMargins(28, foot ? 4 : 12, 28, foot ? 22 : 0);
            bars(w);
        } else if (auto *t = qobject_cast<QTreeWidget *>(w); t && w->inherits("PLSelector")) {
            t->setIconSize(QSize(20, 20)); t->setIndentation(0); t->setFrameShape(QFrame::NoFrame);
            t->viewport()->removeEventFilter(this); t->viewport()->installEventFilter(this);
            t->setMinimumWidth(200);
            places(t);
            if (!t->property("araryaSeen").toBool()) { t->setProperty("araryaSeen", true); connect(t->model(), &QAbstractItemModel::rowsInserted, this, [this, t] { places(t); }, Qt::QueuedConnection); }
            return;
        } else if (auto *v = qobject_cast<QTreeView *>(w); v && w->inherits("PlTreeView")) {
            v->setFrameShape(QFrame::NoFrame); v->setIndentation(12); v->setAlternatingRowColors(false);
            v->viewport()->removeEventFilter(this); v->viewport()->installEventFilter(this);
            return;
        } else if (w->inherits("PlaylistWidget")) {
            // room around the title, the search field and the two cards
            if (auto *g = qobject_cast<QGridLayout *>(w->layout())) { g->setContentsMargins(14, 14, 14, 6); g->setVerticalSpacing(12); g->setHorizontalSpacing(10); }
        } else if (w->inherits("LocationBar")) {
            QFont f = w->font(); f.setPixelSize(21); f.setWeight(QFont::Bold); w->setFont(f); w->setFixedHeight(42);
            return;
        } else if (w->inherits("SearchLineEdit") && up(w, "PlaylistWidget")) {
            w->setMinimumSize(120, 42); w->setMaximumWidth(300);
            return;
        } else if (qobject_cast<QToolButton *>(w) && w->parentWidget() && w->parentWidget()->inherits("PlaylistWidget")) {
            w->setFixedSize(42, 42); w->setProperty("araryaSign", QStringLiteral("view_list")); w->setCursor(Qt::PointingHandCursor); w->setAttribute(Qt::WA_Hover);
        } else if (auto *m = qobject_cast<QMainWindow *>(w); m && w->inherits("MainInterface")) {
            QTimer::singleShot(0, m, [this, m] { menu(m); });
            m->setMinimumSize(300, 220);
            return;
        } else if (!w->inherits("BackgroundWidget") && !w->inherits("CoverArtLabel")) return;
        w->removeEventFilter(this);
        w->installEventFilter(this);
    }

    bool eventFilter(QObject *o, QEvent *e) override
    {
        auto *w = static_cast<QWidget *>(o);
        switch (e->type()) {
        case QEvent::Enter: case QEvent::HoverEnter: glide(w, 1); break;
        case QEvent::Leave: case QEvent::HoverLeave: glide(w, 0); break;
        case QEvent::MouseButtonPress: hold(w, 1); break;
        case QEvent::MouseButtonRelease: hold(w, 0); break;
        case QEvent::Paint: return paint(w);
        case QEvent::Resize: case QEvent::Show: case QEvent::LayoutRequest:
            if (w->inherits("ControlsWidget") || w->inherits("FullscreenControllerWidget")) later(w, [this, w] { fit(w); });
            else if (w->inherits("PlaylistWidget")) later(w, [w] { page(w); });
            break;
        default: break;
        }
        return false;
    }

private:
    static const QWidget *up(const QWidget *w, const char *name) { for (; w; w = w->parentWidget()) if (w->inherits(name)) return w; return nullptr; }
    // once per turn of the event loop is enough
    template <typename F> static void later(QWidget *w, F f)
    {
        if (w->property("araryaWait").toBool()) return;
        w->setProperty("araryaWait", true);
        QTimer::singleShot(0, w, [w, f] { f(); w->setProperty("araryaWait", false); });
    }

    // A narrow window keeps what matters most. What goes is still in the menu, and returns with the room.
    void fit(QWidget *bar)
    {
        const bool full = bar->inherits("FullscreenControllerWidget");
        if (!full) { bar->setMinimumWidth(230); if (bar->parentWidget() && bar->parentWidget()->layout()) bar->parentWidget()->layout()->invalidate(); }
        struct Part { QWidget *w; int wide; int slim; int order; };      // order: who goes first, 0 stays
        QList<Part> parts;
        for (QWidget *k : bar->findChildren<QWidget *>()) {
            if (up(k, "InputControlsWidget")) continue;
            if (k->isHidden() && !k->property("araryaGone").toBool()) continue;                       // VLC does not want it now
            if (k->parentWidget() != bar && !k->parentWidget()->isVisibleTo(bar)) continue;
            if (k->inherits("SoundWidget")) { parts << Part{k, 182, 48, 5}; continue; }
            if (k->inherits("SpeedLabel")) { parts << Part{k, 72, 0, 1}; continue; }
            auto *b = qobject_cast<QToolButton *>(k);
            if (!b || up(b->parentWidget(), "SoundWidget")) continue;
            if (b->inherits("PlayButton")) { parts << Part{b, 84, 64, 4}; continue; }
            QString n = b->property("araryaRole").toString();
            if (n.isEmpty()) { n = b->property("araryaSign").toString(); if (n.isEmpty()) n = sign(nameOf(b->icon())); if (!n.isEmpty()) b->setProperty("araryaRole", n); }
            static const QHash<QString, int> first{{"photo_camera", 2}, {"shuffle", 3}, {"repeat", 3}, {"repeat_one", 3}, {"stop", 6}, {"tune", 7}, {"queue_music", 8}, {"skip_previous", 10}, {"skip_next", 10}, {"fullscreen", 9}, {"fullscreen_exit", 0}, {"more_vert", 0}};
            parts << Part{b, 48, 0, first.value(n, 3)};
        }
        const int side = full ? 18 : bar->width() < 560 ? 18 : 28, room = bar->width() - 2 * side - (full ? 12 : 24);
        int need = 0;
        for (const Part &p : parts) need += p.wide + 3;
        int cut = 0;
        while (need > room && cut < 10) { ++cut; for (const Part &p : parts) if (p.order == cut) need -= p.slim ? p.wide - p.slim : p.wide + 3; }
        const int high = full ? 42 : 48;
        for (const Part &p : parts) {
            const bool small = p.order && p.order <= cut, gone = small && !p.slim;
            const int wide = small && p.slim ? p.slim : p.wide;
            if (p.w->width() != wide || p.w->height() != high || p.w->minimumWidth() != wide) p.w->setFixedSize(wide, high);
            if (p.w->isHidden() != gone) { p.w->setProperty("araryaGone", gone); p.w->setHidden(gone); }
            if (p.w->inherits("SoundWidget")) {
                for (QWidget *s : p.w->findChildren<QWidget *>()) if (s->inherits("SoundSlider") && s->isHidden() != small) s->setHidden(small);
                if (auto *l = p.w->layout()) l->setContentsMargins(small ? 6 : 8, 0, small ? 6 : 18, 0);
            }
            p.w->update();
        }
        if (!full && bar->layout()) { const QMargins m = bar->layout()->contentsMargins(); if (m.left() != side) bar->layout()->setContentsMargins(side, m.top(), side, m.bottom()); }
    }

    // the playlist gives up its places and the cover when there is no room for two columns
    static void page(QWidget *w)
    {
        w->setMinimumWidth(230);
        if (w->window()->minimumWidth() != 300) w->window()->setMinimumSize(300, 220);       // VLC keeps the width it had
        for (auto *s : w->findChildren<QSplitter *>(QString(), Qt::FindDirectChildrenOnly)) {
            s->setMinimumWidth(1);
            if (s->count() < 2) continue;
            const bool narrow = w->width() < 620;
            if (s->widget(0)->isHidden() != narrow) s->widget(0)->setHidden(narrow);
        }
    }
    static bool inBar(const QWidget *w) { return up(w, "ControlsWidget") || up(w, "InputControlsWidget") || up(w, "FullscreenControllerWidget"); }

    // The row of menus becomes one button. It stays there without height, so its shortcuts still work.
    void menu(QMainWindow *m)
    {
        auto *row = m->menuBar();
        if (!row || m->property("araryaMenu").toBool()) return;
        QToolButton *end = nullptr;
        for (auto *b : m->findChildren<QToolButton *>()) if (up(b, "ControlsWidget") && b->isVisibleTo(b->parentWidget()) && (!end || b->mapTo(m, QPoint()).x() > end->mapTo(m, QPoint()).x())) end = b;
        QBoxLayout *at = end ? holder(end->parentWidget()->layout(), end) : nullptr;
        if (!at) return;
        m->setProperty("araryaMenu", true);
        auto *b = new QToolButton(end->parentWidget());
        b->setProperty("araryaSign", QStringLiteral("more_vert"));
        b->setToolTip(QStringLiteral("Menu (Alt)"));
        at->insertWidget(at->indexOf(end) + 1, b);
        b->show();
        row->setMaximumHeight(0);
        connect(b, &QToolButton::clicked, m, [m, b, row] {
            QMenu all(m);
            for (QAction *a : row->actions()) if (a->isVisible() && a->menu()) all.addAction(a);
            all.exec(b->mapToGlobal(QPoint(b->width() - all.sizeHint().width(), -all.sizeHint().height() - 8)));
        });
    }
    static QBoxLayout *holder(QLayout *l, QWidget *w)
    {
        if (!l) return nullptr;
        if (auto *b = qobject_cast<QBoxLayout *>(l); b && b->indexOf(w) >= 0) return b;
        for (int i = 0; i < l->count(); ++i) if (auto *f = holder(l->itemAt(i)->layout(), w)) return f;
        return nullptr;
    }

    // what a style sheet does best: chips, fields, cards in the settings. Written again when the colors change.
    void sheet()
    {
        if (busy || qApp->styleSheet().contains(QLatin1String("/* ararya vlc */"))) return;
        busy = true;
        QTimer::singleShot(0, this, [this] {
            const QPalette q = QGuiApplication::palette();
            const QColor base = q.color(QPalette::Active, QPalette::Window), text = q.color(QPalette::Active, QPalette::WindowText), accent = q.color(QPalette::Active, QPalette::Highlight);
            QString s = QStringLiteral(R"(
/* ararya vlc */
MainInterface, MainInterface > QWidget, ControlsWidget, InputControlsWidget { background: @base; }
ControlsWidget QWidget, InputControlsWidget QWidget { background: transparent; }
MainInterface > QMenuBar { max-height: 0px; }
TimeLabel { font-size: 14px; font-weight: 600; color: @soft; padding: 0 6px; }
PLSelector { background: @card; border: none; border-radius: 24px; padding: 10px 8px; margin: 0 6px 6px 0; outline: 0; show-decoration-selected: 0; }
PLSelector::item { height: 38px; padding: 0 12px; border-radius: 19px; margin: 1px 0; color: @soft; }
PLSelector::item:hover { background: @high; }
PLSelector::item:selected { background: @chosen; color: @text; }
PLSelector::branch { background: transparent; image: none; }
PlTreeView, PlListView, PlIconView, PicFlowView { background: @card; border: none; border-radius: 24px; padding: 10px; margin: 0 0 6px 6px; outline: 0; }
PlTreeView::item { height: 40px; padding: 0 8px; border: none; }
PlTreeView::item:hover { background: @high; }
PlTreeView::item:selected { background: @chosen; color: @text; }
PlTreeView::item:first, PlTreeView::item:only-one { border-top-left-radius: 20px; border-bottom-left-radius: 20px; }
PlTreeView::item:last { border-top-right-radius: 20px; border-bottom-right-radius: 20px; }
PlTreeView::branch { background: transparent; image: none; }
LocationBar QPushButton { background: transparent; border: none; font-size: 21px; font-weight: 700; padding: 0 8px; text-align: left; }
LocationBar QPushButton:hover { color: @accent; }
PlaylistWidget SearchLineEdit { background: @card; border: none; border-radius: 21px; padding: 0 16px; font-size: 14px; }
QHeaderView { background: transparent; border: none; }
QHeaderView::section { background: transparent; border: none; padding: 8px 10px; color: @soft; font-weight: 600; }
QSplitter::handle { background: transparent; }
QGroupBox { background: @card; border: none; border-radius: 20px; margin-top: 30px; padding: 12px 14px; }
QGroupBox::title { subcontrol-origin: margin; subcontrol-position: top left; left: 16px; top: 6px; color: @accent; font-weight: 600; }
QScrollArea, QScrollArea > QWidget > QWidget { border: none; background: transparent; }
QFrame[frameShape="4"], QFrame[frameShape="5"] { color: @line; }
QComboBox { background: @high; border: none; border-radius: 12px; padding: 7px 14px; min-height: 20px; }
QComboBox:hover { background: @chosen; }
QComboBox::drop-down { border: none; width: 26px; }
QComboBox QAbstractItemView { background: @card; border: 1px solid @line; border-radius: 12px; padding: 6px; outline: 0; }
QSpinBox, QDoubleSpinBox, QTimeEdit { background: @high; border: none; border-radius: 12px; padding: 6px 10px; }
QTabWidget::pane { border: none; background: @card; border-radius: 20px; }
QSlider::groove:horizontal { height: 8px; border-radius: 4px; background: @high; }
QSlider::sub-page:horizontal { height: 8px; border-radius: 4px; background: @accent; }
QSlider::handle:horizontal { width: 4px; margin: -7px 0; border-radius: 2px; background: @accent; }
QSlider::groove:vertical { width: 8px; border-radius: 4px; background: @high; }
QSlider::add-page:vertical { width: 8px; border-radius: 4px; background: @accent; }
QSlider::handle:vertical { height: 4px; margin: 0 -7px; border-radius: 2px; background: @accent; }
)");
            const auto put = [&s](const char *k, const QColor &c) { s.replace(QLatin1String(k), c.name()); };
            put("@base", base); put("@card", mix(base, text, 0.05)); put("@high", mix(base, text, 0.11)); put("@line", mix(base, text, 0.16)); put("@chosen", mix(base, accent, 0.3));
            put("@soft", mix(base, text, 0.72)); put("@text", text); put("@accent", accent);
            QString all = qApp->styleSheet();
            qApp->setStyleSheet(all + s);
            busy = false;
        });
    }

    // the places on the left: symbols in one color
    void places(QTreeWidget *t)
    {
        if (!symbols()) return;
        const QColor c = QGuiApplication::palette().color(QPalette::Active, QPalette::Highlight);
        for (QTreeWidgetItemIterator i(t); *i; ++i) {
            const QString n = sign(nameOf((*i)->icon(0)));
            if (n.isEmpty()) continue;
            QPixmap m(QSize(60, 60)); m.fill(Qt::transparent);
            { QPainter p(&m); p.setRenderHint(QPainter::Antialiasing); glyph(p, m.rect(), n, 60, c, true); }
            m.setDevicePixelRatio(3);
            (*i)->setIcon(0, QIcon(m));
        }
    }

    // the time slider has a style of its own, so it never comes to ours by itself
    void bars(QWidget *in)
    {
        QTimer::singleShot(0, in, [this, in] { for (QWidget *k : in->findChildren<QWidget *>()) if (k->inherits("SeekSlider")) polish(k); });
    }

    // 0 to 1 while the pointer comes (over) or presses (held), for soft highlights and shapes
    void glide(QWidget *w, qreal to) { run(w, "araryaOver", to, 160); }
    void hold(QWidget *w, qreal to) { run(w, "araryaHeld", to, to > 0 ? 110 : 320); }
    void run(QWidget *w, const char *what, qreal to, int time)
    {
        auto *a = w->findChild<QVariantAnimation *>(QLatin1String(what), Qt::FindDirectChildrenOnly);
        if (!a) {
            a = new QVariantAnimation(w); a->setObjectName(QLatin1String(what)); a->setEasingCurve(QEasingCurve::OutCubic); a->setStartValue(0.0); a->setEndValue(0.0);
            QObject::connect(a, &QVariantAnimation::valueChanged, w, [w, what](const QVariant &v) { w->setProperty(what, v); w->update(); });
        }
        if (a->endValue().toReal() == to && a->state() == QAbstractAnimation::Running) return;
        a->stop(); a->setDuration(time); a->setStartValue(w->property(what).toReal()); a->setEndValue(to); a->start();
    }
    static qreal over(const QWidget *w) { return w->property("araryaOver").toReal(); }
    static qreal held(const QWidget *w) { return w->property("araryaHeld").toReal(); }
    static QColor mix(const QColor &a, const QColor &b, qreal t) { return QColor::fromRgbF(float(a.redF() + (b.redF() - a.redF()) * t), float(a.greenF() + (b.greenF() - a.greenF()) * t), float(a.blueF() + (b.blueF() - a.blueF()) * t)); }

    // which of VLC's own pictures is this
    static QString nameOf(const QIcon &i)
    {
        static QHash<qint64, QString> seen;
        const auto k = i.cacheKey();
        if (seen.contains(k)) return seen.value(k);
        return seen[k] = match(i.pixmap(QSize(32, 32), 1.0, QIcon::Normal, QIcon::Off).toImage());
    }
    static QString match(const QImage &img)
    {
        static QHash<QString, QImage> known;
        if (known.isEmpty())
            for (const char *n : {"toolbar/play_b", "toolbar/pause_b", "toolbar/stop_b", "toolbar/previous_b", "toolbar/next_b", "toolbar/record", "toolbar/faster2", "toolbar/slower2", "toolbar/faster", "toolbar/slower", "toolbar/skip_fw", "toolbar/skip_back",
                    "toolbar/fullscreen", "toolbar/defullscreen", "toolbar/extended", "toolbar/playlist", "toolbar/snapshot", "toolbar/frame", "toolbar/reverse", "toolbar/atob_nob", "toolbar/atob_noa", "toolbar/atob", "toolbar/eject", "toolbar/dvd_prev", "toolbar/dvd_menu",
                    "toolbar/dvd_next", "toolbar/tv", "toolbar/tvtelx", "buttons/playlist/repeat_all", "buttons/playlist/repeat_off", "buttons/playlist/repeat_one", "buttons/playlist/shuffle_on", "menu/info", "menu/exit", "sidebar/playlist", "sidebar/library", "sidebar/podcast", "sidebar/network", "sidebar/screen", "sidebar/mtp", "sidebar/disc", "sidebar/capture", "sidebar/lan", "sidebar/movie", "sidebar/music", "sidebar/pictures",
                    "sidebar/sd/jamendo", "sidebar/sd/icecast", "sidebar/sd/freebox", "sidebar/sd/fmc", "sidebar/sd/assembleenationale", "sidebar/sd/fr", "sidebar/sd/appletrailers"})
            {
                const QString path = QLatin1String(n), file = path.mid(path.lastIndexOf(QLatin1Char('/')) + 1);
                known.insert(path.startsWith(QLatin1String("sidebar/")) ? QLatin1String("side_") + file : file, QIcon(QLatin1String(":/") + path + QLatin1String(".svg")).pixmap(QSize(32, 32), 1.0).toImage());
            }
        for (auto it = known.cbegin(); it != known.cend(); ++it) if (!it->isNull() && *it == img) return it.key();
        return {};
    }
    static QString sign(const QString &n)
    {
        static const QHash<QString, QString> m{{"play_b", "play_arrow"}, {"pause_b", "pause"}, {"stop_b", "stop"}, {"previous_b", "skip_previous"}, {"next_b", "skip_next"}, {"record", "radio_button_checked"}, {"faster2", "fast_forward"}, {"slower2", "fast_rewind"},
            {"faster", "fast_forward"}, {"slower", "fast_rewind"}, {"skip_fw", "forward_10"}, {"skip_back", "replay_10"}, {"fullscreen", "fullscreen"}, {"defullscreen", "fullscreen_exit"}, {"extended", "tune"}, {"playlist", "queue_music"}, {"snapshot", "photo_camera"},
            {"frame", "resume"}, {"reverse", "arrow_back"}, {"atob_nob", "repeat"}, {"atob_noa", "repeat"}, {"atob", "repeat"}, {"eject", "eject"}, {"dvd_prev", "first_page"}, {"dvd_menu", "menu"}, {"dvd_next", "last_page"}, {"tv", "tv"}, {"tvtelx", "text_fields"},
            {"repeat_all", "repeat"}, {"repeat_off", "repeat"}, {"repeat_one", "repeat_one"}, {"shuffle_on", "shuffle"}, {"info", "info"}, {"exit", "close"},
            {"side_playlist", "queue_music"}, {"side_library", "video_library"}, {"side_podcast", "podcasts"}, {"side_network", "lan"}, {"side_screen", "screen_record"}, {"side_mtp", "smartphone"}, {"side_disc", "album"}, {"side_capture", "videocam"}, {"side_lan", "lan"}, {"side_movie", "movie"},
            {"side_music", "music_note"}, {"side_pictures", "image"}, {"side_jamendo", "library_music"}, {"side_icecast", "radio"}};
        return m.value(n);
    }
    static bool symbols() { static const bool has = QFontDatabase::hasFamily(QStringLiteral("Material Symbols Rounded")); return has; }
    static void glyph(QPainter &p, const QRectF &r, const QString &name, qreal size, const QColor &c, bool fill)
    {
        QFont f(QStringLiteral("Material Symbols Rounded"));
        f.setPixelSize(qRound(size));
        f.setVariableAxis(QFont::Tag("FILL"), fill ? 1.f : 0.f);
        f.setVariableAxis(QFont::Tag("wght"), 450.f);
        p.setFont(f); p.setPen(c); p.setBrush(Qt::NoBrush);
        p.drawText(r, Qt::AlignCenter, name);
    }

    bool paint(QWidget *w)
    {
        if (auto *b = qobject_cast<QToolButton *>(w)) return button(b);
        if (w->inherits("SeekSlider") || w->inherits("SoundSlider")) return slider(static_cast<QAbstractSlider *>(w));
        if (w->inherits("BackgroundWidget")) return idle(w, QStringLiteral("Drop something to play"), QStringLiteral("or press Ctrl+O to open a file"));
        if (w->inherits("FullscreenControllerWidget")) return floating(w);
        if (w->inherits("ControlsWidget") || w->inherits("InputControlsWidget")) return card(w);
        if (auto *v = qobject_cast<QTreeView *>(w->parentWidget()); v && v->viewport() == w && w->parentWidget()->inherits("PlTreeView"))
            return v->model() && v->model()->rowCount(v->rootIndex()) == 0 && idle(w, QStringLiteral("Nothing in the list"), QStringLiteral("Drop files here, or pick a place on the left"));
        if (w->inherits("SoundWidget")) { panel(w, 0); return true; }
        if (w->inherits("SpeedLabel")) {
            panel(w, over(w));
            QPainter p(w);
            QFont t = w->font(); t.setPixelSize(14); t.setWeight(QFont::DemiBold);
            p.setFont(t); p.setPen(QGuiApplication::palette().color(QPalette::Active, QPalette::WindowText));
            p.drawText(w->rect(), Qt::AlignCenter, static_cast<QLabel *>(w)->text());
            return true;
        }
        if (w->inherits("CoverArtLabel")) return cover(static_cast<QLabel *>(w));
        if (auto *l = qobject_cast<QLabel *>(w)) return speaker(l);
        return false;
    }

    bool card(QWidget *w)
    {
        if (up(w, "FullscreenControllerWidget")) return true;
        const QPalette q = QGuiApplication::palette();
        const bool foot = w->inherits("ControlsWidget");
        QPainter p(w);
        p.setRenderHint(QPainter::Antialiasing);
        p.fillRect(w->rect(), q.color(QPalette::Active, QPalette::Window));
        p.setPen(Qt::NoPen); p.setBrush(mix(q.color(QPalette::Active, QPalette::Window), q.color(QPalette::Active, QPalette::WindowText), 0.05));
        p.setClipRect(w->rect());
        p.drawRoundedRect(QRectF(10, foot ? -40 : 6, w->width() - 20, w->height() + (foot ? 30 : 60)), 28, 28);
        return true;
    }

    // is there another one right next to it?
    static bool joined(const QWidget *b, int side)
    {
        const QRect r = b->geometry();
        for (auto *o : b->parentWidget()->findChildren<QWidget *>(QString(), Qt::FindDirectChildrenOnly)) {
            if (o == b || !(qobject_cast<QToolButton *>(o) || o->inherits("SoundWidget") || o->inherits("SpeedLabel")) || !o->isVisible() || qAbs(o->geometry().center().y() - r.center().y()) > 6) continue;
            const int gap = side < 0 ? r.left() - o->geometry().right() - 1 : o->geometry().left() - r.right() - 1;
            if (gap >= 0 && gap < 9) return true;
        }
        return false;
    }

    // Connected buttons: round at the ends of a group, nearly square where they meet, round all over when on or held
    bool button(QToolButton *b)
    {
        const QString given = b->property("araryaSign").toString(), known = given.isEmpty() ? nameOf(b->icon()) : given, s = given.isEmpty() ? sign(known) : given;
        if (s.isEmpty() || !symbols() || !b->parentWidget()) return false;             // unknown: VLC paints it
        const QPalette q = QGuiApplication::palette();
        const QColor accent = q.color(QPalette::Active, QPalette::Highlight), base = q.color(QPalette::Active, QPalette::Window), text = q.color(QPalette::Active, QPalette::WindowText);
        const bool off = !b->isEnabled(), prefs = b->parentWidget()->inherits("SPrefsCatList"), play = b->inherits("PlayButton");
        const bool on = b->isChecked() || known == QLatin1String("repeat_one") || known == QLatin1String("atob");
        QPainter p(b);
        p.setRenderHint(QPainter::Antialiasing);
        const QRectF r = QRectF(b->rect()).adjusted(1.5, 0.5, -1.5, -0.5);
        const qreal round = prefs ? 22 : r.height() / 2, inner = 9, h = held(b), more = on ? 1 : h;
        const bool left = !prefs && joined(b, -1), right = !prefs && joined(b, 1);
        qreal l = left ? inner + (round - inner) * more : round, e = right ? inner + (round - inner) * more : round;
        if (play) { const qreal shape = s == QLatin1String("pause") ? 16 : round; l = e = shape + (12 - shape) * h; }
        QColor back = play ? accent : on ? mix(base, accent, prefs ? 0.3 : 0.9) : prefs ? QColor(Qt::transparent) : mix(base, text, 0.12);
        const QColor fore = play || (on && !prefs) ? q.color(QPalette::Active, QPalette::HighlightedText) : off ? mix(base, text, 0.34) : text;
        if (off && !play) back = mix(base, text, 0.075);
        else if (prefs && !on) back = QColor(text.red(), text.green(), text.blue(), int(24 * over(b)));
        else back = mix(back, fore, 0.09 * over(b) + 0.05 * h);
        const QPainterPath f = shape(r, l, e);
        p.setPen(Qt::NoPen); p.setBrush(back); p.drawPath(f);
        const bool fill = play || on || s.startsWith(QLatin1String("skip_")) || s == QLatin1String("stop");
        if (!prefs) { glyph(p, b->rect(), s, play ? 32 : 23, fore, fill); return true; }
        glyph(p, QRectF(0, 10, b->width(), 38), s, 28, on ? accent : text, on);
        QFont t = b->font(); t.setPixelSize(12); t.setWeight(on ? QFont::DemiBold : QFont::Medium);
        p.setFont(t); p.setPen(text); p.drawText(QRectF(4, 52, b->width() - 8, 22), Qt::AlignCenter, p.fontMetrics().elidedText(b->text().remove(QLatin1Char('&')), Qt::ElideRight, b->width() - 8));
        return true;
    }

    // a part of a connected group that is not a button
    static void panel(QWidget *w, qreal lift)
    {
        const QPalette q = QGuiApplication::palette();
        const QColor base = q.color(QPalette::Active, QPalette::Window), text = q.color(QPalette::Active, QPalette::WindowText);
        QPainter p(w);
        p.setRenderHint(QPainter::Antialiasing);
        p.setPen(Qt::NoPen); p.setBrush(mix(base, text, 0.12 + 0.07 * lift));
        const QRectF r = QRectF(w->rect()).adjusted(1.5, 0.5, -1.5, -0.5);
        p.drawPath(shape(r, joined(w, -1) ? 9 : r.height() / 2, joined(w, 1) ? 9 : r.height() / 2));
    }
    static QPainterPath shape(const QRectF &r, qreal l, qreal e)
    {
        QPainterPath f;
        f.moveTo(r.left() + l, r.top());
        f.lineTo(r.right() - e, r.top()); f.arcTo(QRectF(r.right() - 2 * e, r.top(), 2 * e, 2 * e), 90, -90);
        f.lineTo(r.right(), r.bottom() - e); f.arcTo(QRectF(r.right() - 2 * e, r.bottom() - 2 * e, 2 * e, 2 * e), 0, -90);
        f.lineTo(r.left() + l, r.bottom()); f.arcTo(QRectF(r.left(), r.bottom() - 2 * l, 2 * l, 2 * l), 270, -90);
        f.lineTo(r.left(), r.top() + l); f.arcTo(QRectF(r.left(), r.top(), 2 * l, 2 * l), 180, -90);
        return f;
    }

    // the cover of what plays, with round corners
    bool cover(QLabel *l)
    {
        const QPalette q = QGuiApplication::palette();
        const QColor accent = q.color(QPalette::Active, QPalette::Highlight), base = q.color(QPalette::Active, QPalette::Window);
        const QPixmap m = l->pixmap();
        QPainter p(l);
        p.setRenderHints(QPainter::Antialiasing | QPainter::SmoothPixmapTransform);
        const qreal side = qMin(l->width(), l->height()) - 20.0;
        const QRectF r((l->width() - side) / 2, (l->height() - side) / 2, side, side);
        QPainterPath f; f.addRoundedRect(r, 24, 24);
        p.fillRect(l->rect(), base); p.fillPath(f, mix(base, accent, 0.2));
        const bool art = !m.isNull() && !alike(m.toImage(), QPixmap(QStringLiteral(":/noart.png")).toImage()) && !alike(m.toImage(), QPixmap(QStringLiteral(":/noart64.png")).toImage());
        if (art) {
            const QSizeF z = QSizeF(m.size()).scaled(r.size(), Qt::KeepAspectRatioByExpanding);
            p.setClipPath(f); p.drawPixmap(QRectF(r.center().x() - z.width() / 2, r.center().y() - z.height() / 2, z.width(), z.height()), m, QRectF(m.rect()));
        } else if (symbols()) glyph(p, r, QStringLiteral("music_note"), side * 0.42, accent, true);
        return true;
    }

    // something plays when the big button offers to pause
    static bool playing(const QWidget *w)
    {
        for (auto *b : w->window()->findChildren<QToolButton *>()) if (b->inherits("PlayButton")) return nameOf(b->icon()) == QLatin1String("pause_b");
        const auto all = QApplication::topLevelWidgets();
        for (auto *t : all) for (auto *b : t->findChildren<QToolButton *>()) if (b->inherits("PlayButton")) return nameOf(b->icon()) == QLatin1String("pause_b");
        return false;
    }

    // a thick track with a gap around an upright handle
    bool slider(QAbstractSlider *w)
    {
        QPainter p(w);
        p.setRenderHint(QPainter::Antialiasing);
        const QPalette q = QGuiApplication::palette();
        const QColor accent = q.color(QPalette::Active, QPalette::Highlight), base = q.color(QPalette::Active, QPalette::Window), text = q.color(QPalette::Active, QPalette::WindowText);
        const bool usable = w->isEnabled() && w->maximum() > w->minimum();
        const qreal over_ = usable ? over(w) : 0, thick = 8 + 4 * over_, mid = w->height() / 2.0, all = w->width();
        const qreal at = usable ? qreal(w->value() - w->minimum()) / (w->maximum() - w->minimum()) : 0, x = 3 + (all - 6) * at, gap = usable ? 6 : 0;
        p.setPen(Qt::NoPen);
        const auto bar = [&](qreal a, qreal b, const QColor &c) { if (b - a > 1) { p.setBrush(c); p.drawRoundedRect(QRectF(a, mid - thick / 2, b - a, thick), qMin(thick, b - a) / 2, thick / 2); } };
        bar(x + gap, all, mix(base, text, 0.16));
        if (!usable) { return true; }
        if (w->inherits("SeekSlider")) {
            // what has been played is a wave that moves while something plays and lies down when it stops
            const bool live = playing(w);
            if (live != w->property("araryaLive").toBool()) { w->setProperty("araryaLive", live); run(w, "araryaWave", live ? 1 : 0, 420); }
            if (live && !w->property("araryaTick").toBool()) { w->setProperty("araryaTick", true); QTimer::singleShot(33, w, [w] { w->setProperty("araryaTick", false); w->update(); }); }
            const qreal high = 3.4 * w->property("araryaWave").toReal() * (1 - 0.6 * over_), turn = (QDateTime::currentMSecsSinceEpoch() % 1600) / 1600.0 * 2 * M_PI, end = x - gap;
            if (end > thick) {
                QPainterPath f;
                for (qreal i = thick / 2; i <= end - thick / 2; i += 2) {
                    const qreal calm = qMin(1.0, qMin(i, end - i) / 18), y = mid + high * calm * qSin(i / 34 * 2 * M_PI - turn);
                    if (!f.elementCount()) f.moveTo(i, y); else f.lineTo(i, y);
                }
                p.setPen(QPen(accent, thick * 0.72 + thick * 0.28 * (1 - w->property("araryaWave").toReal()), Qt::SolidLine, Qt::RoundCap, Qt::RoundJoin)); p.setBrush(Qt::NoBrush); p.drawPath(f); p.setPen(Qt::NoPen);
            }
        } else bar(0, x - gap, accent);
        if (w->inherits("SoundSlider") && w->maximum() > 100) {              // where 100% is
            const qreal full = 3 + (all - 6) * 100 / w->maximum();
            if (qAbs(full - x) > 8) { p.setBrush(full < x ? base : accent); p.drawEllipse(QPointF(full, mid), 1.6, 1.6); }
        }
        const qreal tall = 18 + 6 * over_, wide = w->isSliderDown() ? 2.5 : 4;
        p.setBrush(accent); p.drawRoundedRect(QRectF(x - wide / 2, mid - tall / 2, wide, tall), wide / 2, wide / 2);
        return true;
    }

    bool speaker(QLabel *l)
    {
        if (!symbols()) return false;
        static QHash<QString, QImage> known;
        const QImage now = l->pixmap().toImage();
        if (now.isNull()) return false;
        // compare by the slider and the picture: the muted one differs from the other three
        QString s = QStringLiteral("volume_up");
        const auto *sl = l->parentWidget()->findChild<QAbstractSlider *>();
        const int v = sl ? sl->value() : 100;
        if (known.isEmpty()) for (const char *n : {"volume-muted"}) known.insert(QLatin1String(n), QIcon(QStringLiteral(":/toolbar/%1.svg").arg(QLatin1String(n))).pixmap(QSize(64, 64), 1.0).toImage());
        if (alike(now, known.value(QStringLiteral("volume-muted"))) || v == 0) s = QStringLiteral("volume_off"); else if (v < 50) s = QStringLiteral("volume_down");
        QPainter p(l);
        p.setRenderHint(QPainter::Antialiasing);
        const QColor text = QGuiApplication::palette().color(QPalette::Active, QPalette::WindowText);
        if (over(l) > 0) { p.setPen(Qt::NoPen); p.setBrush(QColor(text.red(), text.green(), text.blue(), int(26 * over(l)))); p.drawEllipse(l->rect()); }
        glyph(p, l->rect(), s, 22, text, false);
        return true;
    }
    static bool alike(QImage a, QImage b)
    {
        a = a.scaled(12, 12, Qt::IgnoreAspectRatio, Qt::SmoothTransformation).convertToFormat(QImage::Format_ARGB32); b = b.scaled(12, 12, Qt::IgnoreAspectRatio, Qt::SmoothTransformation).convertToFormat(QImage::Format_ARGB32);
        int off = 0;
        for (int y = 0; y < 12; ++y) for (int x = 0; x < 12; ++x) off += qAbs(qAlpha(a.pixel(x, y)) - qAlpha(b.pixel(x, y)));
        return off < 144 * 14;
    }

    // nothing plays: a flower and a hint, in place of the cone on black
    bool idle(QWidget *w, const QString &one, const QString &two)
    {
        const QPalette q = QGuiApplication::palette();                 // its own one is black
        const QColor accent = q.color(QPalette::Active, QPalette::Highlight), base = q.color(QPalette::Active, QPalette::Window), text = q.color(QPalette::Active, QPalette::WindowText);
        QPainter p(w);
        p.setRenderHint(QPainter::Antialiasing);
        p.fillRect(w->rect(), w->inherits("BackgroundWidget") ? base : mix(base, text, 0.05));
        if (w->width() < 120 || w->height() < 120) return true;
        const bool words = w->height() > 260 && w->width() > 320;
        const qreal r = qBound(34.0, qMin(w->width(), w->height()) * 0.13, 84.0);
        const QPointF c(w->width() / 2.0, w->height() / 2.0 - (words ? r * 0.55 : 0));
        QPainterPath f;
        for (int i = 0; i <= 240; ++i) {
            const qreal a = i / 240.0 * 2 * M_PI, s = qSin(3 * a), soft = 0.35, k = (qSqrt(1 - s * s + soft * soft) - soft) / (qSqrt(1 + soft * soft) - soft), d = r * (1 - 0.2 * (1 - k));
            const QPointF at = c + QPointF(qCos(a) * d, qSin(a) * d);
            if (i) f.lineTo(at); else f.moveTo(at);
        }
        p.setPen(Qt::NoPen); p.setBrush(mix(base, accent, 0.26)); p.drawPath(f);
        if (symbols()) glyph(p, QRectF(c.x() - r, c.y() - r, 2 * r, 2 * r), QStringLiteral("play_arrow"), r * 0.95, accent, true);
        if (!words) return true;
        QFont t = w->font(); t.setPixelSize(22); t.setWeight(QFont::DemiBold);
        p.setFont(t); p.setPen(text); p.drawText(QRectF(0, c.y() + r + 18, w->width(), 32), Qt::AlignCenter, one);
        t.setPixelSize(14); t.setWeight(QFont::Normal);
        p.setFont(t); p.setPen(mix(base, text, 0.6)); p.drawText(QRectF(0, c.y() + r + 50, w->width(), 24), Qt::AlignCenter, two);
        return true;
    }

    bool floating(QWidget *w)
    {
        if (!w->testAttribute(Qt::WA_TranslucentBackground)) return false;
        QPainter p(w);
        p.setRenderHint(QPainter::Antialiasing);
        const QPalette q = QGuiApplication::palette();
        p.setCompositionMode(QPainter::CompositionMode_Source); p.fillRect(w->rect(), Qt::transparent); p.setCompositionMode(QPainter::CompositionMode_SourceOver);
        p.setPen(QPen(mix(q.color(QPalette::Window), q.color(QPalette::WindowText), 0.16), 1)); p.setBrush(q.color(QPalette::Active, QPalette::Window));
        p.drawRoundedRect(QRectF(w->rect()).adjusted(1, 1, -1, -1), 26, 26);
        return true;
    }

    bool busy = false;
};
