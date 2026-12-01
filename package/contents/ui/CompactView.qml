import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "format.js" as Format
import "i18n.js" as I18n

// Uma linha por conta: sigla, sessão de 5h e semana. As contas que não cabem
// na altura do painel vão para colunas ao lado.
Item {
    id: view

    property var accounts: []

    readonly property int fontSize: Math.max(8, Math.min(12, Math.floor(height * 0.30)))

    readonly property int rows: Math.max(1, Math.min(accounts.length, Math.floor(height / 15)))

    implicitWidth: (accounts.length ? grid.implicitWidth : empty.implicitWidth)
        + Kirigami.Units.smallSpacing * 2

    // A coluna da sigla acompanha a mais larga, para as barras ficarem alinhadas.
    readonly property int tagWidth: Math.ceil(accounts.reduce(
        (width, a) => Math.max(width, tagMetrics.advanceWidth(a.short)), 0))

    FontMetrics {
        id: tagMetrics
        font.family: Kirigami.Theme.defaultFont.family
        font.pixelSize: view.fontSize
        font.bold: true
    }

    component Cell: Text {
        color: Kirigami.Theme.textColor
        font.family: Kirigami.Theme.defaultFont.family
        font.pixelSize: view.fontSize
        verticalAlignment: Text.AlignVCenter
    }

    TextMetrics {
        id: widest
        font.family: Kirigami.Theme.defaultFont.family
        font.pixelSize: view.fontSize
        text: "100%"
    }

    Cell {
        id: empty
        anchors.centerIn: parent
        visible: view.accounts.length === 0
        text: I18n.tr("Claude: set up")
    }

    Grid {
        id: grid
        anchors.centerIn: parent
        flow: Grid.TopToBottom
        rows: view.rows
        rowSpacing: 1
        columnSpacing: Kirigami.Units.largeSpacing * 2

        Repeater {
            model: view.accounts

            RowLayout {
                id: line
                required property var modelData
                readonly property var info: modelData.data
                readonly property bool stale: !!info && info.status !== "ok"

                spacing: Kirigami.Units.smallSpacing

                Cell {
                    text: line.modelData.short
                    font.bold: true
                    Layout.preferredWidth: view.tagWidth
                    Layout.rightMargin: Kirigami.Units.smallSpacing
                }

                Repeater {
                    model: [
                        { name: "5h", win: line.info ? line.info.session : null },
                        { name: "7d", win: line.info ? line.info.weekly : null }
                    ]

                    RowLayout {
                        id: metric
                        required property var modelData
                        spacing: 3
                        opacity: line.stale ? 0.45 : 1

                        Cell { text: metric.modelData.name; opacity: 0.7 }
                        UsageBar {
                            value: Format.fraction(metric.modelData.win)
                            implicitHeight: Math.max(4, Math.round(view.fontSize * 0.5))
                            Layout.preferredWidth: view.fontSize * 3.2
                        }
                        Cell {
                            text: Format.percentText(metric.modelData.win)
                            color: Format.percentColor(metric.modelData.win,
                                Kirigami.Theme.textColor, Kirigami.Theme.backgroundColor)
                            horizontalAlignment: Text.AlignRight
                            Layout.preferredWidth: Math.ceil(widest.advanceWidth)
                        }
                    }
                }

                // Ocupa lugar mesmo vazio, para as linhas ficarem alinhadas.
                Cell {
                    text: line.stale ? "⚠" : ""
                    color: Kirigami.Theme.neutralTextColor
                    Layout.preferredWidth: view.fontSize
                }
            }
        }
    }
}
