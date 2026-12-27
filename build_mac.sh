#!/bin/bash
# Bygger Gjodselplan for Mac:
#   dist/Gjodselplan.app                       (programmet)
#   dist/Gjodselplan-<versjon>-<navn>.zip      (det brukerne laster ned; navn = mac eller mac-intel)
# Programmet får samme prosessortype som Python-en som bygger. Krever Python 3.11 med tkinter (python.org).
set -euo pipefail
cd "$(dirname "$0")"

PY="${PYTHON:-python3.11}"
[ -x .venv-build/bin/python ] || "$PY" -m venv .venv-build
VPY=.venv-build/bin/python
"$VPY" -m pip install --upgrade pip >/dev/null
"$VPY" -m pip install -r requirements-build.txt

echo "=== Tester ==="
"$VPY" -m pytest -q

echo "=== Demodata (Testgård, oppdiktet) ==="
"$VPY" tools/make_demo_db.py

echo "=== PyInstaller ==="
"$VPY" -m PyInstaller --noconfirm --clean gjodselplan.spec
"$VPY" tools/check_bundle.py dist/Gjodselplan.app
codesign --verify --deep --strict dist/Gjodselplan.app

echo "=== Selvtest av programmet i tom datamappe ==="
SCRATCH="$(mktemp -d)"
trap 'rm -rf "$SCRATCH"' EXIT
GJODSEL_DATA="$SCRATCH" dist/Gjodselplan.app/Contents/MacOS/Gjodselplan --selftest

VERSION="$("$VPY" -c 'import gjodsel; print(gjodsel.__version__)')"
case "$("$VPY" -c 'import platform; print(platform.machine())')" in
  arm64) NAME=mac ;;
  *) NAME=mac-intel ;;
esac
ZIP="dist/Gjodselplan-$VERSION-$NAME.zip"
rm -f "$ZIP"
# ditto keeps the symlinks and the signature inside the .app (plain zip -r does not)
ditto -c -k --keepParent dist/Gjodselplan.app "$ZIP"
echo
echo "Ferdig: $ZIP"
