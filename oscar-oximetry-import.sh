#!/usr/bin/env bash
# OSCAR 2 oximetry auto-import launcher (Linux)
# Requires OSCAR 2.1.1 or newer for command-line imports.

set -uo pipefail

###############################################################################
# USER CONFIGURATION
###############################################################################

# Leave empty to locate OSCAR20 in PATH. For a custom install, set the full path.
# Example: OSCAR_BIN="/usr/bin/OSCAR20"
OSCAR_BIN=""

# Folder containing the original oximeter recordings. Subdirectories are scanned.
OXIMETRY_DIR="$HOME/Oximetry"

# Optional exact OSCAR profile name. Leave empty to let OSCAR choose its profile.
# If multiple profiles exist, set this explicitly unless OSCAR is configured to
# automatically load the last-used profile.
OSCAR_PROFILE=""

# Contec CMS50 file loader. Use CMS50F37 instead only if that is the loader your
# particular Contec file/device requires. The CLI supports both loader names.
CMS50_LOADER="CMS50"

###############################################################################
# END USER CONFIGURATION
###############################################################################

if [[ -z "$OSCAR_BIN" ]]; then
    OSCAR_BIN="$(command -v OSCAR20 2>/dev/null || true)"
fi

STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/oscar-oximetry-import"
LOG_FILE="$STATE_DIR/launcher.log"
mkdir -p "$STATE_DIR" || exit 1
exec >>"$LOG_FILE" 2>&1

log() {
    printf '[%s] %s\n' "$(date '+%Y-%m-%d %H:%M:%S %z')" "$*"
}

show_error() {
    if command -v kdialog >/dev/null 2>&1; then
        kdialog --title "OSCAR Oximetry Import" --error "$1" >/dev/null 2>&1 || true
    elif command -v zenity >/dev/null 2>&1; then
        zenity --error --title="OSCAR Oximetry Import" --text="$1" >/dev/null 2>&1 || true
    fi
}

is_oscar_running() {
    pgrep -u "$(id -u)" -x OSCAR20 >/dev/null 2>&1 ||
        pgrep -u "$(id -u)" -x OSCAR >/dev/null 2>&1
}

log "========== LAUNCH =========="
log "Oximetry folder: $OXIMETRY_DIR"

if [[ -z "$OSCAR_BIN" || ! -x "$OSCAR_BIN" ]]; then
    log "ERROR: OSCAR executable not found. Set OSCAR_BIN in this script."
    show_error "OSCAR executable not found. Edit OSCAR_BIN in the launcher script."
    exit 1
fi

if [[ ! -d "$OXIMETRY_DIR" ]]; then
    log "ERROR: Oximetry folder does not exist: $OXIMETRY_DIR"
    show_error "Oximetry folder does not exist:\n$OXIMETRY_DIR\n\nEdit OXIMETRY_DIR in the launcher script."
    exit 1
fi

# Build a sorted, recursive list. Extension matching is case-insensitive.
mapfile -d '' -t CANDIDATE_FILES < <(
    find "$OXIMETRY_DIR" -type f \
        \( -iname '*.bin' -o -iname '*.vld' \
           -o -iname '*.spo' -o -iname '*.spor' -o -iname '*.spo2' \
           -o -iname '*.dat' -o -iname '*.csv' \) \
        -print0 | sort -z
)

IMPORT_ARGS=()
CSV_COUNT=0
VIATOM_COUNT=0
CMS50_COUNT=0
MD300W1_COUNT=0

for file in "${CANDIDATE_FILES[@]}"; do
    extension="${file##*.}"
    extension="${extension,,}"

    case "$extension" in
        bin|vld)
            loader="Viatom"
            ((VIATOM_COUNT+=1))
            ;;
        spo|spor|spo2)
            loader="$CMS50_LOADER"
            ((CMS50_COUNT+=1))
            ;;
        dat)
            loader="MD300W1"
            ((MD300W1_COUNT+=1))
            ;;
        csv)
            ((CSV_COUNT+=1))
            log "CSV not submitted to command line (no documented CSV CLI loader): $file"
            continue
            ;;
    esac

    log "Queueing [$loader]: $file"
    IMPORT_ARGS+=(--import "$loader" "$file")
done

log "Discovered: Viatom=$VIATOM_COUNT, CMS50=$CMS50_COUNT, MD300W1=$MD300W1_COUNT, CSV(manual)=$CSV_COUNT"

if ((${#IMPORT_ARGS[@]})); then
    CLI_ARGS=()
    if [[ -n "$OSCAR_PROFILE" ]]; then
        CLI_ARGS+=(--profile "$OSCAR_PROFILE")
    fi
    CLI_ARGS+=("${IMPORT_ARGS[@]}")

    log "Starting OSCAR batch import."
    "$OSCAR_BIN" "${CLI_ARGS[@]}"
    IMPORT_STATUS=$?
    log "OSCAR import exit code: $IMPORT_STATUS"

    if ((IMPORT_STATUS != 0)); then
        log "ERROR: Import failed or OSCAR could not accept the import."
        show_error "OSCAR oximetry import returned exit code $IMPORT_STATUS.\n\nSee log:\n$LOG_FILE"
        exit "$IMPORT_STATUS"
    fi
else
    log "No command-line-importable recordings found."
fi

# --import runs in batch mode. Reuse an already-open OSCAR window; otherwise
# start the normal GUI after the import has finished.
if is_oscar_running; then
    log "OSCAR is already running; leaving the existing window open."
    exit 0
fi

log "Launching OSCAR graphical interface: $OSCAR_BIN"
exec "$OSCAR_BIN"
