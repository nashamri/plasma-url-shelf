import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.iconthemes as KIconThemes
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.extras as PlasmaExtras
import "../code/web.js" as Web
import "../code/iconstore.js" as IconStore

PlasmoidItem {
    id: root

    preferredRepresentation: fullRepresentation

    // The link being edited, and the last one removed (for undo).
    property string editingId: ""
    property var removed: null
    property string notice: ""

    signal pasteRequested()
    signal selectRequested(int index)

    ListModel { id: links }
    SiteFetcher { id: fetcher }
    Launcher { id: launcher }
    ImageReader { id: imageReader }

    function indexOfId(linkId) {
        for (let i = 0; i < links.count; ++i) {
            if (links.get(i).linkId === linkId)
                return i;
        }
        return -1;
    }

    function load() {
        let saved = [];
        try {
            saved = JSON.parse(Plasmoid.configuration.items);
        } catch (e) {
            console.warn("URL Shelf: could not read saved links:", e);
        }
        for (const item of saved) {
            let icon = "", customImage = "";
            try {
                icon = IconStore.load(item.id);
                customImage = IconStore.load(imageKey(item.id));
            } catch (e) {
                console.warn("URL Shelf: could not load icon:", e);
            }
            links.append({ linkId: item.id, url: item.url, title: item.title,
                           renamed: !!item.renamed, icon: icon, busy: false,
                           customIcon: item.customIcon || "", customImage: customImage,
                           command: item.command || "" });
        }
    }

    // The user's own image is stored beside the site's icon, so either can be restored.
    function imageKey(linkId) {
        return linkId + ":custom";
    }

    // choice is an icon theme name or the path of an image file.
    function setCustomIcon(linkId, choice) {
        if (choice === "" || indexOfId(linkId) === -1)
            return;
        if (!choice.startsWith("/")) {
            applyCustomIcon(linkId, choice, "");
            return;
        }
        imageReader.read(choice, (uri, error) => {
            if (error)
                showNotice(error);
            else
                applyCustomIcon(linkId, "", uri);
        });
    }

    // With both name and image empty, this restores the site's icon.
    function applyCustomIcon(linkId, name, image) {
        const i = indexOfId(linkId);
        if (i === -1)
            return;
        links.setProperty(i, "customIcon", name);
        links.setProperty(i, "customImage", image);
        try {
            if (image)
                IconStore.save(imageKey(linkId), image);
            else
                IconStore.remove(imageKey(linkId));
        } catch (e) {
            console.warn("URL Shelf: could not store the custom icon:", e);
        }
        save();
    }

    function resetIcon(linkId) {
        applyCustomIcon(linkId, "", "");
        const i = indexOfId(linkId);
        if (i !== -1 && links.get(i).icon === "")
            refresh(linkId);
    }

    function save() {
        const items = [];
        for (let i = 0; i < links.count; ++i) {
            const l = links.get(i);
            items.push({ id: l.linkId, url: l.url, title: l.title, renamed: l.renamed,
                         customIcon: l.customIcon, command: l.command });
        }
        Plasmoid.configuration.items = JSON.stringify(items);
    }

    function addText(text) {
        const found = Web.parseItems(text);
        if (found.urls.length === 0 && found.paths.length === 0) {
            showNotice("No web address or folder found to add");
            return;
        }
        for (const url of found.urls)
            addItem(url, Web.displayHost(url));
        for (const path of found.paths) {
            launcher.checkFolder(path, folder => {
                if (folder)
                    addItem(folder, Web.folderName(folder));
                else
                    showNotice("Not a folder: " + path);
            });
        }
    }

    // address is a web address or a folder path.
    function addItem(address, title) {
        for (let i = 0; i < links.count; ++i) {
            if (links.get(i).url === address) {
                showNotice("That is already here");
                selectRequested(i);
                return;
            }
        }
        const linkId = Date.now().toString(36) + Math.random().toString(36).slice(2, 8);
        links.append({ linkId: linkId, url: address, title: title,
                       renamed: false, icon: "", busy: false,
                       customIcon: "", customImage: "", command: "" });
        save();
        selectRequested(links.count - 1);
        refresh(linkId);
    }

    function refresh(linkId) {
        const start = indexOfId(linkId);
        if (start === -1 || Web.isFolder(links.get(start).url))
            return;
        const url = links.get(start).url;
        links.setProperty(start, "busy", true);
        fetcher.fetch(url, result => {
            // The link may have moved, changed or been removed meanwhile.
            const i = indexOfId(linkId);
            if (i === -1 || links.get(i).url !== url)
                return;
            links.setProperty(i, "busy", false);
            if (result.title && !links.get(i).renamed)
                links.setProperty(i, "title", result.title);
            if (result.icon) {
                links.setProperty(i, "icon", result.icon);
                try {
                    IconStore.save(linkId, result.icon);
                } catch (e) {
                    console.warn("URL Shelf: could not save icon:", e);
                }
            } else if (!links.get(i).customIcon && !links.get(i).customImage) {
                showNotice("No icon found for " + Web.displayHost(url));
            }
            save();
        });
    }

    function open(index) {
        if (index < 0 || index >= links.count)
            return;
        const url = links.get(index).url;
        if (Web.isFolder(url))
            launcher.openTerminal(url, links.get(index).command, error => {
                if (error)
                    showNotice(error);
            });
        else if (Plasmoid.configuration.openInNewWindow)
            launcher.openInNewWindow(url);
        else
            Qt.openUrlExternally(url);
    }

    function openFolder(index) {
        if (index < 0 || index >= links.count)
            return;
        const path = links.get(index).url;
        launcher.openFolderWindow(path, () => {
            Qt.openUrlExternally("file://" + path.split("/").map(encodeURIComponent).join("/"));
        });
    }

    function remove(index) {
        if (index < 0 || index >= links.count)
            return;
        forgetRemoved();
        const l = links.get(index);
        removed = { index: index, linkId: l.linkId, url: l.url, title: l.title,
                    renamed: l.renamed, icon: l.icon,
                    customIcon: l.customIcon, customImage: l.customImage, command: l.command };
        links.remove(index);
        save();
        undoTimer.restart();
    }

    function undoRemove() {
        if (!removed)
            return;
        const r = removed;
        removed = null;
        undoTimer.stop();
        links.insert(Math.min(r.index, links.count),
                     { linkId: r.linkId, url: r.url, title: r.title,
                       renamed: r.renamed, icon: r.icon, busy: false,
                       customIcon: r.customIcon, customImage: r.customImage,
                       command: r.command });
        save();
    }

    function forgetRemoved() {
        if (!removed)
            return;
        try {
            IconStore.remove(removed.linkId);
            IconStore.remove(imageKey(removed.linkId));
        } catch (e) {
            console.warn("URL Shelf: could not delete icon:", e);
        }
        removed = null;
    }

    // done(valid) may be called later, because folders have to be checked.
    function applyEdit(linkId, title, address, command, done) {
        const i = indexOfId(linkId);
        if (i === -1) {
            done(true);
            return;
        }
        if (Web.isFolder(links.get(i).url)) {
            const path = Web.localPath(address);
            if (path === "") {
                done(false);
                return;
            }
            launcher.checkFolder(path, folder => {
                if (folder)
                    storeEdit(linkId, title, folder, command.trim(), Web.folderName(folder));
                done(folder !== "");
            });
            return;
        }
        const url = Web.normalizeUrl(address);
        if (url !== "")
            storeEdit(linkId, title, url, "", Web.displayHost(url));
        done(url !== "");
    }

    function storeEdit(linkId, title, address, command, defaultTitle) {
        const i = indexOfId(linkId);
        if (i === -1)
            return;
        const old = links.get(i);
        const addressChanged = address !== old.url;
        const name = title.trim();
        if (name === "") {
            links.setProperty(i, "renamed", false);
            links.setProperty(i, "title", defaultTitle);
        } else if (name !== old.title) {
            links.setProperty(i, "renamed", true);
            links.setProperty(i, "title", name);
        } else if (addressChanged && !old.renamed) {
            links.setProperty(i, "title", defaultTitle);
        }
        links.setProperty(i, "command", command);
        if (addressChanged) {
            links.setProperty(i, "url", address);
            links.setProperty(i, "icon", "");
            IconStore.remove(linkId);
        }
        save();
        if (addressChanged || name === "")
            refresh(linkId);
    }

    function showNotice(text) {
        notice = text;
        noticeTimer.restart();
    }

    Timer {
        id: undoTimer
        interval: 8000
        onTriggered: root.forgetRemoved()
    }

    Timer {
        id: noticeTimer
        interval: 4000
        onTriggered: root.notice = ""
    }

    Plasmoid.contextualActions: [
        PlasmaCore.Action {
            text: "Paste Web Address or Folder"
            icon.name: "edit-paste"
            onTriggered: root.pasteRequested()
        }
    ]

    Component.onCompleted: load()

    fullRepresentation: FocusScope {
        id: view

        Layout.minimumWidth: Kirigami.Units.gridUnit * 13
        Layout.minimumHeight: Kirigami.Units.gridUnit * 13
        Layout.preferredWidth: Kirigami.Units.gridUnit * 22
        Layout.preferredHeight: Kirigami.Units.gridUnit * 16

        // Used only to read and write the clipboard.
        TextEdit {
            id: clipboard
            visible: false
            textFormat: TextEdit.PlainText
        }

        function paste() {
            clipboard.clear();
            clipboard.paste();
            root.addText(clipboard.text);
            clipboard.clear();
        }

        function copyAddress(index) {
            if (index < 0 || index >= links.count)
                return;
            clipboard.text = links.get(index).url;
            clipboard.selectAll();
            clipboard.copy();
            clipboard.clear();
            root.showNotice("Copied");
        }

        function edit(index) {
            if (index < 0 || index >= links.count)
                return;
            const l = links.get(index);
            root.editingId = l.linkId;
            titleField.text = l.title;
            urlField.text = l.url;
            commandField.text = l.command;
            editor.folder = Web.isFolder(l.url);
            urlField.invalid = false;
            titleField.forceActiveFocus();
            titleField.selectAll();
        }

        function closeEditor() {
            root.editingId = "";
            grid.forceActiveFocus();
        }

        // A new dialog each time, so that choosing the same icon again still registers.
        property QtObject iconDialog: null

        function chooseIcon(index) {
            if (index < 0 || index >= links.count)
                return;
            if (iconDialog)
                iconDialog.destroy();
            iconDialog = iconDialogComponent.createObject(view, { linkId: links.get(index).linkId });
            iconDialog.open();
        }

        Component {
            id: iconDialogComponent
            KIconThemes.IconDialog {
                property string linkId
                title: "Choose an Icon"
                onIconNameChanged: root.setCustomIcon(linkId, String(iconName))
            }
        }

        function popupLinkMenu(index) {
            const l = links.get(index);
            linkMenu.index = index;
            linkMenu.folder = Web.isFolder(l.url);
            linkMenu.hasCustomIcon = l.customIcon !== "" || l.customImage !== "";
            linkMenu.popup();
        }

        Connections {
            target: root
            function onPasteRequested() { view.paste(); }
            function onSelectRequested(index) {
                grid.currentIndex = index;
                grid.positionViewAtIndex(index, GridView.Contain);
            }
        }

        // Clicks on empty space.
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onPressed: event => {
                grid.forceActiveFocus();
                grid.currentIndex = -1;
                if (event.button === Qt.RightButton)
                    emptyMenu.popup();
            }
        }

        ColumnLayout {
            anchors.fill: parent
            enabled: root.editingId === ""
            opacity: enabled ? 1 : 0.15
            spacing: Kirigami.Units.smallSpacing

            PlasmaExtras.Heading {
                Layout.fillWidth: true
                level: 4
                visible: text !== ""
                text: Plasmoid.configuration.title
                textFormat: Text.PlainText
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
            }

            PlasmaComponents.ScrollView {
                id: scroll
                Layout.fillWidth: true
                Layout.fillHeight: true

                GridView {
                    id: grid

                    readonly property int iconSize: Plasmoid.configuration.iconSize
                    readonly property int minCellWidth: Math.max(iconSize + Kirigami.Units.gridUnit * 2,
                                                                 Kirigami.Units.gridUnit * 5)

                    focus: true
                    clip: true
                    model: links
                    currentIndex: -1
                    keyNavigationEnabled: true
                    boundsBehavior: Flickable.StopAtBounds
                    // Stretch cells to fill the width. Room for the scrollbar is always reserved,
                    // so that showing it can't change the layout and cause a binding loop.
                    readonly property real usableWidth: Math.max(0, scroll.width - Kirigami.Units.gridUnit)
                    cellWidth: Math.floor(usableWidth / Math.max(1, Math.floor(usableWidth / minCellWidth)))
                    cellHeight: iconSize + Kirigami.Units.gridUnit * 2
                                + Kirigami.Units.largeSpacing + Kirigami.Units.smallSpacing * 2

                    // Reordering by drag. The pointer is kept in viewport coordinates, so
                    // that the dragged tile stays under it while the view scrolls.
                    property string dragId: ""
                    property point dragPointer
                    property point dragGrip
                    property bool dragMoved: false

                    function dragTo(pointer) {
                        dragPointer = pointer;
                        reorder();
                    }

                    function reorder() {
                        const from = root.indexOfId(dragId);
                        if (from === -1)
                            return;
                        const x = Math.max(0, Math.min(dragPointer.x, cellWidth * columns - 1));
                        const y = Math.max(0, Math.min(dragPointer.y, height - 1)) + contentY;
                        const to = Math.min(links.count - 1,
                                            Math.floor(y / cellHeight) * columns + Math.floor(x / cellWidth));
                        if (to >= 0 && to !== from) {
                            links.move(from, to, 1);
                            currentIndex = to;
                            dragMoved = true;
                        }
                    }

                    function endDrag() {
                        if (dragId === "")
                            return;
                        dragId = "";
                        if (dragMoved)
                            root.save();
                        dragMoved = false;
                    }

                    readonly property int columns: Math.max(1, Math.floor(width / Math.max(1, cellWidth)))

                    moveDisplaced: Transition {
                        NumberAnimation { properties: "x,y"; duration: Kirigami.Units.shortDuration }
                    }

                    // Scroll while dragging near the top or bottom edge.
                    Timer {
                        interval: 16
                        repeat: true
                        running: grid.dragId !== "" && grid.contentHeight > grid.height
                        onTriggered: {
                            const edge = Kirigami.Units.gridUnit * 2;
                            const step = grid.dragPointer.y < edge ? -8
                                       : grid.dragPointer.y > grid.height - edge ? 8 : 0;
                            const max = grid.originY + grid.contentHeight - grid.height;
                            const next = Math.max(grid.originY, Math.min(max, grid.contentY + step));
                            if (next !== grid.contentY) {
                                grid.contentY = next;
                                grid.reorder();
                            }
                        }
                    }

                    // Leave clicks on empty space to the area behind.
                    interactive: contentHeight > height

                    delegate: Tile {
                        id: link
                        dragging: grid.dragId === linkId
                        dragOffset: dragging
                                    ? Qt.point(grid.dragPointer.x + grid.contentX - grid.dragGrip.x - x,
                                               grid.dragPointer.y + grid.contentY - grid.dragGrip.y - y)
                                    : Qt.point(0, 0)
                        onDragStarted: (grip, pointer) => {
                            grid.dragGrip = grip;
                            grid.dragPointer = link.mapToItem(grid, pointer.x, pointer.y);
                            grid.dragId = linkId;
                        }
                        onDragged: pointer => grid.dragTo(link.mapToItem(grid, pointer.x, pointer.y))
                        onDragFinished: grid.endDrag()
                        width: grid.cellWidth
                        height: grid.cellHeight
                        iconSize: grid.iconSize
                        singleClick: Plasmoid.configuration.singleClick
                        selected: GridView.isCurrentItem && grid.activeFocus
                        onPressedOn: {
                            grid.forceActiveFocus();
                            grid.currentIndex = index;
                        }
                        onActivated: root.open(index)
                        onMenuRequested: view.popupLinkMenu(index)
                    }

                    TapHandler {
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onTapped: (point, button) => {
                            if (grid.indexAt(point.position.x + grid.contentX,
                                             point.position.y + grid.contentY) !== -1)
                                return;
                            grid.forceActiveFocus();
                            grid.currentIndex = -1;
                            if (button === Qt.RightButton)
                                emptyMenu.popup();
                        }
                    }

                    Keys.onPressed: event => {
                        if (event.matches(StandardKey.Paste)) {
                            view.paste();
                        } else if (event.matches(StandardKey.Copy)) {
                            view.copyAddress(currentIndex);
                        } else if (event.matches(StandardKey.Undo)) {
                            root.undoRemove();
                        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                            root.open(currentIndex);
                        } else if (event.key === Qt.Key_Delete) {
                            root.remove(currentIndex);
                        } else if (event.key === Qt.Key_F2) {
                            view.edit(currentIndex);
                        } else if (event.key === Qt.Key_Escape) {
                            currentIndex = -1;
                        } else {
                            return;
                        }
                        event.accepted = true;
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                visible: root.removed !== null || root.notice !== ""

                PlasmaComponents.Label {
                    Layout.fillWidth: true
                    text: root.notice !== "" ? root.notice
                          : root.removed ? "Removed " + root.removed.title : ""
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                }

                PlasmaComponents.Button {
                    visible: root.removed !== null
                    text: "Undo"
                    icon.name: "edit-undo"
                    onClicked: root.undoRemove()
                }
            }
        }

        PlasmaExtras.PlaceholderMessage {
            anchors.centerIn: parent
            width: parent.width - Kirigami.Units.gridUnit * 2
            visible: links.count === 0 && root.editingId === ""
            iconName: parent.height >= Kirigami.Units.gridUnit * 15 ? "internet-web-browser" : ""
            text: "Nothing here yet"
            explanation: "Copy a web address or folder, click here and press Ctrl+V"
        }

        DropArea {
            anchors.fill: parent
            onEntered: drag => drag.accepted = drag.hasUrls || drag.hasText
            onDropped: drop => {
                const text = drop.hasUrls ? drop.urls.join("\n") : drop.text;
                root.addText(text);
                drop.accept(Qt.CopyAction);
            }
        }

        // Editor for a link's name and address.
        ColumnLayout {
            anchors.centerIn: parent
            width: parent.width - Kirigami.Units.gridUnit * 2
            visible: root.editingId !== ""

            property bool folder: false

            function submit() {
                const linkId = root.editingId;
                root.applyEdit(linkId, titleField.text, urlField.text, commandField.text, valid => {
                    // The editor may have been closed while the folder was checked.
                    if (root.editingId !== linkId)
                        return;
                    if (valid)
                        view.closeEditor();
                    else
                        urlField.invalid = true;
                });
            }

            id: editor
            Keys.onEscapePressed: view.closeEditor()

            PlasmaComponents.Label { text: "Name" }
            PlasmaComponents.TextField {
                id: titleField
                Layout.fillWidth: true
                placeholderText: editor.folder ? "Leave empty to use the folder name"
                                               : "Leave empty to use the page title"
                onAccepted: editor.submit()
            }
            PlasmaComponents.Label { text: editor.folder ? "Folder" : "Address" }
            PlasmaComponents.TextField {
                id: urlField
                property bool invalid: false
                Layout.fillWidth: true
                onAccepted: editor.submit()
                onTextEdited: invalid = false
            }
            PlasmaComponents.Label {
                visible: urlField.invalid
                text: editor.folder ? "Enter an existing folder" : "Enter a valid web address"
                color: Kirigami.Theme.negativeTextColor
            }
            PlasmaComponents.Label {
                visible: editor.folder
                text: "Startup command (optional)"
            }
            PlasmaComponents.TextField {
                id: commandField
                Layout.fillWidth: true
                visible: editor.folder
                placeholderText: "For example: nix develop"
                onAccepted: editor.submit()
            }
            RowLayout {
                Layout.alignment: Qt.AlignRight
                PlasmaComponents.Button {
                    text: "Cancel"
                    icon.name: "dialog-cancel"
                    onClicked: view.closeEditor()
                }
                PlasmaComponents.Button {
                    text: "Save"
                    icon.name: "dialog-ok"
                    onClicked: editor.submit()
                }
            }
        }

        PlasmaComponents.Menu {
            id: linkMenu
            property int index: -1
            property bool hasCustomIcon: false
            property bool folder: false

            PlasmaComponents.MenuItem {
                text: linkMenu.folder ? "Open Terminal" : "Open"
                icon.name: linkMenu.folder ? "utilities-terminal" : "document-open"
                onClicked: root.open(linkMenu.index)
            }
            PlasmaComponents.MenuItem {
                visible: linkMenu.folder
                height: visible ? implicitHeight : 0
                text: "Open in File Manager"
                icon.name: "system-file-manager"
                onClicked: root.openFolder(linkMenu.index)
            }
            PlasmaComponents.MenuItem {
                text: linkMenu.folder ? "Copy Path" : "Copy Address"
                icon.name: "edit-copy"
                onClicked: view.copyAddress(linkMenu.index)
            }
            PlasmaComponents.MenuItem {
                text: "Edit…"
                icon.name: "edit-rename"
                onClicked: view.edit(linkMenu.index)
            }
            PlasmaComponents.MenuItem {
                text: "Change Icon…"
                icon.name: "preferences-desktop-icons"
                onClicked: view.chooseIcon(linkMenu.index)
            }
            PlasmaComponents.MenuItem {
                text: linkMenu.folder ? "Use Default Icon" : "Use Site Icon"
                icon.name: "edit-reset"
                enabled: linkMenu.hasCustomIcon
                onClicked: root.resetIcon(links.get(linkMenu.index).linkId)
            }
            PlasmaComponents.MenuItem {
                visible: !linkMenu.folder
                height: visible ? implicitHeight : 0
                text: "Refresh Icon and Title"
                icon.name: "view-refresh"
                onClicked: root.refresh(links.get(linkMenu.index).linkId)
            }
            PlasmaComponents.MenuItem {
                text: "Remove"
                icon.name: "edit-delete"
                onClicked: root.remove(linkMenu.index)
            }
        }

        PlasmaComponents.Menu {
            id: emptyMenu

            PlasmaComponents.MenuItem {
                text: "Paste"
                icon.name: "edit-paste"
                onClicked: view.paste()
            }
            PlasmaComponents.MenuItem {
                text: "Widget Settings…"
                icon.name: "configure"
                onClicked: Plasmoid.internalAction("configure").trigger()
            }
        }
    }
}
