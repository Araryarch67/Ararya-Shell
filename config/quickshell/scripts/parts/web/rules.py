"""The configuration written for Caddy, Apache and nginx."""
import json
from pathlib import Path
from . import projects, versions
from .places import near
from .base import APACHE, CONF, DATA, DOOR, HTTP, HTTPS, LIMITS, MINE, NGINX, PMA, RUN

def q(s): return json.dumps(str(s), ensure_ascii=False)

def caddyfile(c, plain):
    ca = DATA / "ca"
    out = [MINE, "{", f"\tadmin unix/{RUN}/caddy.sock", f"\thttp_port {HTTP}", f"\thttps_port {HTTPS}", "\tdefault_bind 127.0.0.1 [::1]", f"\tstorage file_system {q(DATA / 'caddy')}", "\tskip_install_trust", "\tauto_https disable_redirects",
        "\tservers {", "\t\tprotocols h1 h2", "\t}", "\tlog {", "\t\tlevel WARN", "\t}"]
    if (ca / "root.crt").exists(): out += ["\tpki {", "\t\tca local {", "\t\t\tname \"Ararya Dev\"", "\t\t\troot {", f"\t\t\t\tcert {q(ca / 'root.crt')}", f"\t\t\t\tkey {q(ca / 'root.key')}", "\t\t\t}", "\t\t}", "\t}"]
    out += ["}", "", "(hidden) {", "\t@hidden {", "\t\tpath_regexp (^|/)\\.|/(composer\\.(json|lock)|artisan)$", "\t\tnot path /.well-known/*", "\t}", "\terror @hidden 404", "}", "",
        # what the whole internet must never see, when a site is shared: copies of databases and settings, logs, keys, and code of others
        "(closed) {", "\t@closed path_regexp (?i)\\.(sql|sqlite3?|db|bak|old|orig|swp|log|pem|key|env|ya?ml|ini|sh)(\\.(gz|zip|bz2|xz))?$|/(vendor|node_modules)/.*\\.php$|/storage/(logs|framework)/|/(package(-lock)?|composer)\\.json$|/wp-config[^/]*$|~$", "\terror @closed 404", "}", ""]
    def body(s, extra=()):
        if s["proxy"]: return [f"\treverse_proxy {s['proxy']}"]
        mine = CONF / "ararya/dev/caddy" / (s["name"] + ".caddy"); own = [f"\timport {q(mine)}"] if mine.is_file() else []
        if s["app"]: return own + [f"\treverse_proxy 127.0.0.1:{s['port'] or 1}", "\thandle_errors 502 {", f"\t\trespond \"{s['name']} is not running. Start it in Ararya Dev.\" 502", "\t}"]
        if s["server"] != "caddy": return own + ["\timport hidden"] + (["\timport closed"] if extra else []) + [f"\treverse_proxy 127.0.0.1:{s['share'] + DOOR if extra else APACHE if s['server'] == 'apache' else NGINX}" + (" {" if extra else "")] + (["\t\theader_up X-Forwarded-Proto https", "\t}"] if extra else [])
        o = own + ["\timport hidden", *(["\timport closed"] if extra else []), f"\troot * {q(s['root'])}", "\tencode zstd gzip"]
        if s["kind"] != "Static":
            e = list(extra) + (["VAR_DUMPER_FORMAT server", "VAR_DUMPER_SERVER 127.0.0.1:9912"] if s["dumps"] else [])
            o += [f"\tphp_fastcgi unix/{RUN}/php-{s['php']}.sock" + (" {" if e else "")] + ["\t\tenv " + x for x in e] + (["\t}"] if e else [])
        return o + ["\tfile_server"]
    for s in projects.found(c).values():
        if s["off"]: continue
        n = s["name"] + ".localhost"
        if s["secure"]:
            out += [f"http://{n}, http://*.{n} {{", f"\tredir https://{{host}}{'' if plain else f':{HTTPS}'}{{uri}} 307", "}", f"https://{n}, https://*.{n} {{", "\ttls internal", *body(s), "}", ""]
        else: out += [f"http://{n}, http://*.{n} {{", *body(s), "}", ""]
        # what a tunnel reaches: any name, and PHP is told that the outside is HTTPS
        if s["share"] and "share" in s["wants"]: out += [f"http://:{s['share']} {{", *body(s, ["HTTPS on"]), "}", ""]
    if PMA.is_dir() and versions.default(c): out += ["http://phpmyadmin.localhost {", f"\troot * {PMA}", f"\tphp_fastcgi unix/{RUN}/php-{versions.default(c)}.sock {{", f"\t\tenv PHP_VALUE \"mysqli.default_socket={RUN}/mariadb.sock\"", "\t}", "\tfile_server", "}", ""]
    out += ["http:// {", "\trespond \"There is no site at {host}, or it is stopped. Your sites are in Ararya Dev.\" 404", "}", ""]
    return "\n".join(out)

