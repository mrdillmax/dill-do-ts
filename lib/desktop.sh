# shellcheck shell=bash
# Desktop database and default-application refresh.
#
# Rebuilds the MIME/app caches (update-desktop-database, kbuildsycoca6),
# assigns mpv to the video MIME types when the user has no default yet, and
# makes superfile handle directories in place of dolphin.
# Reads REAL_HOME; a dry-run returns without touching anything.
[[ -n ${_DILL_DO_TS_DESKTOP:-} ]] && return 0
_DILL_DO_TS_DESKTOP=1

# Rebuild the MIME/app caches and fill missing defaults. Video MIME types use
# mpv only when the user has no default yet; inode/directory moves from
# dolphin to superfile, while any other explicit handler stays untouched.
refresh_desktop_database() {
    local mime current
    if (( ${DRY_RUN:-0} )); then
        return 0
    fi

    if command -v update-desktop-database >/dev/null 2>&1; then
        update-desktop-database "$REAL_HOME/.local/share/applications" >/dev/null 2>&1 || true
        update-desktop-database /usr/share/applications >/dev/null 2>&1 || true
    fi
    if command -v kbuildsycoca6 >/dev/null 2>&1; then
        XDG_MENU_PREFIX=arch- kbuildsycoca6 --noincremental >/dev/null 2>&1 || true
    fi

    command -v xdg-mime >/dev/null 2>&1 || return 0

    if command -v mpv >/dev/null 2>&1; then
        for mime in video/mp4 video/x-matroska video/webm; do
            [[ -n $(xdg-mime query default "$mime" 2>/dev/null) ]] && continue
            xdg-mime default mpv.desktop "$mime" || true
        done
    fi

    if command -v superfile >/dev/null 2>&1; then
        current="$(xdg-mime query default inode/directory 2>/dev/null || true)"
        case "$current" in
            ""|org.kde.dolphin.desktop)
                xdg-mime default superfile.desktop inode/directory || true
                ;;
        esac
    fi
}
