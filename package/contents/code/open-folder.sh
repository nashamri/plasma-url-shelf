#!/bin/sh
# Opens a folder, or shows a file in its folder, in a new Dolphin window. Exits non-zero if Dolphin isn't the
# default file manager, so the widget can open the folder the normal way.
# usage: open-folder.sh <folder or file>
target=$1
case $target in
    /*) ;;
    *) exit 2 ;;
esac
[ -e "$target" ] || exit 3
[ "$(xdg-mime query default inode/directory 2>/dev/null)" = org.kde.dolphin.desktop ] || exit 4
command -v dolphin >/dev/null 2>&1 || exit 4

# Run outside Plasma's own service, so that restarting Plasma doesn't close it.
if [ -d "$target" ]; then
    set -- dolphin --new-window "$target"
else
    set -- dolphin --new-window --select "$target"
fi

if command -v systemd-run >/dev/null 2>&1; then
    setsid -f systemd-run --user --scope --quiet --collect --slice=app.slice "$@" >/dev/null 2>&1
else
    setsid -f "$@" >/dev/null 2>&1
fi
