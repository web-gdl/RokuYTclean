#!/usr/bin/env python3
"""Arranca el ZIP en brs-cli dentro de una pseudo-terminal, envía teclas por
ECP y guarda pantallazos (Ctrl+S). Uso: simulador.py ZIP SALIDA_DIR guion.txt
Guion: una orden por línea:  key Home | text guitarra | wait 2 | shot nombre"""
import os, pty, sys, time, subprocess, urllib.request, select, re, shutil

zip_path, out_dir, script = sys.argv[1], sys.argv[2], sys.argv[3]
os.makedirs(out_dir, exist_ok=True)
cli = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "tools", "node_modules", ".bin", "brs-cli")
env = dict(os.environ, COLUMNS="200", LINES="60")
pid, fd = pty.fork()
if pid == 0:
    os.chdir(out_dir)
    os.execve(cli, [cli, zip_path, "-a", "60", "-c", "0", "-e", "-s", "snap.png", "-y"], env)

log = open(os.path.join(out_dir, "console.txt"), "wb")
def pump(seconds):
    end = time.time() + seconds
    while time.time() < end:
        r, _, _ = select.select([fd], [], [], 0.1)
        if r:
            try:
                data = os.read(fd, 65536)
            except OSError:
                return
            log.write(data)
def ecp(path):
    try:
        urllib.request.urlopen(urllib.request.Request("http://127.0.0.1:8060" + path, data=b"", method="POST"), timeout=3).read()
    except Exception as e:
        print("ecp error", path, e)

pump(12)
for line in open(script):
    line = line.strip()
    if not line or line.startswith("#"):
        continue
    cmd, _, arg = line.partition(" ")
    if cmd == "key":
        ecp("/keypress/" + arg); pump(0.8)
    elif cmd == "text":
        for ch in arg:
            ecp("/keypress/Lit_" + urllib.request.quote(ch)); pump(0.4)
    elif cmd == "wait":
        pump(float(arg))
    elif cmd == "shot":
        before = set(os.listdir(out_dir))
        os.write(fd, b"\x13"); pump(2.5)
        new = [f for f in os.listdir(out_dir) if f not in before and f.endswith(".png")]
        target = os.path.join(out_dir, arg + ".png")
        if new:
            shutil.move(os.path.join(out_dir, new[0]), target)
        elif os.path.exists(os.path.join(out_dir, "snap.png")):
            shutil.move(os.path.join(out_dir, "snap.png"), target)
        print("shot", arg, os.path.exists(target))
    elif cmd == "sh":
        res = subprocess.run(arg, shell=True, capture_output=True, text=True, timeout=30)
        with open(os.path.join(out_dir, "sh.txt"), "a") as f:
            f.write("$ " + arg + "\n" + res.stdout + res.stderr + "\n")
        pump(0.5)
    elif cmd == "launch":
        ecp("/launch/dev?" + arg); pump(2)
try:
    os.kill(pid, 9)
except Exception:
    pass
log.close()
text = open(os.path.join(out_dir, "console.txt"), "rb").read().decode("utf-8", "replace")
text = re.sub(r"\x1b\[[0-9;?]*[A-Za-z]", "", text)
errs = [l for l in text.splitlines() if re.search(r"ERROR|Crash|crash|BRIGHTSCRIPT|Runtime|runtime|Type Mismatch|Invalid|STOP", l) and "Gateway" not in l and "ParseJSON" not in l]
print("\n".join(errs[-40:]) or "sin errores en consola")
