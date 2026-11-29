#!/usr/bin/env python3
"""Comprueba desde un ordenador de la misma red que YT Clean para Roku responde
como una tele DIAL, igual que lo vería la app de YouTube del celular.

Uso (con YT Clean abierta en la tele):
    python3 probar-dial.py               busca por SSDP en la red
    python3 probar-dial.py 192.168.1.50  prueba esa IP directamente (puertos 9087-9092)

Nota: consultar la app «YouTube» de la tele hace que YT Clean prepare la
sesión de envío con YouTube, igual que cuando la busca un celular.

Solo usa la biblioteca estándar de Python 3.
"""
import socket
import sys
import time
import urllib.request
import xml.etree.ElementTree as ET

DIAL = "urn:dial-multiscreen-org:service:dial:1"
SEARCH = ("M-SEARCH * HTTP/1.1\r\nHOST: 239.255.255.250:1900\r\nMAN: \"ssdp:discover\"\r\n"
          "MX: 2\r\nST: " + DIAL + "\r\n\r\n").encode()


def discover(seconds=4):
    found = {}
    sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM, socket.IPPROTO_UDP)
    sock.setsockopt(socket.IPPROTO_IP, socket.IP_MULTICAST_TTL, 2)
    sock.settimeout(0.5)
    end = time.time() + seconds
    sent = 0
    while time.time() < end:
        if time.time() > sent + 1.5:
            sock.sendto(SEARCH, ("239.255.255.250", 1900))
            sent = time.time()
        try:
            data, addr = sock.recvfrom(4096)
        except socket.timeout:
            continue
        headers = {}
        for line in data.decode("utf-8", "replace").split("\r\n")[1:]:
            if ":" in line:
                key, value = line.split(":", 1)
                headers[key.strip().upper()] = value.strip()
        if "LOCATION" in headers:
            found[headers["LOCATION"]] = (addr[0], headers.get("SERVER", ""))
    return found


def get(url, method="GET"):
    request = urllib.request.Request(url, method=method)
    with urllib.request.urlopen(request, timeout=6) as response:
        return response.status, dict(response.headers), response.read().decode("utf-8", "replace")


def check(location):
    print("\nDescripción:", location)
    status, headers, body = get(location)
    app_url = headers.get("Application-URL") or headers.get("application-url")
    name = ""
    try:
        root = ET.fromstring(body)
        node = root.find(".//{urn:schemas-upnp-org:device-1-0}friendlyName")
        name = node.text if node is not None else ""
    except ET.ParseError:
        print("  ERROR: la descripción no es XML válido")
    print("  HTTP", status, "| nombre:", name or "(sin nombre)")
    if not app_url:
        print("  ERROR: falta la cabecera Application-URL")
        return False
    print("  Application-URL:", app_url)
    status, _, body = get(app_url.rstrip("/") + "/YouTube")
    print("  App YouTube: HTTP", status)
    state = "running" if "<state>running</state>" in body else "?"
    print("  Estado:", state)
    if "<screenId>" in body:
        print("  Sesión de envío: ya abierta (screenId presente)")
    else:
        print("  Sesión de envío: se abrirá cuando el celular la pida (normal)")
    return status == 200 and state == "running"


def main():
    if len(sys.argv) > 1:
        # La app usa el 9087 o, si está ocupado, el siguiente libre hasta el 9092.
        locations = {}
        for port in range(9087, 9093):
            url = "http://%s:%d/dd.xml" % (sys.argv[1], port)
            try:
                get(url)
                locations[url] = (sys.argv[1], "")
                break
            except Exception:
                continue
        if not locations:
            print("Nada responde en %s (puertos 9087-9092). ¿Está YT Clean abierta en la tele?" % sys.argv[1])
            return 1
    else:
        print("Buscando teles DIAL en la red (4 s)...")
        locations = discover()
        if not locations:
            print("No respondió ninguna tele DIAL. ¿Está YT Clean abierta y el ordenador en la misma red?")
            return 1
    ok = False
    for location, (ip, server) in locations.items():
        tag = "  <- YT Clean" if "YTClean" in server else ""
        print("Encontrada:", ip, server, tag)
        if "YTClean" in server or len(sys.argv) > 1:
            try:
                ok = check(location) or ok
            except Exception as error:
                print("  ERROR:", error)
    if not ok:
        print("\nYT Clean no respondió correctamente. Mira Ajustes > Diagnóstico en la tele.")
        return 1
    print("\nTodo bien: la app de YouTube del celular debería ver la tele en «Transmitir».")
    return 0


if __name__ == "__main__":
    sys.exit(main())
