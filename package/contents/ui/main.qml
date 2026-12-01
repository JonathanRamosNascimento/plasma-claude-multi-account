import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.plasma5support as P5Support
import "format.js" as Format
import "i18n.js" as I18n

PlasmoidItem {
    id: root

    property var results: [] // saída do script, na ordem das contas
    property real now: Date.now() / 1000
    property var renewing: ({})
    property var renewFailed: ({})
    property bool busy: false

    readonly property var configured: Format.parseAccounts(Plasmoid.configuration.accounts)

    readonly property var accounts: configured.map((a, i) => ({
        label: a.label, short: a.short, dir: a.dir, data: results[i] || null
    }))

    readonly property string script: Qt.resolvedUrl("../scripts/claude_usage.py").toString().replace("file://", "")

    toolTipMainText: I18n.tr("Claude usage")
    toolTipSubText: accounts.map(a => I18n.tr("%1: 5h %2, week %3", a.label,
            Format.percentText(a.data && a.data.session), Format.percentText(a.data && a.data.weekly))
        + (a.data && a.data.status !== "ok" ? " (" + Format.statusText(a.data, now) + ")" : "")).join("\n")

    function quote(s) {
        return "'" + String(s).replace(/'/g, "'\\''") + "'"
    }

    readonly property string statusCommand: configured.length === 0 ? ""
        : "python3 " + quote(script) + " status --min-interval "
          + Plasmoid.configuration.refreshMinutes * 60
          + configured.map(a => " --dir " + quote(a.dir)).join("")

    function refresh(force) {
        if (!statusCommand) {
            busy = false
            return
        }
        var command = statusCommand
        if (force) {
            busy = true
            command += " --force"
        }
        poller.connectSource(command)
    }

    function renew(dir) {
        renewing = Object.assign({}, renewing, { [dir]: true })
        renewFailed = Object.assign({}, renewFailed, { [dir]: false })
        renewer.connectSource("python3 " + quote(script) + " renew --dir " + quote(dir) + " # " + dir)
    }

    onConfiguredChanged: {
        results = []
        Qt.callLater(refresh, false)
    }

    P5Support.DataSource {
        id: poller
        engine: "executable"
        onNewData: (source, data) => {
            disconnectSource(source)
            root.busy = false
            root.now = Date.now() / 1000
            // Resposta de antes de uma mudança nas contas: a ordem não bate mais.
            if (source !== root.statusCommand && source !== root.statusCommand + " --force") return
            try {
                root.results = JSON.parse(data.stdout).accounts
            } catch (e) {
                console.warn("claude-multi-account:", data.stderr || e)
                root.results = root.configured.map(() => ({ status: "error", detail: { code: "script" } }))
            }
        }
    }

    P5Support.DataSource {
        id: renewer
        engine: "executable"
        onNewData: (source, data) => {
            disconnectSource(source)
            var dir = source.substring(source.lastIndexOf(" # ") + 3)
            root.renewing = Object.assign({}, root.renewing, { [dir]: false })
            root.renewFailed = Object.assign({}, root.renewFailed, { [dir]: data["exit code"] !== 0 })
            root.refresh(true)
        }
    }

    // Roda a cada minuto, mas a API só é consultada no intervalo configurado.
    // Assim o widget percebe logo quando um token é renovado.
    Timer {
        interval: 60000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh(false)
    }

    onExpandedChanged: if (root.expanded) refresh(false)

    compactRepresentation: MouseArea {
        Layout.minimumWidth: compact.implicitWidth
        Layout.preferredWidth: compact.implicitWidth
        onClicked: root.expanded = !root.expanded

        CompactView {
            id: compact
            anchors.fill: parent
            accounts: root.accounts
        }
    }

    fullRepresentation: FullView {
        Layout.minimumWidth: implicitWidth
        Layout.preferredWidth: implicitWidth
        Layout.minimumHeight: implicitHeight
        Layout.preferredHeight: implicitHeight
        accounts: root.accounts
        now: root.now
        renewing: root.renewing
        renewFailed: root.renewFailed
        busy: root.busy
        onRefreshRequested: root.refresh(true)
        onRenewRequested: dir => root.renew(dir)
        onConfigureRequested: Plasmoid.internalAction("configure").trigger()
    }
}
