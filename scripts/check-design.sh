#!/usr/bin/env bash
# Design token checker: enforces the forbidden values of DESIGN.md section 10
# on this repo's style files.
#
# Usage:
#   scripts/check-design.sh            discover *.css/*.rasi under modules/ and
#                                      hosts/ plus the non-CSS matugen templates;
#                                      the exempt list below applies
#   scripts/check-design.sh FILE...    scan exactly FILE... (fixtures), no exemptions
#
# Rules by file type: .css/.rasi get the full set; non-CSS templates (dunstrc,
# hyprlock.conf, kitty.conf) get only the format-neutral rules — colour
# literals, weight, shadow, gradient — because their ini syntax carries no CSS
# spacing/radius properties. DESIGN.md section 10 splits enforced vs manual
# the same way; the spacing/radius review for those files is by eye.
#
# EXEMPT is an explicit list, one file per line, each block commented with the
# ticket that removes it. A stale entry (file gone) fails, so the list shrinks
# honestly. DESIGN_ROOT overrides the scan root for tests (temporary tree).
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SCAN_ROOT="${DESIGN_ROOT:-$ROOT}"

EXEMPT=(
    # ticket 225 (rofi shared theme)
    modules/rofi/.config/rofi/config.rasi
    modules/rofi/.config/rofi/launcher.rasi
    modules/rofi/.config/rofi/powermenu.rasi
    modules/control-center/.config/rofi/control-center.rasi
    # ticket 227 (dunst + OSD)
    modules/osd/.config/swayosd/style.css
    modules/matugen/.config/matugen/templates/dunstrc
    # ticket 228 (kitty + hyprlock)
    modules/matugen/.config/matugen/templates/kitty.conf
    modules/matugen/.config/matugen/templates/hyprlock.conf
    # no ticket yet: GTK window chrome (recorded in task 222 notes)
    modules/theming/.config/gtk-3.0/gtk.css
)

# Matugen templates whose ini syntax carries no CSS properties: scanned with
# the format-neutral rules only.
NON_CSS_TEMPLATES=(
    modules/matugen/.config/matugen/templates/dunstrc
    modules/matugen/.config/matugen/templates/hyprlock.conf
    modules/matugen/.config/matugen/templates/kitty.conf
)

VIOLATIONS=0

report() {
    printf 'FAIL %s:%s: %s\n' "$1" "$2" "$3"
    VIOLATIONS=$((VIOLATIONS + 1))
}

# True when a px number is on the spacing scale 0/4/8/12/16/24 (DESIGN.md 4).
on_spacing_scale() {
    case "$1" in
        0 | 0.0 | 0.00 | 4 | 4.0 | 8 | 8.0 | 12 | 12.0 | 16 | 16.0 | 24 | 24.0) return 0 ;;
    esac
    return 1
}

# True when a px number is one of the two radii 0/8/12 (DESIGN.md 4).
on_radius_scale() {
    case "$1" in
        0 | 0.0 | 0.00 | 8 | 8.0 | 12 | 12.0) return 0 ;;
    esac
    return 1
}

