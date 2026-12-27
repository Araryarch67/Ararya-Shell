#!/usr/bin/env python3
"""Ararya Dev: Laravel and PHP sites on this computer, each at its own address, with databases, HTTPS and caught mail.

  ararya dev                         what runs, and your sites
  ararya dev start | stop            everything on or off
  ararya dev start | stop SITE       one site with its helpers (Vite, queue, ...)
  ararya dev new NAME [--kit react|vue|svelte|livewire|wordpress|symfony|...] [--db sqlite|mariadb|postgresql] [--git]
  ararya dev clone ADDRESS [NAME]    a site from a Git address
  ararya dev park [FOLDER]           every folder in there becomes a site;   unpark FOLDER
  ararya dev link [NAME]             this folder becomes a site;             unlink NAME
  ararya dev proxy NAME ADDRESS      NAME.localhost for a server that runs already;  unlink NAME
  ararya dev php VERSION [SITE]      the PHP version for all sites, or for one
  ararya dev secure | unsecure SITE  HTTPS
  ararya dev run | halt SITE WHAT    vite, queue, schedule, reverb, dumps, share
  ararya dev service start | stop mariadb | postgresql | valkey | memcached | meilisearch | mail | ...
  ararya dev db list | create NAME | drop NAME | backup [NAME] | kept | restore BACKUP | import NAME FILE      (--on postgresql)
  ararya dev server SITE caddy | apache | nginx       Apache reads .htaccess
  ararya dev command SITE "COMMAND"  how an app that is not PHP starts. It gets its port in $PORT
  ararya dev tool SITE node@22       another version of Node, Python, Go, Ruby, Java, Bun ... for one site (mise)
  ararya dev workspace SITE BRANCH   a second copy of a site on another Git branch, with its own database
  ararya dev group start | stop NAME sites and services that belong together
  ararya dev env SITE [KEY [VALUE]]  reads or changes .env
  ararya dev open | logs | shell SITE
  ararya dev artisan | composer | tinker ...   in the folder you are in, with the PHP version of the site
  ararya dev setup | trust | untrust | off     asks for your password: packages and ports, HTTPS certificate, undo

Everything runs as you and listens only on this computer. Settings are in ~/.config/ararya/dev.json, databases in ~/.local/share/ararya/dev."""
import sys
from pathlib import Path
sys.dont_write_bytecode = True; sys.path.insert(0, str(Path(__file__).resolve().parent))
from parts.web.main import start

if __name__ == "__main__": start(__doc__)
