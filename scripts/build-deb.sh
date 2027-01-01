#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# build-deb.sh — pack sigmaos-network-discovery as a Debian binary .deb for the
# SigmaOS trixie-sigmaos overlay (Architecture: all — pure bash tool).
#
# Usage: build-deb.sh [--output=DIR]
# Version: SIGMAOS_DEB_VERSION, else COMPONENT.toml version + "-1".
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

OUT="${ROOT}/dist"
while [[ $# -gt 0 ]]; do
    case "$1" in
        --output=*) OUT="${1#--output=}" ;;
        --output) shift; OUT="${1:?--output requires an argument}" ;;
        -h|--help) echo "usage: build-deb.sh [--output=DIR]"; exit 0 ;;
        *) echo "build-deb: unknown option: $1" >&2; exit 2 ;;
    esac
    shift
done

if [[ -n "${SIGMAOS_DEB_VERSION:-}" ]]; then
    VERSION="$SIGMAOS_DEB_VERSION"
else
    BASE="$(awk -F'"' '/^version = /{print $2; exit}' COMPONENT.toml)"
    [[ -n "$BASE" ]] || { echo "build-deb: no version in COMPONENT.toml" >&2; exit 1; }
    VERSION="${BASE}-1"
fi

command -v dpkg-deb >/dev/null || { echo "build-deb: dpkg-deb not installed" >&2; exit 1; }
[[ -f sigmaos-netdisc ]] || { echo "build-deb: sigmaos-netdisc script missing" >&2; exit 1; }

STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT
mkdir -p "${STAGE}/DEBIAN" "${STAGE}/usr/bin" "${STAGE}/usr/share/doc/sigmaos-network-discovery"
install -m 755 sigmaos-netdisc "${STAGE}/usr/bin/sigmaos-netdisc"

cat > "${STAGE}/usr/share/doc/sigmaos-network-discovery/copyright" <<'COPYEOF'
Format: https://www.debian.org/doc/packaging-manuals/copyright-format/1.0/
Upstream-Name: sigmaos-network-discovery
Upstream-Contact: SigmaOS Contributors <sigmaos@users.noreply.github.com>
Source: https://github.com/AaryanSinghChauhan09/SigmaOS-network-discovery

Files: *
Copyright: 2026 SigmaOS Contributors
License: GPL-3.0-or-later
License-Reference: /usr/share/common-licenses/GPL-3
COPYEOF

{
    printf '%s (%s) trixie-sigmaos; urgency=medium\n\n' "sigmaos-network-discovery" "$VERSION"
    printf '  * Initial SigmaOS overlay packaging.\n\n'
    printf ' -- SigmaOS Contributors <sigmaos@users.noreply.github.com>  %s\n' \
        "$(date -u '+%a, %d %b %Y %H:%M:%S %z')"
} | gzip -9n > "${STAGE}/usr/share/doc/sigmaos-network-discovery/changelog.Debian.gz"

for f in "${STAGE}"/usr/bin/* "${STAGE}"/usr/sbin/* "${STAGE}"/usr/lib/*; do
    [ -f "$f" ] || continue
    if [ "$(head -c 4 "$f" 2>/dev/null | od -An -tx1 | tr -d ' \n')" = "7f454c46" ]; then
        strip --strip-unneeded "$f"
    fi
done

cat > "${STAGE}/DEBIAN/control" <<CTL
Package: sigmaos-network-discovery
Version: ${VERSION}
Architecture: all
Maintainer: SigmaOS Contributors <sigmaos@users.noreply.github.com>
Section: utils
Priority: optional
Description: Network discovery — mDNS browse/resolve, ARP-scan, SSDP.
 SigmaOS component: Network discovery — mDNS browse/resolve, ARP-scan, SSDP.
CTL

PKG_DESC="$(sed -n 's/^Description: //p' "${STAGE}/DEBIAN/control" | head -1)"
for _bindir in usr/bin usr/local/bin usr/sbin usr/local/sbin; do
    [ -d "${STAGE}/${_bindir}" ] || continue
    case "$_bindir" in *sbin*) _mansec=8 ;; *) _mansec=1 ;; esac
    mkdir -p "${STAGE}/usr/share/man/man${_mansec}"
    for _bin in "${STAGE}/${_bindir}"/*; do
        [ -f "$_bin" ] || continue
        _bname="$(basename "$_bin")"
        {
            printf '.TH %s %s\n' "$(echo "$_bname" | tr 'a-z' 'A-Z')" "$_mansec"
            printf '.SH NAME\n%s \\- %s\n' "$_bname" "$PKG_DESC"
            printf '.SH SYNOPSIS\n.B %s\n.RI [ options ]\n' "$_bname"
            printf '.SH DESCRIPTION\n%s\n' "$PKG_DESC"
        } | gzip -9n > "${STAGE}/usr/share/man/man${_mansec}/${_bname}.${_mansec}.gz"
    done
done
mkdir -p "$OUT"
DEB="${OUT}/sigmaos-network-discovery_${VERSION}_all.deb"
find "$STAGE" -type d -exec chmod 0755 {} +
find "$STAGE" -type f -exec chmod 0644 {} +
for _bindir in "$STAGE"/usr/bin "$STAGE"/usr/sbin "$STAGE"/usr/libexec "$STAGE"/usr/local/bin; do
    [ -d "$_bindir" ] && find "$_bindir" -type f -exec chmod 0755 {} +
done
dpkg-deb --build -Zxz --root-owner-group "$STAGE" "$DEB" >/dev/null
echo "$DEB"