# scan_file REL FILE MODE — MODE is full or subset (subset: format-neutral
# rules only, for non-CSS templates).
scan_file() {
    local rel="$1" file="$2" mode="$3" no line val num
    [[ -r $file ]] || {
        report "$rel" 0 "unreadable file"
        return
    }

    # 1. Colour literals: hex, rgb(), rgba(), hsl(). The boundary class keeps
    #    id selectors like #workspaces and #custom-x out of the hex match.
    while IFS=: read -r no line; do
        report "$rel" "$no" "colour literal: ${line#"${line%%[![:space:]]*}"}"
    done < <(grep -nE '#[0-9a-fA-F]{3,8}([^0-9a-fA-F]|$)|rgb\(|rgba\(|hsl\(' "$file")

    # 2. Font weight 700+ (DESIGN.md 5: 400/500/600 only).
    while IFS=: read -r no line; do
        report "$rel" "$no" "font weight above 600: ${line#"${line%%[![:space:]]*}"}"
    done < <(grep -nE 'font-weight[[:space:]]*:[[:space:]]*(7[0-9]{2}|8[0-9]{2}|9[0-9]{2}|1000|bold)' "$file")

    # 6. box-shadow without inset (DESIGN.md 2: the inset marker is the only
    #    allowed shadow; the exact `box-shadow: none` is a reset, not a
    #    shadow).
    while IFS=: read -r no line; do
        [[ $line == *inset* || $line =~ box-shadow[[:space:]]*:[[:space:]]*none ]] ||
            report "$rel" "$no" "box-shadow without inset"
    done < <(grep -n 'box-shadow' "$file")

    # 7. Gradients (DESIGN.md 2).
    while IFS=: read -r no line; do
        report "$rel" "$no" "linear-gradient is forbidden"
    done < <(grep -n 'linear-gradient' "$file")

    [[ $mode == full ]] || return 0

    # 3. Motion: transition: all, or a duration above 200ms (DESIGN.md 6).
    #    The leading-dot form is legal CSS time (.15s = 150ms).
    while IFS=: read -r no line; do
        [[ $line =~ transition(-property)?[[:space:]]*:[[:space:]]*all ]] &&
            report "$rel" "$no" "transition: all is forbidden"
        while read -r val; do
            if [[ $val == *ms ]]; then
                num="${val%ms}"
                (( $(awk -v n="$num" 'BEGIN{print (n > 200) ? 1 : 0}') )) &&
                    report "$rel" "$no" "duration ${val} exceeds 200ms"
            elif [[ $val == *s ]]; then
                num="${val%s}"
                (( $(awk -v n="$num" 'BEGIN{print (n > 0.2) ? 1 : 0}') )) &&
                    report "$rel" "$no" "duration ${val} exceeds 200ms"
            fi
        done < <(grep -oE '([0-9]*\.)?[0-9]+m?s' <<< "$line")
    done < <(grep -n 'transition' "$file")

    # 4. Spacing off the 4/8/12/16/24 scale (DESIGN.md 4); 1px/2px are
    #    strokes and belong to border properties, which are not checked here.
    #    Non-px units (rem, em, %) are rejected: the scale is px.
    while IFS=: read -r no line; do
        while read -r val; do
            case "$val" in
                *px)
                    on_spacing_scale "${val%px}" || report "$rel" "$no" "spacing ${val} off scale: ${line#"${line%%[![:space:]]*}"}"
                    ;;
                *) report "$rel" "$no" "spacing ${val} is not px (scale is px)" ;;
            esac
        done < <(grep -oE -- '-?[0-9]+(\.[0-9]+)?(px|rem|em|%)' <<< "$line")
    done < <(grep -nE '^[[:space:]]*(padding|margin|gap|spacing|border-spacing)(-[a-z]+)?[[:space:]]*:' "$file")

    # 5. Radii outside 0/8/12 (DESIGN.md 4); non-px units rejected as above.
    while IFS=: read -r no line; do
        while read -r val; do
            case "$val" in
                *px)
                    on_radius_scale "${val%px}" || report "$rel" "$no" "radius ${val} off scale: ${line#"${line%%[![:space:]]*}"}"
                    ;;
                *) report "$rel" "$no" "radius ${val} is not px (scale is px)" ;;
            esac
        done < <(grep -oE -- '-?[0-9]+(\.[0-9]+)?(px|rem|em|%)' <<< "$line")
    done < <(grep -nE '(border-)?radius[[:space:]]*:' "$file")
}

# Full rules for .css/.rasi, format-neutral subset for anything else.
mode_for() {
    case "$1" in
        *.css | *.rasi) printf 'full' ;;
        *) printf 'subset' ;;
    esac
}

if (($# > 0)); then
    # Fixture mode: scan exactly the given paths, exemptions do not apply.
    for file in "$@"; do
        scan_file "$file" "$file" "$(mode_for "$file")"
    done
else
    # Discovery: every hand-written style file, so a new shared theme lands
    # scanned without touching this script. Vendored styles (modules/apps:
    # firefox, spicetify) and the matugen templates directory (the colour
    # source, out of scope per task 222; its three non-CSS render targets are
    # listed explicitly in NON_CSS_TEMPLATES) are excluded.
    discovered=()
    mapfile -t discovered < <(
        find "$SCAN_ROOT/modules" "$SCAN_ROOT/hosts" \
            \( -name '*.css' -o -name '*.rasi' \) 2>/dev/null |
            sed "s|^$SCAN_ROOT/||" |
            grep -v '^modules/apps/' |
            grep -v '^modules/matugen/.config/matugen/templates/' |
            sort
    )
    scanned=0
    for rel in "${discovered[@]}" "${NON_CSS_TEMPLATES[@]}"; do
        [[ -n $rel ]] || continue
        exempt=0
        for skip in "${EXEMPT[@]}"; do
            [[ $rel == "$skip" ]] && exempt=1 && break
        done
        if ((exempt)); then
            # A stale exempt entry hides a deleted file: fail loudly so the
            # list cannot rot while tickets remove entries.
            [[ -e $SCAN_ROOT/$rel ]] || report "$rel" 0 "stale exempt entry: file no longer exists"
            continue
        fi
        scan_file "$rel" "$SCAN_ROOT/$rel" "$(mode_for "$rel")"
        scanned=$((scanned + 1))
    done
    printf 'design-tokens: %d file(s) scanned, %d exempt\n' "$scanned" "${#EXEMPT[@]}"
fi

if ((VIOLATIONS > 0)); then
    printf 'design-tokens: %d violation(s)\n' "$VIOLATIONS" >&2
    exit 1
fi
exit 0
