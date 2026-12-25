// Gemini's answers as elements. Text only ever becomes text: no HTML from an answer is run, and pictures are links, so nothing loads by itself.
"use strict";
function el(tag, cls, ...kids) { const e = document.createElement(tag); if (cls) e.className = cls; e.append(...kids); return e; }
function web(url) { try { const u = new URL(url); return /^https?:$/.test(u.protocol) ? u.href : ""; } catch (e) { return ""; } }

function inline(text, into) {
    const re = /(`+)([\s\S]+?)\1(?!`)|\*\*(?=\S)([\s\S]+?\S|\S)\*\*|__(?=\S)([\s\S]+?\S|\S)__|~~(?=\S)([\s\S]+?)~~|(?<![\w*])\*(?=[^\s*])([^*]*[^\s*])\*(?![\w*])|(?<!\w)_(?=[^\s_])([^_]*[^\s_])_(?!\w)|!?\[([^\]]*)\]\(<?((?:[^\s()<>]|\([^\s()]*\))+)>?(?:\s+"[^"]*")?\)|(https?:\/\/[^\s<>"'`]*[^\s<>"'`.,:;!?)\]*_])|\\([\\`*_{}\[\]()#+\-.!~|>$])|<br\s*\/?>/g;
    let at = 0, m;
    while ((m = re.exec(text))) {
        if (m.index > at) into.append(text.slice(at, m.index));
        at = re.lastIndex;
        const put = (tag, s) => { const e = el(tag); inline(s, e); into.append(e); };
        const link = (url, s) => { const h = web(url); if (!h) { into.append(s || url); return; } const a = el("a"); a.href = h; a.title = h; a.target = "_blank"; a.rel = "noreferrer"; if (s) inline(s, a); else a.textContent = url; into.append(a); };
        if (m[1]) into.append(el("code", "", m[2].length > 2 ? m[2].replace(/^ (.*) $/, "$1") : m[2]));
        else if (m[3] ?? m[4]) put("strong", m[3] ?? m[4]);
        else if (m[5]) put("del", m[5]);
        else if (m[6] ?? m[7]) put("em", m[6] ?? m[7]);
        else if (m[9]) link(m[9], m[8]);
        else if (m[10]) link(m[10]);
        else if (m[11]) into.append(m[11]);
        else into.append(el("br"));
    }
    if (at < text.length) into.append(text.slice(at));
}

const ITEM = /^(\s*)([-*+]|\d{1,9}[.)])\s+(.*)$/, RULE = /^\s*([-*_])(\s*\1){2,}\s*$/, BARS = /^\s*\|?\s*:?-+:?\s*(\|\s*:?-+:?\s*)*\|?\s*$/;
function markdown(text, into = el("div", "md")) {
    const rows = text.replace(/\r/g, "").replace(/\t/g, "    ").split("\n");
    const cells = r => r.trim().replace(/^\||(?<!\\)\|$/g, "").split(/(?<!\\)\|/).map(c => c.trim());
    const deep = r => r.match(/^\s*/)[0].length;
    for (let i = 0; i < rows.length;) {
        const r = rows[i]; let m;
        if (!r.trim()) i++;
        else if ((m = r.match(/^(\s*)(`{3,}|~{3,})\s*([^\s`]*)/))) {
            const code = []; i++;
            while (i < rows.length && !rows[i].trim().startsWith(m[2])) code.push(rows[i++].replace(new RegExp(`^ {0,${m[1].length}}`), ""));
            i++; into.append(codeBox(m[3], code.join("\n")));
        } else if ((m = r.match(/^\s{0,3}(#{1,6})\s+(.*?)\s*#*$/))) { const h = el("h" + Math.min(4, m[1].length)); inline(m[2], h); into.append(h); i++; }
        else if (RULE.test(r)) { into.append(el("hr")); i++; }
        else if (/^\s*>/.test(r)) { const q = []; while (i < rows.length && /^\s*>/.test(rows[i])) q.push(rows[i++].replace(/^\s*> ?/, "")); into.append(markdown(q.join("\n"), el("blockquote"))); }
        else if (r.includes("|") && i + 1 < rows.length && rows[i + 1].includes("-") && rows[i + 1].includes("|") && BARS.test(rows[i + 1])) {
            const t = el("table"), row = (r, tag) => { const tr = el("tr"); for (const c of cells(r)) { const td = el(tag); inline(c.replace(/\\\|/g, "|"), td); tr.append(td); } t.append(tr); };
            row(r, "th"); i += 2; while (i < rows.length && rows[i].includes("|")) row(rows[i++], "td");
            into.append(el("div", "table", t));
        } else if ((m = r.match(ITEM))) {
            const own = m[1].length, num = /\d/.test(m[2]), list = el(num ? "ol" : "ul"); if (num) list.start = parseInt(m[2]);
            while (i < rows.length && (m = rows[i].match(ITEM)) && deep(rows[i]) >= own && deep(rows[i]) < own + 2 && /\d/.test(m[2]) === num) {
                const body = [m[3]], edge = own + 2; i++;
                while (i < rows.length && (!rows[i].trim() ? (i + 1 < rows.length && rows[i + 1].trim() && deep(rows[i + 1]) >= edge) : deep(rows[i]) >= edge || !(ITEM.test(rows[i]) || /^\s*(#|>|```|~~~)/.test(rows[i]) || RULE.test(rows[i])) && rows[i - 1].trim())) body.push(rows[i++]);
                const rest = body.slice(1), cut = Math.min(...rest.filter(x => x.trim()).map(deep), 99), li = el("li");
                const first = [body[0]]; while (rest.length && rest[0].trim() && !ITEM.test(rest[0]) && !/^\s*(```|~~~|>)/.test(rest[0])) first.push(rest.shift().trim());
                inline(first.join(" "), li); if (rest.length) markdown(rest.map(x => x.slice(Math.min(cut, deep(x)))).join("\n"), li);
                list.append(li);
                let k = i; while (k < rows.length && !rows[k].trim()) k++;
                if (k > i && k < rows.length && ITEM.test(rows[k]) && deep(rows[k]) === own && /\d/.test(rows[k].match(ITEM)[2]) === num) i = k;
            }
            into.append(list);
        } else {
            const p = [r.trim()]; i++;
            while (i < rows.length && rows[i].trim() && !ITEM.test(rows[i]) && !/^\s*(#{1,6}\s|>|```|~~~)/.test(rows[i]) && !RULE.test(rows[i])) p.push(rows[i++].trim());
            const e = el("p"); p.forEach((l, k) => { if (k) e.append(el("br")); inline(l, e); }); into.append(e);
        }
    }
    return into;
}