def apache(c):
    """For sites that rely on .htaccess. Caddy stays in front, with the names and HTTPS."""
    mods = near(("httpd", "modules"), "/usr/lib/httpd/modules", "/usr/lib64/httpd/modules", "/usr/lib/apache2/modules", "/usr/lib64/apache2", "/usr/libexec/apache2"); types = near(("httpd", "conf/mime.types"), "/etc/httpd/conf/mime.types", "/etc/mime.types", "/etc/apache2/mime.types"); l = [MINE, f'ServerRoot "{DATA}"', f"Listen 127.0.0.1:{APACHE}", f'PidFile "{RUN}/httpd.pid"', f'DefaultRuntimeDir "{RUN}"', f'ErrorLog "{DATA}/apache.log"', "LogLevel warn", "ServerName localhost", f"TypesConfig {types}", "EnableSendfile on"]
    for m in ("mpm_event", "unixd", "authn_core", "authn_file", "authz_core", "authz_host", "authz_user", "auth_basic", "access_compat", "dir", "autoindex", "mime", "rewrite", "headers", "expires", "filter", "deflate", "alias", "env", "setenvif", "proxy", "proxy_fcgi", "negotiation"):
        if (mods / f"mod_{m}.so").exists(): l.append(f"LoadModule {m}_module {mods}/mod_{m}.so")
    l += ["SetEnvIf X-Forwarded-Proto https HTTPS=on", "DirectoryIndex index.php index.html", '<Directory "/">', "Require all denied", "</Directory>", '<FilesMatch "^\\.(ht|env|git)">', "Require all denied", "</FilesMatch>", '<LocationMatch "/\\.(?!well-known/)">', "Require all denied", "</LocationMatch>",
        f"<VirtualHost 127.0.0.1:{APACHE}>", "ServerName nothing.invalid", '<Location "/">', "Require all denied", "</Location>", "</VirtualHost>"]          # an unknown name must not end up at the first site
    for s in projects.found(c).values():
        if s["server"] != "apache" or s["off"] or s["app"] or s["proxy"]: continue
        n = s["name"] + ".localhost"; r = str(s["root"]).replace('"', '\\"')
        away = s["share"] + DOOR if s["share"] and "share" in s["wants"] else 0          # a tunnel comes under another name, so it has a door of its own
        l += [*([f"Listen 127.0.0.1:{away}"] if away else []), f"<VirtualHost 127.0.0.1:{APACHE}{f' 127.0.0.1:{away}' if away else ''}>", f"ServerName {n}", f"ServerAlias *.{n}", f'DocumentRoot "{r}"', f'<Directory "{r}">', "Options FollowSymLinks", "AllowOverride All", "Require all granted", "</Directory>", '<FilesMatch "\\.php$">', f'SetHandler "proxy:unix:{RUN}/php-{s["php"]}.sock|fcgi://localhost"', "</FilesMatch>", "</VirtualHost>"]
    return "\n".join(l) + "\n"

def nginx(c):
    t = RUN / "nginx"; etc = near(("nginx", "conf"), "/etc/nginx"); l = [MINE, f"pid {RUN}/nginx.pid;", "error_log stderr warn;", "daemon off;", "events {}", "http {", f"include {etc}/mime.types;", "default_type application/octet-stream;", "access_log off;", "types_hash_max_size 4096;", "server_names_hash_bucket_size 128;", f"client_max_body_size {(LIMITS | c['limits'])['upload_max_filesize'].replace('-1', '0')};",
        *[f"{k}_temp_path {t}/{k};" for k in ("client_body", "proxy", "fastcgi", "uwsgi", "scgi")], 'map $http_x_forwarded_proto $ararya_https { https on; default ""; }', f"server {{ listen 127.0.0.1:{NGINX} default_server; return 404; }}"]
    for s in projects.found(c).values():
        if s["server"] != "nginx" or s["off"] or s["app"] or s["proxy"]: continue
        n = s["name"] + ".localhost"; own = CONF / "ararya/dev/nginx" / (s["name"] + ".conf")
        l += ["server {", f"listen 127.0.0.1:{NGINX};", *([f"listen 127.0.0.1:{s['share'] + DOOR} default_server;"] if s["share"] and "share" in s["wants"] else []), f"server_name {n} *.{n};", f"root {q(s['root'])};", "index index.php index.html;", *([f"include {q(own)};"] if own.is_file() else []), "location / { try_files $uri $uri/ /index.php?$query_string; }", "location ~ /\\.(?!well-known) { return 404; }",
            f"location ~ \\.php$ {{ try_files $uri =404; include {etc}/fastcgi_params; fastcgi_param SCRIPT_FILENAME $realpath_root$fastcgi_script_name; fastcgi_param HTTPS $ararya_https if_not_empty; fastcgi_pass unix:{RUN}/php-{s['php']}.sock; }}", "}"]
    return "\n".join(l) + "\n}\n"
