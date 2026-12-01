import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    id: page

    property alias cfg_title: titleField.text
    property int cfg_iconSize
    property alias cfg_openInNewWindow: newWindowBox.checked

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
            id: newWindowBox
            Kirigami.FormData.label: "Links:"
            text: "Open in a new browser window"
        }
    }
}
