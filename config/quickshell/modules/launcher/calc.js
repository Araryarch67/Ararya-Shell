.pragma library
// Sums and units for the launcher. No eval: a small parser that only knows numbers.
const own = (o, k) => Object.prototype.hasOwnProperty.call(o, k) ? o[k] : undefined;
const FN = { sqrt: Math.sqrt, cbrt: Math.cbrt, sin: Math.sin, cos: Math.cos, tan: Math.tan, asin: Math.asin, acos: Math.acos, atan: Math.atan, ln: Math.log, log: Math.log10, log10: Math.log10, log2: Math.log2,
    exp: Math.exp, abs: Math.abs, round: Math.round, floor: Math.floor, ceil: Math.ceil, min: Math.min, max: Math.max };
const CONST = { pi: Math.PI, tau: 2 * Math.PI, e: Math.E };

function tokens(text) {
    const s = text.replace(/[×·]/g, "*").replace(/÷/g, "/").replace(/[−–]/g, "-").replace(/π/g, "pi").replace(/√/g, "sqrt ").replace(/\*\*/g, "^").toLowerCase();
    const out = [], fns = [];
    let i = 0;
    while (i < s.length) {
        const rest = s.slice(i), call = fns.length && fns[fns.length - 1];
        let m;
        if ((m = /^\s+/.exec(rest))) { i += m[0].length; continue; }
        if ((m = /^0x[0-9a-f]+|^0b[01]+|^0o[0-7]+/.exec(rest))) out.push(Number(m[0]));
        // 1,000,000 and 1.000.000 are a million, 1,5 is one and a half; between the brackets of a function a comma separates
        else if (!call && (m = /^\d{1,3}(,\d{3})+(\.\d+)?(?![\d,])/.exec(rest))) out.push(Number(m[0].replace(/,/g, "")));
        else if ((m = /^\d{1,3}(\.\d{3}){2,}(,\d+)?(?![\d.])/.exec(rest))) out.push(Number(m[0].replace(/\./g, "").replace(",", ".")));
        else if (!call && (m = /^\d+,\d+(?![\d,.])/.exec(rest))) out.push(Number(m[0].replace(",", ".")));
        else if ((m = /^(\d+\.?\d*|\.\d+)(e[+-]?\d+)?/.exec(rest))) out.push(Number(m[0]));
        else if ((m = /^[a-z][a-z0-9]*/.exec(rest))) out.push(m[0]);
        else if ((m = /^[-+*\/^%!(),]/.exec(rest))) {
            out.push(m[0]);
            if (m[0] === "(") fns.push(typeof out[out.length - 2] === "string" && own(FN, out[out.length - 2]) !== undefined);
            if (m[0] === ")") fns.pop();
        } else throw 0;
        i += m[0].length;
    }
    return out;
}

// { value, plain }: plain when it is only a number, so there is nothing to work out
function sum(text) {
    const t = tokens(text);
    let i = 0, work = 0;
    if (!t.length || t.length > 200) throw 0;
    const eat = x => t[i] === x && (i++, true);
    const need = x => { if (!eat(x)) throw 0; };
    function add() {
        let a = mul(), op;
        while ((op = t[i]) === "+" || op === "-") {
            i++; work++;
            const from = i, b = mul();
            const part = t[i - 1] === "%" && i - from === 2 ? a * b : b;      // 200 + 10% is 220
            a = op === "+" ? a + part : a - part;
        }
        return a;
    }
    function mul() {
        let a = neg();
        for (;;) {
            if (eat("*")) { a *= neg(); work++; }
            else if (eat("/")) { a /= neg(); work++; }
            else if (eat("mod")) { const b = neg(); a = ((a % b) + b) % b; work++; }
            else if (eat("of")) { a *= neg(); work++; }
            else if (t[i] === "(" || (typeof t[i] === "string" && /^[a-z]/.test(t[i]) && (own(FN, t[i]) || own(CONST, t[i])))) { a *= pow(); work++; }      // 2(3+4), 2pi
            else return a;
        }
    }
    function neg() { if (eat("-")) { work++; return -neg(); } if (eat("+")) return neg(); return pow(); }
    function pow() { const a = post(); if (eat("^")) { work++; return Math.pow(a, neg()); } return a; }
    function post() {
        let a = atom();
        for (;;) {
            if (eat("!")) { work++; if (a < 0 || a > 170 || a % 1) throw 0; let r = 1; for (let k = 2; k <= a; k++) r *= k; a = r; }
            // 10 % 3 is what is left over, 10% is a tenth
            else if (t[i] === "%") {
                const n = t[i + 1];
                if (typeof n === "number" || n === "(") { i++; const b = atom(); a = a % b; work++; }
                else { i++; a /= 100; work++; }
            } else return a;
        }
    }
    function atom() {
        const x = t[i++];
        if (typeof x === "number") return x;
        if (x === "(") { const v = add(); need(")"); return v; }
        if (own(CONST, x) !== undefined) { work++; return CONST[x]; }
        if (own(FN, x)) {
            work++;
            if (!eat("(")) return FN[x](post());
            const args = [add()];
            while (eat(",")) args.push(add());
            need(")");
            return FN[x](...args);
        }
        throw 0;
    }
    const v = add();
    if (i !== t.length || !isFinite(v)) throw 0;
    return { value: v, plain: work === 0 };
}

