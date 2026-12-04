import QtQuick
import org.kde.plasma.plasma5support as P5Support

// Everything that needs a shell: new browser windows, terminals and path checks.
P5Support.DataSource {
    id: launcher

    engine: "executable"

    property var pending: ({})

    function quote(text) {
        return "'" + text.replace(/'/g, "'\\''") + "'";
    }

    function script(name) {
        return quote(decodeURIComponent(
            Qt.resolvedUrl("../code/" + name).toString().replace(/^file:\/\//, "")));
    }

    function run(command, done) {
        // A connected source doesn't run twice, so ignore repeats until it ends.
        if (pending[command])
            return;
        pending[command] = done;
        connectSource(command);
    }

    // Falls back to the normal way of opening links.
    function openInNewWindow(url) {
        run("sh " + script("open-window.sh") + " " + quote(url), code => {
            if (code !== 0)
                Qt.openUrlExternally(url);
        });
    }

    // fallback() is called if a new window can't be opened.
    function openFolderWindow(folder, fallback) {
        run("sh " + script("open-folder.sh") + " " + quote(folder), code => {
            if (code !== 0)
                fallback();
        });
    }

    // done(error); empty on success.
    function openWithCommand(url, command, newWindow, done) {
        run("sh " + script("open-command.sh") + " " + quote(url) + " " + quote(command)
            + (newWindow ? " 1" : " 0"), code => {
            done(code === 0 ? "" : code === 4 ? "Command not found: " + command.split(" ")[0]
                                              : "Could not run the launch command");
        });
    }

    // done(error); empty on success.
    function openTerminal(folder, command, done) {
        run("sh " + script("open-terminal.sh") + " " + quote(folder) + " " + quote(command), code => {
            done(code === 0 ? "" : code === 3 ? "That folder no longer exists"
                                              : "Could not start Konsole");
        });
    }

    // done(info) with { path, isFile, mime }, where "~" is expanded in the path,
    // or with null if there is no such file or folder.
    function checkPath(path, done) {
        run("p=" + quote(path) + "; case $p in '~'|'~/'*) p=$HOME${p#?};; esac; "
            + "if [ -d \"$p\" ]; then printf 'folder\\n\\n%s' \"$p\"; "
            + "elif [ -f \"$p\" ]; then printf 'file\\n%s\\n%s' "
            + "\"$(xdg-mime query filetype \"$p\" 2>/dev/null | head -n 1)\" \"$p\"; "
            + "else exit 1; fi",
            (code, output) => {
                const lines = output.split("\n");
                done(code === 0 && lines.length === 3
                     ? { isFile: lines[0] === "file", mime: lines[1].split(";")[0], path: lines[2] }
                     : null);
            });
    }

    onNewData: (command, data) => {
        const done = pending[command];
        delete pending[command];
        disconnectSource(command);
        if (done)
            done(data["exit code"], String(data.stdout));
    }
}
