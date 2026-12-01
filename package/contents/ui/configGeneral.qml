import QtCore
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Dialogs
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM
import "i18n.js" as I18n

KCM.SimpleKCM {
    id: page

    property string cfg_accounts
    property string cfg_accountsDefault
    property alias cfg_refreshMinutes: refreshMinutes.value
    property int cfg_refreshMinutesDefault

    readonly property alias model: accounts

    // "short" é palavra reservada, por isso o papel no modelo se chama "tag".
    function serialize() {
        var list = []
        for (var i = 0; i < accounts.count; i++) {
            var a = accounts.get(i)
            list.push({ label: a.label, short: a.tag, dir: a.dir })
        }
        return JSON.stringify(list)
    }

    function load() {
        var list
        try {
            list = JSON.parse(cfg_accounts)
        } catch (e) {
            list = []
        }
        accounts.clear()
        for (var i = 0; i < list.length; i++)
            accounts.append({ label: list[i].label || "", tag: list[i].short || "", dir: list[i].dir || "" })
    }

    function save() {
        cfg_accounts = serialize()
    }

    function addAccount() {
        accounts.append({ label: "", tag: "", dir: "" })
        save()
    }

    function removeAccount(index) {
        accounts.remove(index)
        save()
    }

    function moveAccount(index, delta) {
        var target = index + delta
        if (target < 0 || target >= accounts.count) return
        accounts.move(index, target, 1)
        save()
    }

    function setField(index, role, value) {
        accounts.setProperty(index, role, value)
        save()
    }

    function localPath(url) {
        return decodeURIComponent(url.toString().replace(/^file:\/\//, ""))
    }

    Component.onCompleted: load()
    // Recarrega só quando a mudança vem de fora (ex.: botão "Padrões").
    onCfg_accountsChanged: if (cfg_accounts !== serialize()) load()

    ListModel { id: accounts }

    FolderDialog {
        id: folderDialog
        property int target: -1
        title: I18n.tr("Claude folder")
        currentFolder: StandardPaths.writableLocation(StandardPaths.HomeLocation)
        onAccepted: {
            var path = page.localPath(selectedFolder)
            var home = page.localPath(StandardPaths.writableLocation(StandardPaths.HomeLocation))
            if (path === home || path.indexOf(home + "/") === 0) path = "~" + path.slice(home.length)
            page.setField(target, "dir", path)
        }
    }

    ColumnLayout {
        spacing: Kirigami.Units.largeSpacing

        Repeater {
            model: accounts

            QQC2.Frame {
                id: entry
                required property int index
                required property string label
                required property string tag
                required property string dir

                objectName: "account" + index
                Layout.fillWidth: true

                // Digitar desfaz o vínculo do campo; a pasta escolhida no diálogo entra por aqui.
                onDirChanged: if (dirField.text !== dir) dirField.text = dir

                GridLayout {
                    anchors.fill: parent
                    columns: 2

                    RowLayout {
                        Layout.columnSpan: 2
                        Layout.fillWidth: true

                        Kirigami.Heading {
                            level: 4
                            text: I18n.tr("Account %1", entry.index + 1)
                            Layout.fillWidth: true
                        }
                        QQC2.ToolButton {
                            icon.name: "arrow-up"
                            enabled: entry.index > 0
                            onClicked: page.moveAccount(entry.index, -1)
                            QQC2.ToolTip.text: I18n.tr("Move up")
                            QQC2.ToolTip.visible: hovered
                        }
                        QQC2.ToolButton {
                            icon.name: "arrow-down"
                            enabled: entry.index < accounts.count - 1
                            onClicked: page.moveAccount(entry.index, 1)
                            QQC2.ToolTip.text: I18n.tr("Move down")
                            QQC2.ToolTip.visible: hovered
                        }
                        QQC2.ToolButton {
                            icon.name: "edit-delete"
                            onClicked: page.removeAccount(entry.index)
                            QQC2.ToolTip.text: I18n.tr("Remove account")
                            QQC2.ToolTip.visible: hovered
                        }
                    }

                    QQC2.Label { text: I18n.tr("Claude folder:"); Layout.alignment: Qt.AlignRight }
                    RowLayout {
                        Layout.fillWidth: true
                        QQC2.TextField {
                            id: dirField
                            objectName: "dirField"
                            Layout.fillWidth: true
                            text: entry.dir
                            placeholderText: I18n.tr("e.g. ~/.claude-work")
                            onTextEdited: page.setField(entry.index, "dir", text)
                        }
                        QQC2.Button {
                            icon.name: "folder-open"
                            onClicked: {
                                folderDialog.target = entry.index
                                folderDialog.open()
                            }
                            QQC2.ToolTip.text: I18n.tr("Choose folder")
                            QQC2.ToolTip.visible: hovered
                        }
                    }

                    QQC2.Label { text: I18n.tr("Name:"); Layout.alignment: Qt.AlignRight }
                    QQC2.TextField {
                        objectName: "labelField"
                        Layout.fillWidth: true
                        text: entry.label
                        placeholderText: I18n.tr("auto")
                        onTextEdited: page.setField(entry.index, "label", text)
                    }

                    QQC2.Label { text: I18n.tr("Panel tag:"); Layout.alignment: Qt.AlignRight }
                    QQC2.TextField {
                        objectName: "tagField"
                        Layout.preferredWidth: Kirigami.Units.gridUnit * 7
                        text: entry.tag
                        maximumLength: 4
                        placeholderText: I18n.tr("auto")
                        onTextEdited: page.setField(entry.index, "tag", text)
                    }
                }
            }
        }

        QQC2.Button {
            icon.name: "list-add"
            text: I18n.tr("Add account")
            onClicked: page.addAccount()
        }

        QQC2.Label {
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            opacity: 0.7
            text: I18n.tr("Use the same folder you set in CLAUDE_CONFIG_DIR. Folders starting with a dot are hidden in the folder picker: press Ctrl+H or type the path.")
        }

        RowLayout {
            QQC2.Label { text: I18n.tr("Refresh every (min):") }
            QQC2.SpinBox {
                id: refreshMinutes
                from: 2
                to: 60
            }
        }
    }
}
