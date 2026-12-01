#!/bin/sh
# Opens a web address in a new window of the default browser.
# Exits non-zero if that isn't possible, so the widget can open it the normal way.
# usage: open-window.sh <url>
url=$1
case $url in
    http://* | https://*) ;;
    *) exit 2 ;;
esac

desktop=$(xdg-settings get default-web-browser 2>/dev/null)
[ -n "$desktop" ] || desktop=$(xdg-mime query default x-scheme-handler/https 2>/dev/null)
[ -n "$desktop" ] || exit 3

file=
old_ifs=$IFS
IFS=:
for dir in "${XDG_DATA_HOME:-$HOME/.local/share}" ${XDG_DATA_DIRS:-/usr/local/share:/usr/share}; do
    if [ -f "$dir/applications/$desktop" ]; then
        file=$dir/applications/$desktop
        break
    fi
done
IFS=$old_ifs
[ -n "$file" ] || exit 3

# Only browsers known to accept --new-window.
case $(printf '%s' "$desktop" | tr '[:upper:]' '[:lower:]') in
    *firefox* | *librewolf* | *waterfox* | *floorp* | *zen* | *chrom* | *brave* | *vivaldi* | *edge* | *opera*) ;;
    *) exit 4 ;;
esac

# The Exec line of the main entry, not of an action.
cmd=$(awk '/^\[/ { main = ($0 == "[Desktop Entry]") }
           main && /^Exec=/ { print substr($0, 6); exit }' "$file")
[ -n "$cmd" ] || exit 3

# Put the flag and the address where the address goes. The command refers to the
# address as "$url", so the address itself is never interpreted by the shell.
# Flatpak entries wrap the field code in @@u ... @@ markers.
cmd=$(printf '%s\n' "$cmd" | sed -E \
    -e 's/(@@u? +)?%[uUfF]( +@@)?/--new-window "$url"/' \
    -e 's/ %[a-zA-Z]//g')
case $cmd in
    *'"$url"'*) ;;
    *) cmd="$cmd --new-window \"\$url\"" ;;
esac

# Run the browser outside Plasma's own service, so that restarting Plasma
# doesn't close it.
if command -v systemd-run >/dev/null 2>&1; then
    url=$url setsid -f systemd-run --user --scope --quiet --collect --slice=app.slice \
        sh -c "$cmd" >/dev/null 2>&1
else
    url=$url setsid -f sh -c "$cmd" >/dev/null 2>&1
fi