const U = {};
function unit(kind, to, names, shown, other) { for (const n of names.split(" ")) U[n] = { kind, to, shown: shown || names.split(" ")[0], other }; }
unit("length", 1, "m meter meters metre metres", "m", "ft"); unit("length", 1e-3, "mm millimeter millimeters", "mm", "in"); unit("length", 0.01, "cm centimeter centimeters", "cm", "in"); unit("length", 1000, "km kilometer kilometers", "km", "mi");
unit("length", 0.0254, "in inch inches \"", "in", "cm"); unit("length", 0.3048, "ft foot feet '", "ft", "m"); unit("length", 0.9144, "yd yard yards", "yd", "m"); unit("length", 1609.344, "mi mile miles", "mi", "km"); unit("length", 1852, "nmi", "nmi", "km");
unit("mass", 1, "g gram grams gr", "g", "oz"); unit("mass", 1e-3, "mg", "mg", "g"); unit("mass", 1000, "kg kilo kilos kilogram kilograms", "kg", "lb"); unit("mass", 1e6, "t ton tons tonne tonnes", "t", "kg"); unit("mass", 453.59237, "lb lbs pound pounds", "lb", "kg"); unit("mass", 28.349523125, "oz ounce ounces", "oz", "g");
unit("volume", 1, "l liter liters litre litres", "L", "gal"); unit("volume", 1e-3, "ml milliliter milliliters cc", "mL", "floz"); unit("volume", 1000, "m3 m³", "m³", "l"); unit("volume", 3.785411784, "gal gallon gallons", "gal", "l"); unit("volume", 0.2365882365, "cup cups", "cups", "ml"); unit("volume", 0.0295735295625, "floz", "fl oz", "ml"); unit("volume", 0.01478676478125, "tbsp", "tbsp", "ml"); unit("volume", 0.00492892159375, "tsp", "tsp", "ml");
unit("speed", 1, "m/s mps", "m/s", "km/h"); unit("speed", 1 / 3.6, "km/h kmh kph", "km/h", "mph"); unit("speed", 0.44704, "mph", "mph", "km/h"); unit("speed", 0.514444444, "kn knot knots", "kn", "km/h");
unit("area", 1, "m2 m² sqm", "m²", "sqft"); unit("area", 1e6, "km2 km²", "km²", "ha"); unit("area", 1e4, "ha hectare hectares", "ha", "acre"); unit("area", 0.09290304, "sqft ft2 ft²", "sq ft", "m2"); unit("area", 4046.8564224, "acre acres", "acres", "ha");
unit("time", 1, "s sec second seconds", "s"); unit("time", 1e-3, "ms", "ms"); unit("time", 60, "min minute minutes", "min"); unit("time", 3600, "h hr hour hours", "h"); unit("time", 86400, "d day days", "days"); unit("time", 604800, "week weeks", "weeks"); unit("time", 31557600, "year years", "years");
[["k", "K"], ["m", "M"], ["g", "G"], ["t", "T"]].forEach((p, i) => { const d = Math.pow(1000, i + 1), b = Math.pow(1024, i + 1), u = p[1];
    unit("data", d * 8, `${p[0]}b ${u}B`, u + "B", `${p[0]}ib`); unit("data", b * 8, `${p[0]}ib ${u}iB`, u + "iB", `${p[0]}b`); unit("data", d, `${p[0]}bit ${p[0]}bits ${u}b`, u + "bit", `${p[0]}b`); });
