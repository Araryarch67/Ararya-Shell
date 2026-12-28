"""PHP versions: the one of Arch, php-legacy, and php83 and the like from the AUR."""
import contextlib, json, os
from pathlib import Path
from .base import BIN, CONF, DATA, LIMITS, MINE, put, run, Stop, text

_php = None

def phps():
    global _php
    if _php is not None: return _php
    _php = {}
    for cli, fpm in BIN.phps():
        code, out = run(cli, "-r", 'echo json_encode([PHP_VERSION, get_loaded_extensions(), ini_get("extension_dir"), get_loaded_extensions(true)]);')
        with contextlib.suppress(ValueError, IndexError):
            v, ext, at, zend = json.loads(out[out.index("["):]); k = ".".join(v.split(".")[:2])
            if k not in _php or fpm and not _php[k]["fpm"]: _php[k] = dict(id=k, version=v, cli=str(cli), fpm=str(fpm or ""), have=[x.lower() for x in ext + zend], dir=at)
    return _php

def default(c): return c["php"] if c["php"] in phps() else next(iter(phps()), "")

def ini(k, c):
    """Arch leaves most extensions switched off in php.ini. This adds them for the sites, without touching /etc."""
    p = phps()[k]; l = ["; " + MINE[2:]]
    for x in ("bcmath", "curl", "exif", "gd", "gettext", "iconv", "intl", "mysqli", "pdo_mysql", "pdo_sqlite", "sqlite3", "pdo_pgsql", "pgsql", "sodium", "zip", "sockets", "igbinary", "redis"):
        if x not in p["have"] and (Path(p["dir"]) / (x + ".so")).exists(): l.append("extension=" + x)
    lim = LIMITS | c["limits"]
    l += [f"{a}={b}" for a, b in lim.items()] + [f"post_max_size={lim['upload_max_filesize']}", "display_errors=On", "display_startup_errors=On", "error_reporting=E_ALL", "opcache.revalidate_freq=0"]
    if c["xdebug"] and (Path(p["dir"]) / "xdebug.so").exists():
        if "xdebug" not in p["have"]: l.append("zend_extension=xdebug")
        l += ["xdebug.mode=debug,develop", "xdebug.start_with_request=trigger", "xdebug.client_host=127.0.0.1", "xdebug.client_port=9003", "xdebug.log_level=0"]
    return "\n".join(l) + "\n" + text(CONF / "ararya/dev/php.ini")

def scan(k):
    """Where PHP reads more settings: its usual place, then ours. PHP from Nix has its extensions in a file of its own"""
    own = Path(phps()[k]["cli"]).resolve().parent.parent / "lib"
    return f"{own if str(own).startswith('/nix/store/') and (own / 'php.ini').exists() else ''}:{DATA / 'php' / k / 'conf'}"

def around(k, c):
    """The surroundings in which php, composer and npm use the version of a site."""
    if not k: raise Stop("PHP is missing. Set Ararya Dev up first")
    d = DATA / "php" / k; put(d / "conf/ararya.ini", ini(k, c)); (d / "bin").mkdir(parents=True, exist_ok=True)
    l = d / "bin/php"
    if not l.is_symlink() or os.readlink(l) != phps()[k]["cli"]: l.unlink(missing_ok=True); l.symlink_to(phps()[k]["cli"])
    return os.environ | {"PHP_INI_SCAN_DIR": scan(k), "PATH": f"{d / 'bin'}:{os.environ.get('PATH', '/usr/bin')}", "COMPOSER_NO_INTERACTION": "1"}

def _php_reset():
    global _php; _php = None
