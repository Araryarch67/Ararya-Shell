// The button in the toolbar and the entry in the right-click menu. The chat itself is gemini.js.
let pending = null;
browser.browserAction.onClicked.addListener(() => browser.sidebarAction.toggle());
const ASK = {
    explain: ["Explain", "Explain the part I selected in simple words.", "Explain this page in simple words, as if I were new to the topic."],
    short: ["Summarize", "Summarize the part I selected.", "Summarize this page."],
    other: ["Ask something else", "", ""],      // Firefox keeps the cursor in the page, so the first two need no typing
};
browser.menus.create({ id: "gemini", title: "Gemini", contexts: ["selection", "page"] });
for (const id in ASK) browser.menus.create({ id, parentId: "gemini", title: ASK[id][0], contexts: ["selection", "page"] });
browser.menus.onClicked.addListener((info, tab) => {
    browser.sidebarAction.open();       // first, Firefox allows it only right after the click
    pending = { window: tab.windowId, picked: !!info.selectionText, question: ASK[info.menuItemId]?.[info.selectionText ? 1 : 2] || "" };
    browser.runtime.sendMessage({ asked: true }).catch(() => {});
});
browser.runtime.onMessage.addListener(m => {
    if (m.take === undefined) return;
    const p = pending && pending.window === m.take ? pending : null;
    if (p) pending = null;
    return Promise.resolve(p);
});
