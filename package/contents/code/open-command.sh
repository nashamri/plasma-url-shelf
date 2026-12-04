#!/bin/sh
# Opens a web address with the user's own command for that link.
# usage: open-command.sh <url> <command> <new window: 0 or 1>
# %u in the command stands for the address; without it, the address goes last.
url=$1
command=$2
new_window=$3
case $url in
    http://* | https://*) ;;
    *) exit 2 ;;
esac

# Report a mistyped program name. Only plain names can be checked.
program=${command%% *}
case $program in
    *[=\"\'\$\\\(]*) ;;
    *) command -v "$program" >/dev/null 2>&1 || exit 4 ;;
esac

# Add --new-window only for browsers that take it, and only if the command doesn't
# already say what kind of window or tab to use.
flag=
if [ "$new_window" = 1 ]; then
    case $command in
        *--new-window* | *--new-tab* | *--private-window* | *--incognito* | *--app=*) ;;
        *firefox* | *librewolf* | *waterfox* | *floorp* | *zen* | *chrom* | *brave* | *vivaldi* | *edge* | *opera*)
            flag=--new-window ;;
    esac
fi

# The command refers to the address as "$url", so the address itself is never
# interpreted by the shell.
case $command in
    *%[uU]*)
        command=$(printf '%s\n' "$command" |
            sed -E "s/[\"']?%[uU][\"']?/${flag:+$flag }\"\$url\"/g") ;;
    *) command="$command $flag \"\$url\"" ;;
esac

# Run outside Plasma's own service, so that restarting Plasma doesn't close it.
if command -v systemd-run >/dev/null 2>&1; then
    url=$url setsid -f systemd-run --user --scope --quiet --collect --slice=app.slice \
        sh -c "$command" >/dev/null 2>&1
else
    url=$url setsid -f sh -c "$command" >/dev/null 2>&1
fi
