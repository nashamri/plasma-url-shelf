import QtQuick
import org.kde.plasma.plasma5support as P5Support

// Everything that needs a shell: new browser windows, terminals and folder checks.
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
    function openTerminal(folder, command, done) {
        run("sh " + script("open-terminal.sh") + " " + quote(folder) + " " + quote(command), code => {
            done(code === 0 ? "" : code === 3 ? "That folder no longer exists"
                                              : "Could not start Konsole");
        });
    }

    // done(path) with "~" expanded, or "" if it isn't an existing folder.
    function checkFolder(path, done) {
        run("p=" + quote(path) + "; case $p in '~'|'~/'*) p=$HOME${p#?};; esac; "
            + "[ -d \"$p\" ] && printf %s \"$p\"", (code, output) => done(code === 0 ? output : ""));
    }

    onNewData: (command, data) => {
        const done = pending[command];
        delete pending[command];
        disconnectSource(command);
        if (done)
            done(data["exit code"], String(data.stdout));
    }
}
