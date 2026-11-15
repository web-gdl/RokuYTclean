#!/bin/sh
# Empaqueta la app en dist/YTClean-Roku.zip (el archivo que se instala en la Roku).
set -e
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
mkdir -p "$ROOT/dist"
rm -f "$ROOT/dist/YTClean-Roku.zip"
(cd "$ROOT/app" && zip -q -r -X "$ROOT/dist/YTClean-Roku.zip" manifest source components images)
echo "Creado dist/YTClean-Roku.zip"
