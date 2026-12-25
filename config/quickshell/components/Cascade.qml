import QtQuick

// Lets the visible children of an item come in one after another
QtObject {
    id: root
    property real dx: 0
    property real dy: 24
    property var live: []
    property Component one: Component { Enter { when: false; fade: false; zoom: 0.96 } }
    function run(item) {
        live.forEach(e => { try { e.destroy(); } catch (gone) {} });     // a page that closed took them along
        live = [];
        if (!item) return;
        let n = 0;
        for (const child of item.children) {
            if (!child.visible || child.height < 1 || child.width < 1) continue;
            const e = one.createObject(item, { of: child, order: n++, dx, dy });
            live.push(e);
            e.go();
        }
    }
}
