#!/usr/bin/python3
"""Stream the Hyprland cursor position as `x y` lines on stdout.

Hyprland's request socket closes after each command, so we open a fresh short
connection per sample. Only changes are printed; the wallpaper keeps using the
last position while the pointer is still.
"""
import os
import socket
import sys
import time

path = sys.argv[1] if len(sys.argv) > 1 else ""
if not path:
    runtime = os.environ.get("XDG_RUNTIME_DIR", "")
    sig = os.environ.get("HYPRLAND_INSTANCE_SIGNATURE", "")
    if runtime and sig:
        path = f"{runtime}/hypr/{sig}/.socket.sock"

if not path:
    sys.exit(1)

last = None
while True:
    sock = None
    try:
        sock = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
        sock.settimeout(0.05)
        sock.connect(path)
        sock.sendall(b"cursorpos")
        raw = sock.recv(128).decode().strip()
        sock.close()
        left, right = raw.split(",", 1)
        line = f"{int(float(left.strip()))} {int(float(right.strip()))}"
        if line != last:
            sys.stdout.write(line + "\n")
            sys.stdout.flush()
            last = line
        time.sleep(1 / 72)
    except Exception:
        if sock is not None:
            try:
                sock.close()
            except Exception:
                pass
        time.sleep(0.15)
