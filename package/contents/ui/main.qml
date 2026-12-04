import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC2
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
                           command: item.command || "",
                           isFile: !!item.isFile, mime: item.mime || "",
                           newWindow: item.newWindow || "", inFiles: !!item.inFiles });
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
                         customIcon: l.customIcon, command: l.command,
                         isFile: l.isFile, mime: l.mime, newWindow: l.newWindow,
                         inFiles: l.inFiles });
        }
        Plasmoid.configuration.items = JSON.stringify(items);
    }

    function addText(text) {
        const found = Web.parseItems(text);
        if (found.urls.length === 0 && found.paths.length === 0) {
            showNotice("No web address, file or folder found to add");
            return;
        }
        for (const url of found.urls)
            addItem(url, Web.displayHost(url));
        for (const path of found.paths) {
            launcher.checkPath(path, info => {
                if (info)
                    addItem(info.path, Web.baseName(info.path), info);
                else
                    showNotice("No such file or folder: " + path);
            });
        }
    }

    // address is a web address or a path; info describes a path (see checkPath).
    function addItem(address, title, info) {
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
                       customIcon: "", customImage: "", command: "",
                       isFile: !!info && info.isFile, mime: info ? info.mime : "", newWindow: "", inFiles: false });
        save();
        selectRequested(links.count - 1);
        refresh(linkId);
    }

    function refresh(linkId) {
        const start = indexOfId(linkId);
        if (start === -1 || Web.isPath(links.get(start).url))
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
        if (links.get(index).isFile)
            Qt.openUrlExternally(fileUrl(url));
        else if (!Web.isPath(url))
            openWebLink(links.get(index));
        else if (links.get(index).inFiles)
            openInFileManager(index);
        else
            openTerminal(index);
    }

    function openTerminal(index) {
        if (index < 0 || index >= links.count)
            return;
        const link = links.get(index);
        launcher.openTerminal(link.url, link.command, error => {
            if (error)
                showNotice(error);
        });
    }

    function usesNewWindow(newWindow) {
        return newWindow === "" ? Plasmoid.configuration.openInNewWindow : newWindow === "yes";
    }

    function openWebLink(link) {
        const newWindow = usesNewWindow(link.newWindow);
        if (link.command)
            launcher.openWithCommand(link.url, link.command, newWindow, error => {
                if (error)
                    showNotice(error);
            });
        else if (newWindow)
            launcher.openInNewWindow(link.url);
        else
            Qt.openUrlExternally(link.url);
    }

    function fileUrl(path) {
        return "file://" + path.split("/").map(encodeURIComponent).join("/");
    }

    // Opens a folder, or the folder containing a file with the file selected.
    function openInFileManager(index) {
        if (index < 0 || index >= links.count)
            return;
        const path = links.get(index).url;
        launcher.openFolderWindow(path, () => {
            const folder = links.get(index).isFile ? path.slice(0, path.lastIndexOf("/")) || "/" : path;
            Qt.openUrlExternally(fileUrl(folder));
        });
    }

    function remove(index) {
        if (index < 0 || index >= links.count)
            return;
        forgetRemoved();
        const l = links.get(index);
        removed = { index: index, linkId: l.linkId, url: l.url, title: l.title,
                    renamed: l.renamed, icon: l.icon,
                    customIcon: l.customIcon, customImage: l.customImage, command: l.command,
                    isFile: l.isFile, mime: l.mime, newWindow: l.newWindow, inFiles: l.inFiles };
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
                       command: r.command, isFile: r.isFile, mime: r.mime,
                       newWindow: r.newWindow, inFiles: r.inFiles });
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

    // done(valid) may be called later, because paths have to be checked.
    function applyEdit(linkId, title, address, command, newWindow, inFiles, done) {
        const i = indexOfId(linkId);
        if (i === -1) {
            done(true);
            return;
        }
        if (Web.isPath(links.get(i).url)) {
            const path = Web.localPath(address);
            if (path === "") {
                done(false);
                return;
            }
            // A file stays a file and a folder stays a folder.
            const wantFile = links.get(i).isFile;
            launcher.checkPath(path, info => {
                const valid = info !== null && info.isFile === wantFile;
                const j = indexOfId(linkId);
                if (valid && j !== -1) {
                    links.setProperty(j, "mime", info.mime);
                    links.setProperty(j, "inFiles", !wantFile && inFiles);
                    storeEdit(linkId, title, info.path, wantFile ? "" : command.trim(),
                              Web.baseName(info.path));
                }
                done(valid);
            });
            return;
        }
        const url = Web.normalizeUrl(address);
        if (url !== "") {
            // Remember a choice only if it differs from the widget setting, or one was
            // already made, so that other links keep following the setting.
            if (links.get(i).newWindow !== "" || newWindow !== usesNewWindow(""))
                links.setProperty(i, "newWindow", newWindow ? "yes" : "no");
            storeEdit(linkId, title, url, command.trim(), Web.displayHost(url));
        }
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
            text: "Paste Web Address, File or Folder"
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
            newWindowCheck.checked = root.usesNewWindow(l.newWindow);
            inFilesCheck.checked = l.inFiles;
            editor.file = l.isFile;
            editor.folder = Web.isPath(l.url) && !l.isFile;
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
            linkMenu.file = l.isFile;
            linkMenu.folder = Web.isPath(l.url) && !l.isFile;
            linkMenu.hasCustomIcon = l.customIcon !== "" || l.customImage !== "";
            linkMenu.popup();
        }

        Connections {
            target: root
            function onPasteRequested() { view.paste(); }
            function onSelectRequested(index) {
                grid.currentIndex = index;
                grid.positionViewAtIndex(index);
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
                // Only ever scrolls vertically.
                QQC2.ScrollBar.horizontal.policy: QQC2.ScrollBar.AlwaysOff
                Layout.fillWidth: true
                Layout.fillHeight: true

                ShortcutGrid {
                    id: grid

                    focus: true
                    model: links
                    iconSize: Plasmoid.configuration.iconSize
                    singleClick: Plasmoid.configuration.singleClick
                    grouped: Plasmoid.configuration.groupByType
                    // Room for the scrollbar is always reserved, so that showing it can't
                    // change the layout and cause a binding loop.
                    layoutWidth: Math.max(0, scroll.width - Kirigami.Units.gridUnit)

                    onActivated: index => root.open(index)
                    onMenuRequested: index => view.popupLinkMenu(index)
                    onEmptyMenuRequested: emptyMenu.popup()
                    onReordered: root.save()

                    Keys.onPressed: event => {
                        if (event.matches(StandardKey.Paste)) {
                            view.paste();
                        } else if (event.matches(StandardKey.Copy)) {
                            view.copyAddress(currentIndex);
                        } else if (event.matches(StandardKey.Undo)) {
                            root.undoRemove();
                        } else if (event.key === Qt.Key_Left) {
                            moveCurrent(-1, 0);
                        } else if (event.key === Qt.Key_Right) {
                            moveCurrent(1, 0);
                        } else if (event.key === Qt.Key_Up) {
                            moveCurrent(0, -1);
                        } else if (event.key === Qt.Key_Down) {
                            moveCurrent(0, 1);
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
            explanation: "Copy a web address, file or folder, click here and press Ctrl+V"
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
            property bool file: false

            function submit() {
                const linkId = root.editingId;
                root.applyEdit(linkId, titleField.text, urlField.text, commandField.text,
                               newWindowCheck.checked, inFilesCheck.checked, valid => {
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
                placeholderText: editor.file ? "Leave empty to use the file name"
                                 : editor.folder ? "Leave empty to use the folder name"
                                               : "Leave empty to use the page title"
                onAccepted: editor.submit()
            }
            PlasmaComponents.Label { text: editor.file ? "File" : editor.folder ? "Folder" : "Address" }
            PlasmaComponents.TextField {
                id: urlField
                property bool invalid: false
                Layout.fillWidth: true
                onAccepted: editor.submit()
                onTextEdited: invalid = false
            }
            PlasmaComponents.Label {
                visible: urlField.invalid
                text: editor.file ? "Enter an existing file"
                      : editor.folder ? "Enter an existing folder" : "Enter a valid web address"
                color: Kirigami.Theme.negativeTextColor
            }
            PlasmaComponents.Label {
                visible: !editor.file
                text: editor.folder ? "Startup command (optional)" : "Launch command (optional)"
            }
            PlasmaComponents.TextField {
                id: commandField
                Layout.fillWidth: true
                visible: !editor.file
                placeholderText: editor.folder ? "For example: nix develop"
                                               : "For example: firefox -P work"
                onAccepted: editor.submit()
            }
            PlasmaComponents.CheckBox {
                id: newWindowCheck
                visible: !editor.folder && !editor.file
                text: "Open in a new window"
            }
            PlasmaComponents.CheckBox {
                id: inFilesCheck
                visible: editor.folder
                text: "Open in file manager by default"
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
            property bool file: false

            PlasmaComponents.MenuItem {
                visible: !linkMenu.folder
                height: visible ? implicitHeight : 0
                text: "Open"
                icon.name: "document-open"
                onClicked: root.open(linkMenu.index)
            }
            PlasmaComponents.MenuItem {
                visible: linkMenu.folder
                height: visible ? implicitHeight : 0
                text: "Open Terminal"
                icon.name: "utilities-terminal"
                onClicked: root.openTerminal(linkMenu.index)
            }
            PlasmaComponents.MenuItem {
                visible: linkMenu.folder || linkMenu.file
                height: visible ? implicitHeight : 0
                text: linkMenu.file ? "Open Containing Folder" : "Open in File Manager"
                icon.name: "system-file-manager"
                onClicked: root.openInFileManager(linkMenu.index)
            }
            PlasmaComponents.MenuItem {
                text: linkMenu.folder || linkMenu.file ? "Copy Path" : "Copy Address"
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
                text: linkMenu.folder || linkMenu.file ? "Use Default Icon" : "Use Site Icon"
                icon.name: "edit-reset"
                enabled: linkMenu.hasCustomIcon
                onClicked: root.resetIcon(links.get(linkMenu.index).linkId)
            }
            PlasmaComponents.MenuItem {
                visible: !linkMenu.folder && !linkMenu.file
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
                text: "Group by Type"
                checkable: true
                checked: Plasmoid.configuration.groupByType
                onClicked: Plasmoid.configuration.groupByType = !Plasmoid.configuration.groupByType
            }
            PlasmaComponents.MenuItem {
                text: "Widget Settings…"
                icon.name: "configure"
                onClicked: Plasmoid.internalAction("configure").trigger()
            }
        }
    }
}
