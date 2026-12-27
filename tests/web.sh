#!/usr/bin/env bash
# Ararya Dev: sites, PHP, HTTPS, databases, mail. In a home of its own; systemd is played by a script here that really runs the units.
# What is not installed is skipped. "web.sh laravel" also makes a real Laravel app, which needs the internet.
set -euo pipefail
S=${SCRIPTS:-$HOME/.config/quickshell/scripts}; T=$(mktemp -d); mkdir -p "$T"/{home,bin,run,pids}
ok() { echo "ok   $1"; }; no() { echo "FAIL $1"; [ ! -e "$T/out" ] || tail -20 "$T/out"; for l in "$T"/pids/*.log; do [ ! -s "$l" ] || { echo "--- $l"; tail -5 "$l"; }; done; exit 1; }
export HOME=$T/home XDG_RUNTIME_DIR=$T/run XDG_CONFIG_HOME=$T/home/.config XDG_DATA_HOME=$T/home/.local/share XDG_CACHE_HOME=$T/home/.cache T
trap 'for p in "$T"/pids/*.pid; do [ ! -e "$p" ] || kill -- -$(cat "$p") 2>/dev/null || true; done; sleep .5; rm -rf "$T"' EXIT
cat > "$T/bin/systemctl" <<'P'
#!/usr/bin/python3 -I
import os, shlex, signal, subprocess, sys, time
from pathlib import Path
T = Path(os.environ["T"]); a = sys.argv[1:]; mine = "--user" in a; a = [x for x in a if x != "--user"]; U = Path(os.environ["XDG_CONFIG_HOME"]) / "systemd/user"
w, us = a[0], [x for x in a[1:] if not x.startswith("-")]
def pid(u):
    try: p = int((T / "pids" / (u + ".pid")).read_text()); os.kill(p, 0); return p if "Z" not in Path(f"/proc/{p}/stat").read_text().rsplit(")", 1)[1].split()[0] else 0
    except (OSError, ValueError): return 0
def get(u, k): return [l.partition("=")[2] for l in (U / u).read_text().splitlines() if l.startswith(k + "=")]
def words(s): return [x.replace("%%", "%").replace("$$", "$") for x in shlex.split(s)]
def start(u):
    if pid(u) or not (U / u).exists() or u.endswith(".timer"): return
    e = dict(os.environ) | dict(x.split("=", 1) for l in get(u, "Environment") for x in words(l))
    for l in get(u, "ExecStartPre"): subprocess.run(words(l))
    p = subprocess.Popen(words(get(u, "ExecStart")[0]), env=e, cwd=(get(u, "WorkingDirectory") or [os.environ["HOME"]])[0], stdin=subprocess.DEVNULL, stdout=open(T / "pids" / (u + ".log"), "a"), stderr=subprocess.STDOUT, start_new_session=True)
    (T / "pids" / (u + ".pid")).write_text(str(p.pid)); time.sleep(.5)
def stop(u):
    if p := pid(u):
        os.killpg(p, signal.SIGTERM)
        for _ in range(100):
            if not pid(u): break
            time.sleep(.1)
if w == "is-active":
    l = ["active" if mine and pid(u) else "inactive" for u in us]; print("\n".join(l)); sys.exit("active" not in l)
if not mine: sys.exit(1)
for u in us:
    if w in ("stop", "restart"): stop(u)
    if w in ("start", "restart"): start(u)
    if w == "reload": sys.exit(subprocess.run(words(get(u, "ExecReload")[0]), stdout=open(T / "pids" / (u + ".log"), "a"), stderr=subprocess.STDOUT).returncode)
P
cat > "$T/bin/systemd-run" <<'P'
#!/usr/bin/python3 -I
import os, subprocess, sys
a = sys.argv[1:]; i = a.index("--"); o, cmd = a[:i], a[i + 1:]; u = o[o.index("--unit") + 1]; e = dict(os.environ) | dict(x[9:].split("=", 1) for x in o if x.startswith("--setenv="))
p = subprocess.Popen(cmd, env=e, cwd=o[o.index("--working-directory") + 1], stdin=subprocess.DEVNULL, stdout=open(f"{os.environ['T']}/pids/{u}.log", "w"), stderr=subprocess.STDOUT, start_new_session=True); open(f"{os.environ['T']}/pids/{u}.pid", "w").write(str(p.pid))
P
printf '#!/bin/bash\nwhile [ $# -gt 0 ]; do [ "$1" != -u ] || u=$2; shift; done; cat "$T/pids/$u.log" 2>/dev/null\n' > "$T/bin/journalctl"
chmod +x "$T"/bin/*; export PATH=$T/bin:$PATH
w() { python3 -I "$S/web.py" "$@" || true; }
j() { w state | python3 -Ic "import json,sys; s=json.load(sys.stdin); x={i['name']: i for i in s['sites']}; v={i['id']: i for i in s['services']}; print($1)"; }
mkdir -p "$HOME"/Sites/{blog/public,shop,"Old Site",api,.hidden}; echo '<?php echo "hi ", $_SERVER["HTTPS"] ?? "plain", " ", PHP_VERSION;' | tee "$HOME/Sites/blog/public/index.php" > "$HOME/Sites/shop/index.php"
: > "$HOME/Sites/blog/artisan"; echo static > "$HOME/Sites/Old Site/index.html"; printf 'APP_NAME=Laravel\nAPP_URL=http://blog.localhost:8480\n# DB_HOST=127.0.0.1\nDB_CONNECTION=sqlite\nKEEP="a b"\n' > "$HOME/Sites/blog/.env"
echo 'module x' > "$HOME/Sites/api/go.mod"; echo 'func main() { http.ListenAndServe(":"+os.Getenv("PORT"), nil) }' > "$HOME/Sites/api/main.go"
mkdir -p "$HOME"/Sites/{tool,desk,notes}; echo 'module y' > "$HOME/Sites/tool/go.mod"; echo '[dependencies]' > "$HOME/Sites/notes/Cargo.toml"; echo '{"scripts":{"dev":"vite"},"devDependencies":{"vite":"7","electron":"40"}}' > "$HOME/Sites/desk/package.json"
[ "$(j 'sorted((n, i["kind"]) for n, i in x.items())')" = "[('api', 'Go'), ('blog', 'Laravel'), ('old-site', 'Static'), ('shop', 'PHP')]" ] && ok "every web project in Sites is a site, other programs are not" || no "sites"
w link tool2 "$HOME/Sites/tool" | grep -q "not look like a web project" && ok "a program without pages is not made a site" || no "link a program"
w proxy bad http://example.com:80 | grep -q "on this computer" && w proxy vite localhost:5173 | grep -q done && ok "a name for a server that runs already" || no "proxy"
w env blog DB_HOST "x y" > /dev/null; [ "$(sed -n 3p "$HOME/Sites/blog/.env")" = 'DB_HOST="x y"' ] && [ "$(w env blog KEEP)" = "a b" ] && [ "$(wc -l < "$HOME/Sites/blog/.env")" = 5 ] && ok ".env keeps its order" || no ".env"
w secure blog | grep -q done; [ "$(w env blog APP_URL)" = https://blog.localhost:8443 ] && ok "HTTPS changes the address of the app too" || no "APP_URL"
w park / | grep -q smaller && ok "not the whole disk as sites" || no "park"
w new "My Kit" --kit nothing | grep -q "starter kits are" && w new blog | grep -q "already a site" && w clone "file:///etc" x | grep -q "Git address" && ok "a new site says what is wrong" || no "new"
mkdir "$HOME/other"; echo x > "$HOME/other/index.html"; (cd "$HOME/other" && w link mine > /dev/null); [ "$(j 'x["mine"]["linked"]')" = True ] || no "link"; w unlink mine > /dev/null; [ -e "$HOME/other/index.html" ] && [ "$(j '"mine" in x')" = False ] && ok "link and unlink leave the folder alone" || no "unlink"

w service start mail | grep -q done || no "mail does not start"
python3 -I - "$(j 'v["mail"]["port"]')" <<'P'
import smtplib, sys
from email.message import EmailMessage
m = EmailMessage(); m["Subject"] = "Halo ✓"; m["From"] = "a@x.test"; m["To"] = "b@y.test"; m.set_content("Plain\n.dot\n"); m.add_alternative('<style>b{}</style><b>Hi</b> <a href="https://x.test/reset?a=1&amp;b=2">go</a><script>1</script>', subtype="html"); m.add_attachment(b"123", maintype="application", subtype="pdf", filename="../a.pdf")
with smtplib.SMTP("127.0.0.1", int(sys.argv[1])) as s: s.login("Blog", "x"); s.send_message(m)
P
id=$(w mail | python3 -Ic 'import json,sys; print(json.load(sys.stdin)[0]["id"])'); w read "$id" > "$T/out"
python3 -Ic 'import json,sys; m=json.load(open(sys.argv[1])); assert m["subject"]=="Halo ✓" and m["who"]=="Blog" and ".dot" in m["text"] and m["links"]==["https://x.test/reset?a=1&b=2"] and m["html"], m' "$T/out" && ok "mail is caught and readable" || no "mail"
printf '#!/bin/sh\nexit 0\n' > "$T/bin/xdg-open"; chmod +x "$T/bin/xdg-open"; w show "$id" > /dev/null; [ -z "$(find "$T" -name '*a.pdf' ! -path '*/mail/*')" ] && ok "attachments stay in their folder" || no "attachment left its folder"

w own '{"name":"my thing","cmd":"sleep 60"}' > /dev/null; w service start my-thing | grep -q done && [ "$(j 'v["my-thing"]["on"]')" = True ] && w service stop my-thing | grep -q done && [ "$(j 'v["my-thing"]["on"]')" = False ] && ok "a service of your own" || no "own service"
w own '{"name":"bad","cmd":"exit 3"}' > /dev/null; w service start bad | grep -q "stopped right away" && ok "one that ends at once says so" || no "bad service"
w group '{"name":"work","sites":[],"services":["mail","my-thing"]}' > /dev/null; w group start work > /dev/null; [ "$(j 'v["my-thing"]["on"] and v["mail"]["on"]')" = True ] && w group stop work > /dev/null && [ "$(j 'v["my-thing"]["on"] or v["mail"]["on"]')" = False ] && ok "groups start and stop together" || no "group"
w cron '{"name":"tick","cmd":"date","every":"hour"}' > /dev/null; grep -q "OnCalendar=hourly" "$XDG_CONFIG_HOME/systemd/user/ararya-dev-cron-tick.timer" && w cron '{"name":"tick","remove":true}' > /dev/null && [ ! -e "$XDG_CONFIG_HOME/systemd/user/ararya-dev-cron-tick.timer" ] && ok "cron jobs come and go" || no "cron"
python3 -Ic 'import sqlite3,sys; c=sqlite3.connect(sys.argv[1]); c.execute("create table \"a b\"(x,y)"); c.execute("insert into \"a b\" values(1,null)"); c.commit()' "$T/t.sqlite"; w look sqlite "$T/t.sqlite" "a b" | grep -q '\["1", "NULL"\]' && w look sqlite "$T/t.sqlite" 'a"; drop table x' | grep -q "no such table" && ok "looks into a database" || no "look"
for k in mariadb postgresql; do
    [ "$(j "v['$k']['have']")" = True ] || { echo "skip $k is not installed"; continue; }
    w service start $k > "$T/out"; grep -q done "$T/out" || no "$k"
    w db create shop --on $k | grep -q done; w db create 'x`; drop' --on $k | grep -q "Use letters" || no "$k took a strange name"
    printf 'CREATE TABLE t (a int, b varchar(20));\nINSERT INTO t VALUES (1, NULL);\n' > "$T/in.sql"; w db import copy "$T/in.sql" --on $k > "$T/out"; w look $k copy t > "$T/out"; grep -q '\["1", "NULL"\]' "$T/out" || no "$k import"
    f=$(w db backup copy --on $k | grep -o "copy-[^\"]*sql"); w db restore "$f" --on $k > "$T/out"; w look $k copy t | grep -q '\["1", "NULL"\]' && ok "$k: a backup is put back" || no "$k restore"
    w db drop copy --on $k > "$T/out"; grep -q kept "$T/out" && [ "$(j "[d['name'] for d in v['$k']['dbs']]")" = "['shop']" ] && grep -q "INSERT\|COPY" "$HOME"/.local/share/ararya/dev/backups/copy-*.$k.sql && ok "$k: create, import, look, drop with a backup" || no "$k drop"
done
for k in valkey memcached; do [ "$(j "v['$k']['have']")" = True ] || { echo "skip $k is not installed"; continue; }; w service start $k > "$T/out"; grep -q done "$T/out" && w service stop $k | grep -q done && ok "$k" || no "$k"; done

if [ ! -x /usr/bin/caddy ] || [ ! -x /usr/bin/php-fpm ]; then echo "skip Caddy or PHP-FPM is not installed"; exit 0; fi
w start > "$T/out"; grep -q done "$T/out" || no "start"
c() { curl -sS -m 10 --resolve "*:8480:127.0.0.1" --resolve "*:8443:127.0.0.1" "$@"; }
# has WORD URL: the whole page first; grep -q hangs up in the middle of a long one, and curl calls that an error
has() { local word=$1; shift; c "$@" > "$T/page" || return 1; grep -qi "$word" "$T/page"; }
has "hi plain" http://shop.localhost:8480/ && ok "PHP answers" || no "no PHP"
has "hi on" --cacert "$HOME/.local/share/ararya/dev/ca/root.crt" https://blog.localhost:8443/ && ok "HTTPS with a certificate of its own" || no "HTTPS"
[ "$(c -o /dev/null -w '%{http_code}' http://shop.localhost:8480/.env)" = 404 ] && [ "$(c -o /dev/null -w '%{http_code}' http://nobody.localhost:8480/)" = 404 ] && ok "secrets and unknown names are a 404" || no "404"
w stop shop > /dev/null; [ "$(c -o /dev/null -w '%{http_code}' http://shop.localhost:8480/)" = 404 ] && w start shop > /dev/null && has "hi plain" http://shop.localhost:8480/ && ok "stop and start one site" || no "stop one"
mkdir -p "$T/dev"; ln -s /usr/bin/* "$T/dev/" 2>/dev/null || true; rm -f "$T/dev/cloudflared"; printf '#!/bin/sh\nexec sleep 60\n' > "$T/dev/cloudflared"; chmod +x "$T/dev/cloudflared"; export ARARYA_DEV_BIN=$T/dev
    ln -sf "$T/dev/cloudflared" "$T/bin/cloudflared"; echo secret > "$HOME/Sites/shop/dump.sql"; echo secret > "$HOME/Sites/shop/wp-config.php.bak"
    w run shop share > "$T/out"; grep -q done "$T/out" || no share; at=$(j 'x["shop"]["share"]')
    code() { c -o /dev/null -w '%{http_code}' -H "Host: some-words.trycloudflare.com" "http://127.0.0.1:$at$1"; }
    [ "$(code /)" = 200 ] && [ "$(code /dump.sql)$(code /wp-config.php.bak)$(code /.env)$(code /DUMP.SQL)" = 404404404404 ] && [ "$(c -o /dev/null -w '%{http_code}' http://shop.localhost:8480/dump.sql)" = 200 ] && ok "a shared site keeps copies of databases and settings to itself" || no "shared secrets"
    w halt shop share > /dev/null; rm "$HOME"/Sites/shop/{dump.sql,wp-config.php.bak}; unset ARARYA_DEV_BIN
python3 -I - "$S" <<'P' && ok "a backup that does not go in leaves the database as it was, and one odd name does not stop the others" || no "restore"
import sys, types; sys.path.insert(0, sys.argv[1]); from parts.web import backups, base as web, databases, systemd
from pathlib import Path
at = web.DATA / "backups"; at.mkdir(parents=True, exist_ok=True); now = {"my-app": "new", "a;b": "x"}; systemd.active = lambda *a: a
(at / "my-app-20260101-000000.mariadb.sql").write_text("old"); (at / "my-app-20260102-000000.mariadb.sql").write_text("broken")
databases.databases = lambda k: [{"name": n} for n in now] if k == "mariadb" else []
def dump(k, n): databases.known(n); f = at / f"{n}-20260201-000000.{k}.sql"; f.write_text(now[n]); return f
def sql(k, s, db="", raw=False, stdin=None):
    if raw:
        t = stdin.read().decode()
        if t == "broken": raise web.Stop("bad line")
        now[db] = t
    elif s.startswith("DROP"): now.pop(s.split("`")[1], None)
    elif s.startswith("CREATE"): now[s.split("`")[1]] = ""
backups.backup, databases.sql = dump, sql
backups.undo("my-app-20260101-000000.mariadb.sql"); assert now["my-app"] == "old"
try: backups.undo("my-app-20260102-000000.mariadb.sql"); assert 0
except web.Stop: assert now["my-app"] == "old", now
try: backups.backups(); assert 0
except web.Stop as e: assert "1 kept" in str(e) and "a;b" in str(e), e
try: backups.undo("../x"); assert 0
except web.Stop: pass
for f in at.glob("my-app*"): f.unlink()
P
python3 -I - "$S" <<'P' && ok "Apache and nginx: a shared site has its own door, and an unknown name leads nowhere" || no "doors"
import sys; sys.path.insert(0, sys.argv[1]); from parts.web import config, rules
c = config.load(); c["sites"].update({"shop": {"server": "apache", "share": 8500, "with": ["share"]}}); a = rules.apache(c); c["sites"]["shop"]["server"] = "nginx"; n = rules.nginx(c)
assert "Listen 127.0.0.1:13500" in a and "127.0.0.1:13500>" in a and a.index("nothing.invalid") < a.index("shop.localhost") and "listen 127.0.0.1:13500 default_server" in n and "reverse_proxy 127.0.0.1:13500" in rules.caddyfile(c, False)
P
for k in apache nginx; do
    [ "$(j "s['$k']")" = True ] || { echo "skip $k is not installed"; continue; }
    [ $k = nginx ] || printf 'RewriteEngine On\nRewriteRule ^pretty$ index.php\n' > "$HOME/Sites/shop/.htaccess"
    w server shop $k > "$T/out"; sleep .5; c http://shop.localhost:8480/$([ $k = nginx ] || echo pretty) > "$T/out"; grep -q "hi plain" "$T/out" && ok "the same site with $k" || no "$k"
done
w server shop caddy > /dev/null
if [ "${1:-}" = laravel ]; then
    w new "First App" --db "$([ -x /usr/bin/mariadbd ] && echo mariadb || echo sqlite)" --git > "$T/out"; tail -1 "$T/out" | grep -q '"done": true' || no "new Laravel app"
    has laravel http://first-app.localhost:8480/ && ok "a new Laravel app answers" || no "Laravel does not answer"
    w run first-app queue | grep -q done && [ "$(j 'x["first-app"]["running"]')" = "['queue']" ] && ok "its queue runs" || no "queue"
    (cd "$HOME/Sites/first-app" && w artisan about) | grep -qi "laravel version" && ok "artisan" || no "artisan"
    if ! git -C "$HOME/Sites/first-app" rev-parse -q --verify HEAD > /dev/null; then       # Git knows no name here, as on a new computer
        w workspace first-app new-look > "$T/out" 2>&1 || true; grep -q "Commit something" "$T/out" && [ ! -e "$HOME/Sites/first-app-new-look" ] && ok "no copy of a project without a commit" || no "workspace without a commit"
        git -C "$HOME/Sites/first-app" -c user.name=T -c user.email=t@example.test commit -qm one
    fi
    w workspace first-app new-look > "$T/out"; has laravel http://first-app-new-look.localhost:8480/ && ok "a workspace on another branch" || no "workspace"
    w new Press --kit wordpress > "$T/out"; [ ! -x /usr/bin/mariadbd ] || { has wordpress -L http://press.localhost:8480/ && ok "WordPress" || no "WordPress"; }
fi
w stop > /dev/null; ! c http://shop.localhost:8480/ > /dev/null 2>&1 && [ "$(j 's["on"]')" = False ] && ok "everything stops" || no "still on"
