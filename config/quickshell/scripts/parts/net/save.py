"""Writing networks to NetworkManager. Our library can be newer than NetworkManager itself (Slackware 15, or where it comes from Nix):
then it sends settings the other side has never heard of, and nothing at all would be saved. Those are left out."""
import re
import gi
gi.require_version("NM", "1.0")
from gi.repository import GLib, NM

UNKNOWN = re.compile(r"([\w-]+)\.([\w-]+): unknown property")
def data(c): return c.to_dbus(NM.ConnectionSerializationFlags.ALL)
def without(d, message):
    """the same settings without the one that the message complains about, or None when it is about something else"""
    m = UNKNOWN.search(message or ""); found = False; out = {}
    if not m: return None
    for i in range(d.n_children()):
        e = d.get_child_value(i); name = e.get_child_value(0).get_string(); s = e.get_child_value(1); out[name] = {}
        for j in range(s.n_children()):
            p = s.get_child_value(j); key = p.get_child_value(0).get_string()
            if (name, key) == (m[1], m[2]): found = True
            else: out[name][key] = p.get_child_value(1).get_variant()
    return GLib.Variant("a{sa{sv}}", out) if found else None


def change(c, d, done):
    """done gets what went wrong, or nothing"""
    def ended(s, r):
        try: s.update2_finish(r)
        except GLib.Error as e:
            less = without(d, e.message)
            return done(e.message) if less is None else change(c, less, done)
        done("")
    c.update2(d, NM.SettingsUpdate2Flags.TO_DISK, None, None, ended)


def join(client, conn, device, ap, done):
    """a new network. done gets the connection that is being made, and what went wrong"""
    def up(cl, r):
        try: done(cl.activate_connection_finish(r), "")
        except GLib.Error as e: done(None, e.message)
    def add(d):
        def added(cl, r):
            try: c = cl.add_connection2_finish(r)
            except GLib.Error as e:
                less = without(d, e.message)
                return done(None, e.message) if less is None else add(less)
            cl.activate_connection_async(c[0] if isinstance(c, tuple) else c, device, ap, None, up)
        client.add_connection2(d, NM.SettingsAddConnection2Flags.TO_DISK, None, False, None, added)
    def first(cl, r):
        try: done(cl.add_and_activate_connection_finish(r), "")
        except GLib.Error as e:
            less = without(data(conn), e.message)
            done(None, e.message) if less is None else add(less)
    client.add_and_activate_connection_async(conn, device, ap, None, first)
