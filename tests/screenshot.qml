// Gera a captura do README com dados de exemplo (veja o comando no README).
import QtQuick
import org.kde.kirigami as Kirigami
import "../package/contents/ui"

Window {
    id: window
    width: full.implicitWidth + 48
    height: full.implicitHeight + 112
    visible: true
    color: "#16181b"

    readonly property real now: Date.now() / 1000
    readonly property var accounts: [
        { label: "Work", short: "WRK", dir: "work", data: {
            status: "ok", plan: "Team 5x", fetched_at: now - 60,
            session: { percent: 88, resets_at: now + 6200 },
            weekly: { percent: 64, resets_at: now + 200000 },
            limits: [{ label: "Fable", percent: 97, resets_at: now + 200000 }], credits: null } },
        { label: "Personal", short: "PER", dir: "personal", data: {
            status: "ok", plan: "Pro", fetched_at: now - 60,
            session: { percent: 23, resets_at: now + 17000 },
            weekly: { percent: 72, resets_at: now + 119000 },
            limits: [], credits: null } }
    ]

    Item {
        id: scene
        anchors.fill: parent

        Kirigami.Theme.inherit: false
        Kirigami.Theme.textColor: "#fcfcfc"
        Kirigami.Theme.backgroundColor: "#202326"
        Kirigami.Theme.highlightColor: "#3daee9"
        Kirigami.Theme.neutralTextColor: "#f67400"

        Rectangle { anchors.fill: parent; color: window.color }

        Rectangle {
            x: 24
            y: 20
            width: compact.width + 16
            height: 44
            radius: 8
            color: "#202326"
            CompactView {
                id: compact
                anchors.centerIn: parent
                width: implicitWidth
                height: 36
                accounts: window.accounts
            }
        }

        Rectangle {
            x: 24
            y: 80
            width: full.width
            height: full.height
            radius: 8
            color: "#202326"
            FullView {
                id: full
                width: implicitWidth
                height: implicitHeight
                accounts: window.accounts
                now: window.now
            }
        }
    }

    Timer {
        interval: 1000
        running: true
        onTriggered: scene.grabToImage(result => {
            result.saveToFile(Qt.application.arguments[Qt.application.arguments.length - 1])
            Qt.quit()
        })
    }
}
