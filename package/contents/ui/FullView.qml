import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC3
import "format.js" as Format
import "i18n.js" as I18n

Item {
    id: view

    property var accounts: []
    property real now: Date.now() / 1000
    property var renewing: ({})
    property var renewFailed: ({})
    property bool busy: false

    signal refreshRequested()
    signal renewRequested(string dir)
    signal configureRequested()

    // Com muitas contas a lista rola em vez de a janela crescer sem limite.
    readonly property real maxListHeight: Kirigami.Units.gridUnit * 30

    implicitWidth: Kirigami.Units.gridUnit * 22
    implicitHeight: Math.min(content.implicitHeight, maxListHeight)
        + footer.implicitHeight + Kirigami.Units.largeSpacing * 3

    PC3.ScrollView {
        id: scroll
        anchors {
            left: parent.left
            right: parent.right
            top: parent.top
            bottom: footer.top
            margins: Kirigami.Units.largeSpacing
        }
        contentWidth: availableWidth

        ColumnLayout {
            id: content
            width: scroll.availableWidth
            spacing: Kirigami.Units.largeSpacing

            PC3.Label {
                visible: view.accounts.length === 0
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                text: I18n.tr("No accounts configured. Click “Configure accounts”.")
            }

            Repeater {
                model: view.accounts

                ColumnLayout {
                    id: card
                    required property var modelData
                    required property int index
                    readonly property var info: modelData.data
                    readonly property bool stale: !!info && info.status !== "ok"

                    Layout.fillWidth: true
                    spacing: Kirigami.Units.smallSpacing

                    Kirigami.Separator {
                        visible: card.index > 0
                        Layout.fillWidth: true
                        Layout.bottomMargin: Kirigami.Units.smallSpacing
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        Kirigami.Heading { level: 3; text: card.modelData.label }
                        PC3.Label {
                            text: card.info && card.info.plan ? card.info.plan : ""
                            opacity: 0.6
                            Layout.fillWidth: true
                        }
                    }

                    PC3.Label {
                        Layout.fillWidth: true
                        wrapMode: Text.WordWrap
                        font: Kirigami.Theme.smallFont
                        color: card.stale ? Kirigami.Theme.neutralTextColor : Kirigami.Theme.textColor
                        opacity: card.stale ? 1 : 0.6
                        text: {
                            var message = Format.statusText(card.info, view.now)
                            if (card.stale && card.info.fetched_at)
                                message += " · " + I18n.tr("values from %1", Format.clock(card.info.fetched_at, view.now))
                            return message
                        }
                    }

                    RowLayout {
                        visible: !!card.info && card.info.status === "expired"
                        Layout.fillWidth: true
                        PC3.Button {
                            icon.name: "view-refresh"
                            text: view.renewing[card.modelData.dir] ? I18n.tr("Renewing…") : I18n.tr("Renew session")
                            enabled: !view.renewing[card.modelData.dir]
                            onClicked: view.renewRequested(card.modelData.dir)
                        }
                        PC3.Label {
                            Layout.fillWidth: true
                            wrapMode: Text.WordWrap
                            font: Kirigami.Theme.smallFont
                            visible: !!view.renewFailed[card.modelData.dir]
                            text: I18n.tr("Not renewed. Open Claude for this account in a terminal.")
                        }
                    }

                    Repeater {
                        model: {
                            var info = card.info
                            if (!info) return []
                            var rows = []
                            if (info.session) rows.push({ name: I18n.tr("Session (5h)"), win: info.session })
                            if (info.weekly) rows.push({ name: I18n.tr("Week"), win: info.weekly })
                            var limits = info.limits || []
                            for (var i = 0; i < limits.length; i++)
                                rows.push({ name: I18n.tr("Week · %1", limits[i].label), win: limits[i] })
                            return rows
                        }

                        ColumnLayout {
                            id: row
                            required property var modelData
                            Layout.fillWidth: true
                            spacing: 2
                            opacity: card.stale ? 0.55 : 1

                            RowLayout {
                                Layout.fillWidth: true
                                PC3.Label { text: row.modelData.name; Layout.fillWidth: true }
                                PC3.Label {
                                    text: Format.percentText(row.modelData.win)
                                    font.bold: true
                                    color: Format.percentColor(row.modelData.win,
                                        Kirigami.Theme.textColor, Kirigami.Theme.backgroundColor)
                                }
                            }
                            UsageBar {
                                value: Format.fraction(row.modelData.win)
                                Layout.fillWidth: true
                            }
                            PC3.Label {
                                visible: text !== ""
                                text: Format.resetText(row.modelData.win, view.now)
                                font: Kirigami.Theme.smallFont
                                opacity: 0.6
                            }
                        }
                    }

                    PC3.Label {
                        readonly property var credits: card.info ? card.info.credits : null
                        visible: !!credits
                        text: {
                            if (!credits) return ""
                            var used = Format.money(credits.used, credits.currency)
                            return I18n.tr("Extra credits: %1", credits.limit
                                ? I18n.tr("%1 of %2", used, Format.money(credits.limit, credits.currency))
                                : used)
                        }
                    }
                }
            }
        }
    }

    RowLayout {
        id: footer
        anchors {
            left: parent.left
            right: parent.right
            bottom: parent.bottom
            margins: Kirigami.Units.largeSpacing
        }

        PC3.Button {
            icon.name: "configure"
            text: I18n.tr("Configure accounts")
            onClicked: view.configureRequested()
        }
        Item { Layout.fillWidth: true }
        PC3.Button {
            visible: view.accounts.length > 0
            icon.name: "view-refresh"
            text: view.busy ? I18n.tr("Refreshing…") : I18n.tr("Refresh now")
            enabled: !view.busy
            onClicked: view.refreshRequested()
        }
    }
}