unit("data", 8, "byte bytes B", "bytes"); unit("data", 1, "bit bits", "bits");
unit("energy", 1, "j joule joules", "J"); unit("energy", 1000, "kj", "kJ", "kcal"); unit("energy", 4184, "kcal", "kcal", "kj"); unit("energy", 3.6e6, "kwh", "kWh", "kj"); unit("energy", 3600, "wh", "Wh");
unit("power", 1, "w watt watts", "W"); unit("power", 1000, "kw", "kW", "hp"); unit("power", 745.69987158, "hp", "hp", "kw");
unit("pressure", 1, "pa", "Pa"); unit("pressure", 1e5, "bar", "bar", "psi"); unit("pressure", 6894.757293, "psi", "psi", "bar"); unit("pressure", 101325, "atm", "atm", "bar"); unit("pressure", 1000, "kpa", "kPa", "psi");
unit("angle", 1, "rad radian radians", "rad", "deg"); unit("angle", Math.PI / 180, "deg degree degrees °", "°", "rad");
unit("heat", 0, "c °c celsius", "°C", "f"); unit("heat", 0, "f °f fahrenheit", "°F", "c"); unit("heat", 0, "k kelvin", "K", "c");
const KELVIN = { "°C": [v => v + 273.15, v => v - 273.15], "°F": [v => (v + 459.67) * 5 / 9, v => v * 9 / 5 - 459.67], "K": [v => v, v => v] };
const MONEY = "eur usd jpy bgn czk dkk gbp huf pln ron sek chf isk nok try aud brl cad cny hkd idr ils inr krw mxn myr nzd php sgd thb zar".split(" ");
const SIGNS = { "$": "usd", "€": "eur", "£": "gbp", "¥": "jpy", "₹": "inr", "₩": "krw", "rp": "idr", "rupiah": "idr", "dollar": "usd", "dollars": "usd", "euro": "eur", "euros": "eur", "yen": "jpy", "rm": "myr" };
const money = w => { const c = own(SIGNS, w.toLowerCase()) || w.toLowerCase(); return MONEY.includes(c) ? c : ""; };
const known = w => own(U, w) || own(U, w.toLowerCase());

function plain(v) { return String(Number(v.toPrecision(12))); }
function pretty(v, digits) {
    if (digits !== undefined) v = Number(v.toFixed(digits));
    const s = plain(v);
    if (s.includes("e")) return s.replace(/e\+?(-?\d+)/, " × 10^$1");
    const [a, b] = s.split(".");
    return a.replace(/\B(?=(\d{3})+$)/g, ",") + (b ? "." + b : "");
}

// What to show for this text: null, or { shown, copy, note } or { waits: true } while rates are missing.
// rates: { usd: per euro, ... } or null
function answer(text, rates) {
    let q = text.trim(), forced = q.startsWith("=");
    if (forced) q = q.slice(1).trim();
    q = q.replace(/\s*=$/, "");
    if (!q || !/[\dπ√]|pi|tau/i.test(q)) return null;
    try {
        const s = sum(q);
        if (s.plain && !forced && !/^0[xbo]/i.test(q)) return null;
        return { shown: pretty(s.value), copy: plain(s.value), note: q };
    } catch (e) {}
    try {
        let m = /^(.+?)\s+(?:to|in|as|ke)\s+(\S+)$/i.exec(q);
        const left = m ? m[1] : q, want = m ? m[2] : "";
        const base = own({ hex: [16, "0x"], bin: [2, "0b"], binary: [2, "0b"], oct: [8, "0o"], octal: [8, "0o"] }, want.toLowerCase());
        if (base) { const v = sum(left).value; if (v % 1 || Math.abs(v) > Number.MAX_SAFE_INTEGER) return null; const r = (v < 0 ? "-" : "") + base[1] + Math.abs(v).toString(base[0]); return { shown: r, copy: r, note: q }; }
        const sign = /^([$€£¥₹₩]|rp\.?)\s*([\d.,]+)$/i.exec(left);
        const n = sign ? [0, sign[2], sign[1].replace(".", "")] : /^(.*?[\d)!%])\s*([^\d\s()]\S*)$/.exec(left);
        if (!n) return null;
        const cash = money(n[2]);
        // nobody writes parts of a rupiah: 150.000 is a hundred and fifty thousand
        const v = sum(cash === "idr" && /^\d{1,3}(\.\d{3})+$/.test(n[1].trim()) ? n[1].replace(/\./g, "") : n[1]).value;
        if (cash) {
            const into = money(want);
            if (!into || into === cash) return null;
            if (!rates) return { waits: true };
            const per = c => c === "eur" ? 1 : rates[c];
            if (!per(cash) || !per(into)) return null;
            const r = v / per(cash) * per(into), places = ["idr", "jpy", "krw", "huf", "isk"].includes(into) ? 0 : Math.abs(r) < 1 ? 4 : 2;
            return { shown: pretty(r, places) + " " + into.toUpperCase(), copy: plain(Number(r.toFixed(places))), note: `${pretty(v)} ${cash.toUpperCase()}`, money: true };
        }
        const a = known(n[2]), b = want ? known(want) : a && a.other ? known(a.other) : null;
        if (!a || !b || a.kind !== b.kind || a === b) return null;
        const r = a.kind === "heat" ? KELVIN[b.shown][1](KELVIN[a.shown][0](v)) : v * a.to / b.to;
        const near = Number(r.toPrecision(r && Math.abs(r) < 1e6 ? 7 : 12));
        return { shown: `${pretty(near)} ${b.shown}`.replace(" °", b.shown === "°" ? "°" : " °"), copy: plain(near), note: `${pretty(v)} ${a.shown}` };
    } catch (e) { return null; }
}
