import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.extras as PlasmaExtras
import "../code/web.js" as Web

Item {
    id: tile

    required property int index
    required property string linkId
    required property string url
    required property string title
    required property string icon
    required property bool busy
    required property string customIcon
    required property string customImage
    required property string command
    required property bool isFile
    required property bool inFiles
    required property string mime

    // Files and folders show an icon from the theme unless the user chose one.
    readonly property bool path: Web.isPath(url)
    readonly property string themeIcon: customIcon || (!path || customImage !== "" ? ""
        : !isFile ? (inFiles ? "folder" : "folder-script") : mime ? mime.replace("/", "-") : "unknown")

    property int iconSize: 64
    property bool singleClick: false
    // On if either this widget or the system asks for it.
    readonly property bool opensOnClick: singleClick || Qt.styleHints.singleClickActivation
    property bool selected: false

    signal activated()
    signal pressedOn()
    signal menuRequested()
    signal dragStarted(point grip, point pointer)
    signal dragged(point pointer)
    signal dragFinished()

    property bool dragging: false
    property point dragOffset

    z: dragging ? 1 : 0

    // Everything visible, so that it can follow the pointer during a drag.
    Item {
        id: content
        x: tile.dragOffset.x
        y: tile.dragOffset.y
        width: tile.width
        height: tile.height
        opacity: tile.dragging ? 0.8 : 1

        PlasmaExtras.Highlight {
            anchors.fill: parent
            anchors.margins: Kirigami.Units.smallSpacing / 2
            visible: mouse.containsMouse || tile.selected
            hovered: mouse.containsMouse
            pressed: mouse.pressed
        }

        Item {
            id: iconBox
            anchors.top: parent.top
            anchors.topMargin: Kirigami.Units.largeSpacing
            anchors.horizontalCenter: parent.horizontalCenter
            width: tile.iconSize
            height: tile.iconSize

            Image {
                id: image
                anchors.fill: parent
                source: tile.themeIcon ? "" : tile.customImage || tile.icon
                sourceSize.width: tile.iconSize * Screen.devicePixelRatio
                sourceSize.height: tile.iconSize * Screen.devicePixelRatio
                fillMode: Image.PreserveAspectFit
                smooth: true
                mipmap: true
            }

            // An icon from the theme.
            Kirigami.Icon {
                anchors.fill: parent
                visible: tile.themeIcon !== ""
                source: tile.themeIcon
                fallback: "unknown"
            }

            // Letter tile, used when there is no icon.
            Rectangle {
                anchors.fill: parent
                visible: !tile.themeIcon && image.status !== Image.Ready
                radius: width / 5
                color: {
                    let hash = 0;
                    for (let i = 0; i < tile.url.length && i < 40; ++i)
                        hash = (hash * 31 + tile.url.charCodeAt(i)) % 360;
                    return Qt.hsla(hash / 360, 0.5, 0.45, 1);
                }

                Text {
                    anchors.centerIn: parent
                    text: tile.title.charAt(0).toUpperCase()
                    textFormat: Text.PlainText
                    color: "white"
                    font.pixelSize: parent.height * 0.55
                    font.bold: true
                }
            }

            PlasmaComponents.BusyIndicator {
                anchors.centerIn: parent
                width: parent.width * 0.75
                height: width
                running: tile.busy
                visible: tile.busy
            }
        }

        PlasmaComponents.Label {
            anchors.top: iconBox.bottom
            anchors.topMargin: Kirigami.Units.smallSpacing
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: Kirigami.Units.smallSpacing
            anchors.rightMargin: Kirigami.Units.smallSpacing
            text: tile.title
            textFormat: Text.PlainText
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            maximumLineCount: 2
            elide: Text.ElideRight
        }
    }

    MouseArea {
        id: mouse
        property point pressPoint
        property bool wasDragged: false
        preventStealing: true
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onPressed: event => {
            pressPoint = Qt.point(event.x, event.y);
            wasDragged = false;
            tile.pressedOn();
        }
        onPositionChanged: event => {
            if (!(pressedButtons & Qt.LeftButton))
                return;
            const pointer = Qt.point(event.x, event.y);
            if (tile.dragging) {
                tile.dragged(pointer);
            } else if (Math.hypot(event.x - pressPoint.x, event.y - pressPoint.y)
                       > Qt.styleHints.startDragDistance) {
                wasDragged = true;
                tile.dragStarted(pressPoint, pointer);
            }
        }
        onReleased: tile.dragFinished()
        onCanceled: tile.dragFinished()
        onClicked: event => {
            if (wasDragged)
                return;
            if (event.button === Qt.RightButton)
                tile.menuRequested();
            else if (tile.opensOnClick)
                tile.activated();
        }
        onDoubleClicked: event => {
            if (!wasDragged && event.button === Qt.LeftButton && !tile.opensOnClick)
                tile.activated();
        }
    }

    PlasmaComponents.ToolTip {
        text: (tile.command ? tile.url + "\n$ " + tile.command : tile.url)
              .replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/\n/g, "<br>")
        visible: mouse.containsMouse && !mouse.pressed && !tile.dragging
        delay: 800
    }
}
