#!/bin/sh
# Copy the page into the running KoLmafia and say what changed.
#
# The relay folder takes the page, its stylesheet and its script; the tests go in scripts/ where
# KoLmafia's CLI looks for them, and the hand-written fixtures go in data/ under the names the
# tests read.
#
# It also REMOVES a file it installed before that the repo no longer ships. Without that a rename
# leaves the old page behind, still listed in KoLmafia's relay menu and still served -- which has
# happened on a sibling script, and costs an afternoon to notice because the stale page looks
# almost right. The record of what was installed lives in data/sms_installed.txt; a file not in
# that record is never touched, so nothing of yours or another script's can be removed by this.
#
# KOLMAFIA_ROOT overrides where that is, for a second installation.
set -e
root="${KOLMAFIA_ROOT:-$HOME/Library/Application Support/KoLmafia}"
here=$(cd "$(dirname "$0")/.." && pwd)
for d in relay data scripts; do
	[ -d "$root/$d" ] || { echo "no KoLmafia $d folder at $root"; exit 1; }
done

record="$root/data/sms_installed.txt"
now=$(mktemp)

install_one() {
	src="$1"; dst="$2"
	echo "$dst" >> "$now"
	if [ -f "$dst" ] && cmp -s "$src" "$dst"; then
		echo "  same      $dst"
	else
		[ -f "$dst" ] && echo "  replaced  $dst" || echo "  added     $dst"
		cp "$src" "$dst"
	fi
}

echo "installing into $root"
for f in "$here"/relay/*.ash "$here"/relay/*.css "$here"/relay/*.js; do
	[ -e "$f" ] || continue
	install_one "$f" "$root/relay/$(basename "$f")"
done
for f in "$here"/tests/*.ash; do
	[ -e "$f" ] || continue
	install_one "$f" "$root/scripts/$(basename "$f")"
done
# Every fixture, whatever its extension -- a .txt one was added later and silently was not
# installed, so the test that read it failed on a file that was right here in the repository.
for f in "$here"/testdata/*; do
	[ -e "$f" ] || continue
	install_one "$f" "$root/data/$(basename "$f")"
done

# Anything the last run installed and this one did not.
if [ -f "$record" ]; then
	while IFS= read -r old; do
		[ -n "$old" ] || continue
		grep -Fxq "$old" "$now" && continue
		[ -f "$old" ] || continue
		rm -f "$old"
		echo "  removed   $old"
	done < "$record"
fi
sort -u "$now" > "$record"
rm -f "$now"
