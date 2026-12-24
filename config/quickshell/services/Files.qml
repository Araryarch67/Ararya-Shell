pragma Singleton
import QtQuick
import Quickshell

// Small things about files that several places need
Singleton {
    readonly property var kinds: {
        const out = {};
        for (const [icon, list] of [["image", "png jpg jpeg webp gif svg avif bmp heic jxl tif tiff"], ["movie", "mp4 mkv webm mov avi m4v mpg wmv"], ["music_note", "mp3 flac ogg wav opus m4a aac"], ["picture_as_pdf", "pdf"], ["folder_zip", "zip tar gz xz zst 7z rar bz2"], ["album", "iso img"],
            ["code", "js ts jsx tsx py rs go c h cpp java kt lua sh qml html css json toml yaml yml php rb dart vue svelte xml sql"], ["table", "csv xlsx xls ods"], ["slideshow", "ppt pptx odp"], ["article", "md txt doc docx odt rtf log"], ["font_download", "ttf otf woff woff2"], ["deployed_code", "deb rpm appimage apk exe msi"]])
            for (const e of list.split(" ")) out[e] = icon;
        return out;
    }
    function ext(name) { const i = name.lastIndexOf("."); return i > 0 ? name.slice(i + 1).toLowerCase() : ""; }
    function icon(name, folder) { return folder ? "folder" : kinds[ext(name)] ?? "draft"; }
    function url(path) { return "file://" + path.split("/").map(encodeURIComponent).join("/"); }
    function size(n) {
        if (n < 1000) return n + " B";
        let u = -1;
        do { n /= 1000; u++; } while (n >= 999.5 && u < 3);
        return (n < 10 ? n.toFixed(1) : Math.round(n)) + " " + ["kB", "MB", "GB", "TB"][u];
    }
    function when(s) {
        const d = new Date(s * 1000), days = (Date.now() - d) / 86400000, en = Qt.locale("en_US");
        return d.toDateString() === new Date().toDateString() ? d.toLocaleTimeString(en, "hh:mm") : days < 300 && days > -1 ? d.toLocaleDateString(en, "d MMM") : d.toLocaleDateString(en, "d MMM yyyy");
    }
}
