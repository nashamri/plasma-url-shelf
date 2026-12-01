// Manual network check: qml tests/live.qml -- https://kde.org
import QtQuick
import "../package/contents/ui"

Item {
    SiteFetcher { id: fetcher }
    Component {
        id: probe
        Image {
            property string site
            property string name
            onStatusChanged: report()
            function report() {
                if (status === Image.Loading)
                    return;
                console.log(site, "|", name, "|", source.toString().slice(0, 30),
                            status === Image.Ready ? implicitWidth + "x" + implicitHeight : "NO IMAGE");
                if (--pending === 0)
                    Qt.quit();
            }
        }
    }
    property int pending: 0
    property var root: this
    Component.onCompleted: {
        const sites = Qt.application.arguments.filter(a => a.startsWith("https://"));
        pending = sites.length;
        for (const site of sites) {
            fetcher.fetch(site, r => {
                const img = probe.createObject(this, { site: site, name: r.title });
                img.source = r.icon;
                if (!r.icon)
                    img.report();
            });
        }
    }
}
