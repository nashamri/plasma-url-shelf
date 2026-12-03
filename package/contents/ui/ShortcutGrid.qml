import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.plasma.extras as PlasmaExtras
import "../code/web.js" as Web
import "../code/layout.js" as Grid

// The tiles, optionally under a heading for each type, with selection and
// reordering by drag. GridView can't be used because it has no sections.
Flickable {
    id: view

    property ListModel model
    property int iconSize: 64
    property bool singleClick: false
    property bool grouped: false
    // The width to lay out in, which mustn't depend on whether a scrollbar shows.
    property real layoutWidth: width
    property int currentIndex: -1

    signal activated(int index)
    signal menuRequested(int index)
    signal emptyMenuRequested()
    signal reordered()

    readonly property int minCellWidth: Math.max(iconSize + Kirigami.Units.gridUnit * 2,
                                                 Kirigami.Units.gridUnit * 5)
    readonly property int columns: Math.max(1, Math.floor(layoutWidth / minCellWidth))
    readonly property int cellWidth: Math.floor(layoutWidth / columns)
    readonly property int cellHeight: iconSize + Kirigami.Units.gridUnit * 2
                                      + Kirigami.Units.largeSpacing + Kirigami.Units.smallSpacing * 2
    readonly property int headerHeight: Math.round(Kirigami.Units.gridUnit * 1.8)

    // Raised on every model change, so that the layout is worked out again.
    property int revision: 0
    readonly property var arrangement: {
        revision;
        const isPath = [];
        for (let i = 0; model && i < model.count; ++i)
            isPath.push(Web.isPath(model.get(i).url));
        return Grid.compute(isPath, grouped, columns, cellWidth, cellHeight, headerHeight);
    }

    contentWidth: width
    contentHeight: arrangement.height
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    interactive: contentHeight > height

    function positionViewAtIndex(index) {
        const p = arrangement.positions[index];
        if (!p)
            return;
        // Show the group's heading along with its first row.
        const top = Math.max(0, p.y - (grouped ? headerHeight : 0));
        if (top < contentY)
            contentY = top;
        else if (p.y + cellHeight > contentY + height)
            contentY = Math.max(0, Math.min(p.y, p.y + cellHeight - height));
    }

    function moveCurrent(dx, dy) {
        currentIndex = Grid.neighbour(arrangement, currentIndex, dx, dy);
        positionViewAtIndex(currentIndex);
    }

    Connections {
        target: view.model
        function onRowsInserted(parent, first, last) {
            if (view.currentIndex >= first)
                view.currentIndex += last - first + 1;
            view.revision++;
        }
        function onRowsRemoved(parent, first, last) {
            if (view.currentIndex > last)
                view.currentIndex -= last - first + 1;
            view.currentIndex = Math.min(view.currentIndex, view.model.count - 1);
            view.revision++;
        }
        function onRowsMoved() { view.revision++; }
        function onDataChanged() { view.revision++; }
        function onModelReset() { view.revision++; }
    }

    onContentHeightChanged: {
        if (!moving)
            contentY = Math.max(0, Math.min(contentY, contentHeight - height));
    }

    // Reordering by drag. The pointer is kept in viewport coordinates, so that the
    // dragged tile stays under it while the view scrolls.
    property string dragId: ""
    property point dragPointer
    property point dragGrip
    property bool dragMoved: false

    function dragIndex() {
        for (let i = 0; i < model.count; ++i) {
            if (model.get(i).linkId === dragId)
                return i;
        }
        return -1;
    }

    function reorder() {
        const from = dragIndex();
        if (from === -1)
            return;
        // A tile can only be moved within its own group.
        const to = Grid.dropTarget(arrangement, arrangement.positions[from].group,
                                   dragPointer.x, dragPointer.y + contentY, cellWidth, cellHeight);
        if (to >= 0 && to !== from) {
            currentIndex = to;
            dragMoved = true;
            model.move(from, to, 1);
        }
    }

    function endDrag() {
        if (dragId === "")
            return;
        dragId = "";
        if (dragMoved)
            reordered();
        dragMoved = false;
    }

    // Scroll while dragging near the top or bottom edge.
    Timer {
        interval: 16
        repeat: true
        running: view.dragId !== "" && view.contentHeight > view.height
        onTriggered: {
            const edge = Kirigami.Units.gridUnit * 2;
            const step = view.dragPointer.y < edge ? -8 : view.dragPointer.y > view.height - edge ? 8 : 0;
            const next = Math.max(0, Math.min(view.contentHeight - view.height, view.contentY + step));
            if (next !== view.contentY) {
                view.contentY = next;
                view.reorder();
            }
        }
    }

    // Clicks on empty space.
    MouseArea {
        width: view.width
        height: Math.max(view.height, view.contentHeight)
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: event => {
            view.forceActiveFocus();
            view.currentIndex = -1;
            if (event.button === Qt.RightButton)
                view.emptyMenuRequested();
        }
    }

    Repeater {
        model: view.arrangement.headers.length

        Item {
            required property int index
            readonly property var header: view.arrangement.headers[index]

            y: header ? header.y : 0
            width: view.layoutWidth
            height: view.headerHeight

            PlasmaExtras.Heading {
                id: title
                anchors.left: parent.left
                anchors.leftMargin: Kirigami.Units.smallSpacing
                anchors.verticalCenter: parent.verticalCenter
                level: 5
                font.bold: true
                text: parent.header ? parent.header.title : ""
            }

            Kirigami.Separator {
                anchors.left: title.right
                anchors.right: parent.right
                anchors.margins: Kirigami.Units.largeSpacing
                anchors.verticalCenter: parent.verticalCenter
            }
        }
    }

    Repeater {
        model: view.model

        Tile {
            id: tile

            readonly property var place: view.arrangement.positions[index]

            x: place ? place.x : 0
            y: place ? place.y : 0
            width: view.cellWidth
            height: view.cellHeight
            iconSize: view.iconSize
            singleClick: view.singleClick
            selected: view.currentIndex === index && view.activeFocus
            dragging: view.dragId === linkId
            dragOffset: dragging
                        ? Qt.point(view.dragPointer.x - view.dragGrip.x - x,
                                   view.dragPointer.y + view.contentY - view.dragGrip.y - y)
                        : Qt.point(0, 0)

            // Tiles slide aside during a drag.
            Behavior on x {
                enabled: view.dragId !== ""
                NumberAnimation { duration: Kirigami.Units.shortDuration }
            }
            Behavior on y {
                enabled: view.dragId !== ""
                NumberAnimation { duration: Kirigami.Units.shortDuration }
            }

            onPressedOn: {
                view.forceActiveFocus();
                view.currentIndex = index;
            }
            onActivated: view.activated(index)
            onMenuRequested: view.menuRequested(index)
            onDragStarted: (grip, pointer) => {
                view.dragGrip = grip;
                view.dragPointer = tile.mapToItem(view, pointer.x, pointer.y);
                view.dragId = linkId;
            }
            onDragged: pointer => {
                view.dragPointer = tile.mapToItem(view, pointer.x, pointer.y);
                view.reorder();
            }
            onDragFinished: view.endDrag()
        }
    }
}
