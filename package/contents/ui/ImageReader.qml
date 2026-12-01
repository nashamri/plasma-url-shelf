import QtQuick
import org.kde.plasma.plasma5support as P5Support
import "../code/web.js" as Web

// Reads a local image file as a data: URI, so that the icon keeps working if the
// file is later moved. QML isn't allowed to read local files by itself.
P5Support.DataSource {
    id: reader

    engine: "executable"

    readonly property int maxBytes: 2 * 1024 * 1024
    property var pending: ({})

    // done(dataUri, error); exactly one of them is non-empty.
    function read(path, done) {
        const command = "head -c " + (maxBytes + 1) + " -- '" + path.replace(/'/g, "'\\''")
                        + "' | base64 -w0";
        pending[command] = done;
        connectSource(command);
    }

    onNewData: (command, data) => {
        const done = pending[command];
        delete pending[command];
        disconnectSource(command);
        if (!done)
            return;
        const bytes = Web.base64Decode(String(data.stdout).trim());
        if (bytes.length > maxBytes) {
            done("", "That image is larger than 2 MB");
            return;
        }
        const uri = Web.dataUri(bytes);
        done(uri, uri ? "" : "That file is not a supported image");
    }
}
