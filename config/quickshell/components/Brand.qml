import QtQuick
import qs.config

// The real logo of a language, framework or database, out of the Nerd Font the shell already uses.
// What has no logo there gets a plain icon, never the logo of something else.
Item {
    id: root
    property string of
    property string other: "deployed_code"
    property int size: 24
    property color tone: Theme.text          // for logos that are black or white
    property bool plain: false               // in "tone", without the colours of the brand
    readonly property var logos: ({
        "laravel": ["\ue73f", "#ff2d20"],
        "react": ["\ue7ba", "#61dafb"],
        "vue": ["\ue8dc", "#42b883"],
        "svelte": ["\ue8b7", "#ff3e00"],
        "livewire": ["\ue822", "#fb70a9"],
        "wordpress": ["\ue70b", "#3a9bc9"],
        "symfony": ["\ue757", ""],
        "drupal": ["\ue742", "#0c93dd"],
        "codeigniter": ["\ue780", "#ee4323"],
        "cakephp": ["\ue77a", "#d33c43"],
        "yii": ["\ue782", "#40b3d8"],
        "php": ["\ue73d", "#8892bf"],
        "vite": ["\ue8d7", "#9d7bff"],
        "next.js": ["\ue83e", ""],
        "nuxt": ["\ue84b", "#00dc82"],
        "astro": ["\ue735", "#ff5d01"],
        "mariadb": ["\ue828", "#4fa3b8"],
        "postgresql": ["\ue76e", "#5b8fc7"],
        "memcached": ["\ue928", "#3aa39a"],
        "rabbitmq": ["\ue882", "#ff6600"],
        "mongodb": ["\ue7a4", "#47a248"],
        "node.js": ["\ue718", "#5fa04e"],
        "python": ["\ue73c", "#4b8bbe"],
        "django": ["\ue71d", "#2ba977"],
        "flask": ["\ue7dc", "#3babc3"],
        "fastapi": ["\ue7d5", "#009688"],
        "rails": ["\ue73b", "#d30001"],
        "go": ["\ue627", "#00add8"],
        "rust": ["\ue7a8", ""],
        "java": ["\ue738", "#f89820"],
        ".net": ["\ue77f", "#7d5bed"],
        "deno": ["\ue7c0", ""],
        "static": ["\ue736", "#e34f26"],
        "git": ["\ue702", "#f05032"],
        "apache": ["\ue72b", "#d22128"],
        "nginx": ["\ue776", "#009639"],
        "sqlite": ["\ue7c4", "#4b9fd5"],
        "angular": ["\ue753", "#dd0031"],
        "c++": ["\ue7a3", "#659ad2"],
        "sveltekit": ["\ue8b7", "#ff3e00"]
    })
    readonly property var logo: logos[of.toLowerCase()] ?? null
    implicitWidth: size; implicitHeight: size
    Text {
        anchors.centerIn: parent; visible: root.logo !== null
        text: root.logo?.[0] ?? ""; textFormat: Text.PlainText
        font { family: "Iosevka Nerd Font"; pixelSize: root.size }
        color: root.plain || !root.logo?.[1] ? root.tone : root.logo[1]
    }
    Icon { anchors.centerIn: parent; visible: root.logo === null; text: root.other; size: root.size; color: root.tone }
}
