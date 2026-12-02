#!/bin/sh
# epson-tm-escpos-cups uninstaller: removes every queue that uses the
# pdftoescpos filter, and the filter itself.
set -eu
[ "$(id -u)" = 0 ] || { echo "run as root: sudo $0" >&2; exit 1; }

for p in $(lpstat -e 2>/dev/null); do
    if grep -q "pdftoescpos" "/etc/cups/ppd/$p.ppd" 2>/dev/null; then
        echo "Removing queue $p"
        lpadmin -x "$p"
    fi
done

for f in /usr/lib/cups/filter/pdftoescpos /usr/libexec/cups/filter/pdftoescpos \
         /usr/lib64/cups/filter/pdftoescpos; do
    [ -f "$f" ] && rm -f "$f" 2>/dev/null && echo "Removed $f"
done
if [ -d /usr/local/lib/escpos-cups ]; then
    d="$(realpath /usr/local/lib/escpos-cups)"
    rm -rf "$d" && echo "Removed $d"
    command -v semanage >/dev/null 2>&1 \
        && semanage fcontext -d "$d(/.*)?" 2>/dev/null || true
fi
echo "OK: uninstalled."
