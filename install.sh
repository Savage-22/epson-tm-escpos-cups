#!/bin/sh
# epson-tm-escpos-cups installer
# Installs the pdftoescpos CUPS filter and creates a print queue for a USB
# ESC/POS thermal receipt printer. Works on regular and image-based
# (read-only /usr: Fedora Silverblue/Kinoite, Bazzite, Aurora, Bluefin...) distros.
#
# Usage: sudo ./install.sh [--model MODEL] [--uri URI] [--name QUEUE] [--no-default] [--dry-run]
#   MODEL: epson-tm-t88-80mm (default for TM-T88*), escpos-80mm-203dpi (default), escpos-58mm-203dpi
set -eu

REPO_DIR="$(cd "$(dirname "$0")" && pwd)"
MODEL=""
URI=""
NAME=""
SET_DEFAULT=1
DRY=0

say()  { printf '%s\n' "$*"; }
die()  { printf 'ERROR: %s\n' "$*" >&2; exit 1; }
run()  { if [ "$DRY" = 1 ]; then say "  [dry-run] $*"; else "$@"; fi; }

while [ $# -gt 0 ]; do
    case "$1" in
        --model) MODEL="$2"; shift 2 ;;
        --uri) URI="$2"; shift 2 ;;
        --name) NAME="$2"; shift 2 ;;
        --no-default) SET_DEFAULT=0; shift ;;
        --dry-run) DRY=1; shift ;;
        -h|--help) sed -n '2,10p' "$0"; exit 0 ;;
        *) die "unknown option: $1" ;;
    esac
done

[ "$DRY" = 1 ] || [ "$(id -u)" = 0 ] || die "run as root: sudo $0 $*"

# --- dependencies -----------------------------------------------------------
missing=""
for bin in lpadmin lpinfo /usr/bin/gs /usr/bin/python3; do
    command -v "$bin" >/dev/null 2>&1 || missing="$missing $bin"
done
if [ -n "$missing" ]; then
    die "missing:$missing
  Fedora:        sudo dnf install cups ghostscript python3
  Debian/Ubuntu: sudo apt install cups ghostscript python3
  Arch:          sudo pacman -S cups ghostscript python
  openSUSE:      sudo zypper install cups ghostscript python3"
fi

# --- where to put the filter ------------------------------------------------
SERVERBIN=""
if command -v cups-config >/dev/null 2>&1; then
    SERVERBIN="$(cups-config --serverbin 2>/dev/null || true)"
fi
for d in "$SERVERBIN" /usr/lib/cups /usr/libexec/cups /usr/lib64/cups; do
    [ -n "$d" ] && [ -d "$d/filter" ] && { SERVERBIN="$d"; break; }
done

IMMUTABLE=0
if [ -e /run/ostree-booted ] || [ "${ESCPOS_FORCE_IMMUTABLE:-0}" = 1 ]; then
    IMMUTABLE=1
elif [ -n "$SERVERBIN" ] && ! touch "$SERVERBIN/filter/.escpos-write-test" 2>/dev/null; then
    [ "$DRY" = 1 ] || IMMUTABLE=1
else
    rm -f "$SERVERBIN/filter/.escpos-write-test" 2>/dev/null || true
fi

if [ "$IMMUTABLE" = 1 ] || [ -z "$SERVERBIN" ]; then
    FILTER_DIR=/usr/local/lib/escpos-cups
    say "Read-only /usr detected: installing filter in $FILTER_DIR"
else
    FILTER_DIR="$SERVERBIN/filter"
fi
FILTER="$FILTER_DIR/pdftoescpos"

# --- pick the printer -------------------------------------------------------
if [ -z "$URI" ]; then
    uris="$(lpinfo --include-schemes usb -v 2>/dev/null | awk '$2 ~ /^usb:/ {print $2}')"
    count="$(printf '%s' "$uris" | grep -c . || true)"
    if [ "$count" = 0 ]; then
        die "no USB printer found. Plug it in, turn it on, or pass --uri"
    elif [ "$count" = 1 ]; then
        URI="$uris"
    else
        say "USB printers found:"
        printf '%s\n' "$uris" | nl -w2 -s') '
        printf 'Choose number: '
        read -r n
        URI="$(printf '%s\n' "$uris" | sed -n "${n}p")"
        [ -n "$URI" ] || die "invalid choice"
    fi
fi
say "Printer: $URI"

if [ -z "$MODEL" ]; then
    case "$URI" in
        *TM-T88*|*TM-T70*|*TM-T90*) MODEL=epson-tm-t88-80mm ;;
        *) MODEL=escpos-80mm-203dpi ;;
    esac
fi
PPD_SRC="$REPO_DIR/ppd/$MODEL.ppd"
[ -f "$PPD_SRC" ] || die "unknown model '$MODEL' (see ppd/ folder)"
say "Model: $MODEL"

if [ -z "$NAME" ]; then
    NAME="$(printf '%s' "$URI" | sed -E 's#^usb://[^/]*/##; s#\?.*##; s#%20#-#g; s#[^A-Za-z0-9_-]#-#g')"
    [ -n "$NAME" ] || NAME=ESCPOS
fi
say "Queue name: $NAME"

# --- install filter ---------------------------------------------------------
run mkdir -p "$FILTER_DIR"
# On ostree systems /usr/local -> /var/usrlocal; use the real path for CUPS and SELinux.
FILTER_DIR="$(realpath -m "$FILTER_DIR")"
FILTER="$FILTER_DIR/pdftoescpos"
run install -o root -g root -m 755 "$REPO_DIR/filter/pdftoescpos" "$FILTER"

if command -v selinuxenabled >/dev/null 2>&1 && selinuxenabled; then
    if [ "$FILTER_DIR" != "$SERVERBIN/filter" ]; then
        if command -v semanage >/dev/null 2>&1; then
            run semanage fcontext -a -t bin_t "$FILTER_DIR(/.*)?" 2>/dev/null \
                || run semanage fcontext -m -t bin_t "$FILTER_DIR(/.*)?"
            run restorecon -R "$FILTER_DIR"
        else
            run chcon -R -t bin_t "$FILTER_DIR"
        fi
    else
        run restorecon "$FILTER"
    fi
fi

# --- create queue -----------------------------------------------------------
TMP_PPD="$(mktemp --suffix=.ppd)"
trap 'rm -f "$TMP_PPD"' EXIT
sed "s#@FILTER@#$FILTER#" "$PPD_SRC" > "$TMP_PPD"

if lpstat -p "$NAME" >/dev/null 2>&1; then
    run lpadmin -x "$NAME"
fi
run lpadmin -p "$NAME" -E -v "$URI" -P "$TMP_PPD" \
    -D "$(sed -n 's/^\*ModelName: "\(.*\)"/\1/p' "$PPD_SRC")" \
    -o printer-error-policy=abort-job
run cupsenable "$NAME"
run cupsaccept "$NAME"
[ "$SET_DEFAULT" = 1 ] && run lpadmin -d "$NAME"

say ""
say "OK: queue '$NAME' installed."
say "Test:  lp -d $NAME /usr/share/cups/data/testprint"
say "Restart your browser completely before printing from it."
