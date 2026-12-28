"""What every part of Ararya Dev uses: folders, ports, what there is to install, and a few small helpers."""
import os, shutil, subprocess, sys
from pathlib import Path
from .places import Bin

HOME = Path.home()
if os.path.exists("/run/current-system/profile"): os.environ["PATH"] = os.environ.get("PATH", "") + f":{HOME}/.guix-profile/bin"          # Guix System, where that folder may be newer than the session
SELF = Path(__file__).resolve().parents[2] / "web.py"      # what systemd starts
PYTHON = shutil.which("python3") or sys.executable         # some systems have an old one in /usr/bin, or none
CONF = Path(os.environ.get("XDG_CONFIG_HOME") or HOME / ".config")
FILE = CONF / "ararya/dev.json"
DATA = Path(os.environ.get("XDG_DATA_HOME") or HOME / ".local/share") / "ararya/dev"
RUN = Path(os.environ.get("XDG_RUNTIME_DIR") or f"/run/user/{os.getuid()}") / "ararya-dev"
UNITS = CONF / "systemd/user"
BIN = Bin()
ROOTDIR = Path(os.environ.get("ARARYA_DEV_ETC") or "/etc/systemd/system")
HTTP, HTTPS, APACHE, NGINX, SHARE, APPS, DOOR = 8480, 8443, 8481, 8482, 8500, 8900, 5000
PMA = next((p for p in map(Path, ("/usr/share/phpMyAdmin", "/usr/share/phpmyadmin")) if (p / "index.php").exists()), Path("/usr/share/webapps/phpMyAdmin"))
NEED = ["php", "php-fpm", "php-sqlite", "php-gd", "composer", "caddy", "git", "unzip", "openssl", "nss"]
KITS = {"": "laravel/laravel", "react": "laravel/react-starter-kit", "vue": "laravel/vue-starter-kit", "svelte": "laravel/svelte-starter-kit", "livewire": "laravel/livewire-starter-kit"}
# other things that Composer or npm can start
MADE = {"symfony": ("Symfony", "symfony/skeleton"), "statamic": ("Statamic", "statamic/statamic"), "drupal": ("Drupal", "drupal/recommended-project"), "codeigniter": ("CodeIgniter", "codeigniter4/appstarter"), "cakephp": ("CakePHP", "cakephp/app"),
    "yii": ("Yii", "yiisoft/yii2-app-basic"), "slim": ("Slim", "slim/slim-skeleton"), "wordpress": ("WordPress", ""), "php": ("PHP", ""), "vite": ("Vite", "npm"), "next": ("Next.js", "npm"), "nuxt": ("Nuxt", "npm"), "astro": ("Astro", "npm")}
SERVICES = {"mariadb": dict(name="MariaDB", note="Speaks MySQL", port=3306, app="mariadbd", need=["mariadb"]),
    "postgresql": dict(name="PostgreSQL", note="", port=5432, app="postgres", need=["postgresql", "php-pgsql"]),
    "valkey": dict(name="Valkey", note="Speaks Redis: cache, queues and sessions", port=6379, app="valkey-server", need=["valkey"]),
    "meilisearch": dict(name="Meilisearch", note="Search for Laravel Scout", port=7700, app="meilisearch", need=["meilisearch"]),
    "memcached": dict(name="Memcached", note="Cache in memory", port=11211, app="memcached", need=["memcached"]),
    "rabbitmq": dict(name="RabbitMQ", note="Message queue. Log in with guest / guest", port=5672, app="rabbitmq-server", need=["rabbitmq"]),
    "mongodb": dict(name="MongoDB", note="Documents", port=27017, app="mongod", need=["mongodb-bin"], aur=True),
    "typesense": dict(name="Typesense", note="Search. The key is ararya", port=8108, app="typesense-server", need=["typesense-bin"], aur=True),
    "minio": dict(name="MinIO", note="Files like Amazon S3. Log in with ararya / ararya-dev", port=9000, app="minio", need=["minio-bin"], aur=True),
    "mail": dict(name="Mail", note="Catches every mail your sites send. Nothing leaves this computer", port=2525, app="", need=[])}
SQL = ("mariadb", "postgresql")
PROCS = {"app": "App", "vite": "Vite", "queue": "Queue", "schedule": "Schedule", "reverb": "Reverb", "dumps": "Dumps", "share": "Share"}
LIMITS = {"memory_limit": "512M", "upload_max_filesize": "128M", "max_execution_time": "60"}
MINE = "# Written by Ararya Dev. Changes here are lost"

class Stop(Exception): pass

def run(*a, t=30, **k):
    try: r = subprocess.run([str(x) for x in a], capture_output=True, text=True, errors="replace", timeout=t, **{"stdin": subprocess.DEVNULL, **k} if "input" not in k else k); return r.returncode, (r.stdout + r.stderr).strip()
    except FileNotFoundError: return 127, f"{a[0]} is not installed"
    except subprocess.TimeoutExpired: return 124, f"{Path(str(a[0])).name} did not answer in time"

def text(p, d=""):
    try: return Path(p).read_text(errors="replace")
    except OSError: return d

def put(p, s, mode=0o644):
    """Writes only what changed, in one go. Says whether it did."""
    p = Path(p)
    if text(p, None) == s: return False
    p.parent.mkdir(parents=True, exist_ok=True); t = p.with_name(p.name + ".new"); t.touch(mode=mode); os.chmod(t, mode); t.write_text(s); t.replace(p); return True

def missing(p): return run("pacman", "-T", *p)[1].split() if p else []
def short(p): p = Path(p); return "~/" + str(p.relative_to(HOME)) if p.is_relative_to(HOME) and p != HOME else str(p)
