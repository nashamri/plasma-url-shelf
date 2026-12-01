import QtQuick
import org.kde.plasma.plasma5support as P5Support

// Opens links in a new browser window, falling back to the normal way.
P5Support.DataSource {
    id: launcher

    engine: "executable"

    property var pending: ({})
    readonly property string script: decodeURIComponent(
        Qt.resolvedUrl("../code/open-window.sh").toString().replace(/^file:\/\//, ""))

    function quote(text) {
        return "'" + text.replace(/'/g, "'\\''") + "'";
    }

    function openInNewWindow(url) {
        const command = "sh " + quote(script) + " " + quote(url);
        pending[command] = url;
        connectSource(command);
    }

    onNewData: (command, data) => {
        const url = pending[command];
        delete pending[command];
        disconnectSource(command);
        if (url !== undefined && data["exit code"] !== 0)
            Qt.openUrlExternally(url);
    }
}
