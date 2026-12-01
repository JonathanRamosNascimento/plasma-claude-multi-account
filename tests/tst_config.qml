// QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input tests/tst_config.qml
import QtQuick
import QtTest
import "../package/contents/ui/format.js" as Format

TestCase {
    id: testCase
    name: "ConfigAccounts"
    when: windowShown
    visible: true
    width: 600
    height: 900

    readonly property string two: JSON.stringify([
        { label: "Work", short: "WRK", dir: "~/.claude" },
        { label: "Personal", short: "PER", dir: "~/.claude-personal" }])

    function make(accounts) {
        var component = Qt.createComponent("../package/contents/ui/configGeneral.qml")
        compare(component.status, Component.Ready, component.errorString())
        var page = createTemporaryObject(component, testCase,
            { cfg_accounts: accounts, width: 600, height: 900 })
        verify(page)
        waitForRendering(page)
        return page
    }

    function saved(page) {
        return JSON.parse(page.cfg_accounts)
    }

    function field(page, index, name) {
        return findChild(findChild(page, "account" + index), name)
    }

    function test_loading_does_not_mark_changes() {
        var page = make(two)
        compare(page.model.count, 2)
        compare(page.cfg_accounts, two)
        compare(field(page, 1, "dirField").text, "~/.claude-personal")
    }

    function test_add_type_and_remove() {
        var page = make(two)
        page.addAccount()
        compare(saved(page).length, 3)

        tryVerify(() => field(page, 2, "dirField") !== null)
        var input = field(page, 2, "dirField")
        input.forceActiveFocus()
        keyClick("~")
        keyClick("/")
        keyClick("x")
        compare(saved(page)[2].dir, "~/x")

        page.removeAccount(0)
        compare(saved(page).map(a => a.dir), ["~/.claude-personal", "~/x"])
        page.removeAccount(1)
        page.removeAccount(0)
        compare(page.cfg_accounts, "[]")
    }

    function test_reorder_moves_what_is_on_screen() {
        var page = make(two)
        page.moveAccount(1, -1)
        compare(saved(page).map(a => a.label), ["Personal", "Work"])
        waitForRendering(page)
        compare(field(page, 0, "labelField").text, "Personal")
        tryVerify(() => findChild(page, "account0").y < findChild(page, "account1").y)
        page.moveAccount(0, -1) // já é a primeira: nada muda
        compare(saved(page)[0].label, "Personal")
    }

    function test_folder_chosen_after_typing_still_shows() {
        var page = make(two)
        var input = field(page, 0, "dirField")
        input.forceActiveFocus()
        keyClick("z")
        page.setField(0, "dir", "~/chosen")
        compare(input.text, "~/chosen")
    }

    function test_external_reset_reloads() {
        var page = make(two)
        page.addAccount()
        page.cfg_accounts = two
        compare(page.model.count, 2)
    }

    function test_usage_color_goes_from_green_to_red() {
        fuzzyCompare(Format.usageHue(0) * 360, 130, 0.01)
        fuzzyCompare(Format.usageHue(0.5) * 360, 130, 0.01)
        fuzzyCompare(Format.usageHue(0.7) * 360, 52, 0.01)
        fuzzyCompare(Format.usageHue(0.85) * 360, 28, 0.01)
        compare(Format.usageHue(0.95), 0)
        compare(Format.usageHue(1), 0)
        for (var i = 1; i <= 100; i++)
            verify(Format.usageHue(i / 100) <= Format.usageHue((i - 1) / 100), "em " + i + "%")
    }

    function test_parse_accounts() {
        compare(Format.parseAccounts("lixo"), [])
        compare(Format.parseAccounts("{}"), [])
        compare(Format.parseAccounts('[{"dir":"  "}]'), [])
        compare(Format.parseAccounts('[{"dir":"~/.claude"},{"dir":"~/.claude-work/"}]'), [
            { label: "claude", short: "CLA", dir: "~/.claude" },
            { label: "work", short: "WOR", dir: "~/.claude-work/" }])
    }
}
