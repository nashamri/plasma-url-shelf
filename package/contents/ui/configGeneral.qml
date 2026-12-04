import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    id: page

    property alias cfg_title: titleField.text
    property int cfg_iconSize
    property alias cfg_openInNewWindow: newWindowBox.checked
    property alias cfg_singleClick: singleClickBox.checked
    property alias cfg_groupByType: groupBox.checked

    Kirigami.FormLayout {
        QQC2.TextField {
            id: titleField
            Kirigami.FormData.label: "Title:"
            placeholderText: "Leave empty to hide"
        }

        QQC2.ComboBox {
            Kirigami.FormData.label: "Icon size:"
            textRole: "label"
            valueRole: "size"
            model: [
                { label: "Small", size: 32 },
                { label: "Medium", size: 48 },
                { label: "Large", size: 64 },
                { label: "Huge", size: 96 },
                { label: "Enormous", size: 128 }
            ]
            onActivated: page.cfg_iconSize = currentValue
            Component.onCompleted: currentIndex = indexOfValue(page.cfg_iconSize)
        }

        QQC2.CheckBox {
            id: groupBox
            Kirigami.FormData.label: "Grouping:"
            text: "Group by type (files and folders, web links)"
        }

        QQC2.CheckBox {
            id: singleClickBox
            Kirigami.FormData.label: "Opening:"
            // With the system set to single-click, there is nothing to change.
            enabled: !Qt.styleHints.singleClickActivation
            text: "Open items with a single click"
        }

        QQC2.CheckBox {
            id: newWindowBox
            Kirigami.FormData.label: "Links:"
            text: "Open web links in a new browser window"
        }
    }
}
