#!/bin/bash
#
# Install sesync from the current directory.

set -euo pipefail

NAME="sesync"
BIN_DIR="/usr/local/bin"

die()  { printf 'error: %s\n' "$*" >&2; exit 1; }
warn() { printf 'warning: %s\n' "$*" >&2; }

usage() {
    cat <<EOF
Usage: bash install.sh [-d DIR]

Installs ./$NAME from the current directory.

Options:
  -d, --dir DIR   Install into DIR (default: /usr/local/bin)
  -h, --help      Show this help
EOF
}

while [[ $# -gt 0 ]]; do
    case $1 in
        -d|--dir)
            [[ $# -ge 2 && -n $2 ]] || die "$1 needs a directory"
            BIN_DIR=$2
            shift 2 ;;
        -h|--help) usage; exit 0 ;;
        *) usage >&2; exit 2 ;;
    esac
done

[[ -f $NAME ]] || die "$NAME not found in $PWD"
bash -n "./$NAME" || die "$NAME has syntax errors; download it again"

[[ $BIN_DIR == /* ]] || BIN_DIR="$PWD/$BIN_DIR"
BIN_DIR=${BIN_DIR%/}
TARGET="$BIN_DIR/$NAME"
[[ ! -d $TARGET ]] || die "$TARGET is a directory"

# Use sudo only if we can't write to the destination.
existing=${BIN_DIR:-/}
while [[ ! -e $existing ]]; do
    existing=$(dirname "$existing")
done

SUDO=""
if [[ ! -w $existing ]]; then
    command -v sudo >/dev/null || die "no write access to $existing and sudo isn't available"
    SUDO="sudo"
    echo "Administrator access is needed to write to $BIN_DIR"
fi

$SUDO mkdir -p -- "${BIN_DIR:-/}"
$SUDO install -m 755 "./$NAME" "$TARGET"

version=$("$TARGET" --version) || die "installed to $TARGET, but it doesn't run"
echo "Installed $version to $TARGET"

for cmd in rsync shasum iconv find awk; do
    command -v "$cmd" >/dev/null || warn "$cmd isn't installed; $NAME needs it to run"
done

case ":$PATH:" in
    *":$BIN_DIR:"*)
        echo "Get started: $NAME --help" ;;
    *)
        warn "$BIN_DIR isn't in your PATH. Add this line to your shell profile:"
        printf '  export PATH="%s:$PATH"\n' "$BIN_DIR" >&2 ;;
esac