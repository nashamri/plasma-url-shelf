#!/bin/sh
# Opens Konsole in a folder, optionally running a command first.
# usage: open-terminal.sh <folder> [command]
dir=$1
command=$2
[ -d "$dir" ] || exit 3
command -v konsole >/dev/null 2>&1 || exit 4

set -- konsole --workdir "$dir"
if [ -n "$command" ]; then
    # Run the command in the user's interactive shell, so that aliases work, then
    # stay in a shell. The trap keeps the window open if Ctrl+C stops the command.
    set -- "$@" -e sh -c 'trap : INT; "${SHELL:-sh}" -ic "$1"; exec "${SHELL:-sh}"' sh "$command"
fi

# Run outside Plasma's own service, so that restarting Plasma doesn't close it.
if command -v systemd-run >/dev/null 2>&1; then
    setsid -f systemd-run --user --scope --quiet --collect --slice=app.slice "$@" >/dev/null 2>&1
else
    setsid -f "$@" >/dev/null 2>&1
fi
