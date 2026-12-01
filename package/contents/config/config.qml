import org.kde.plasma.configuration
import "../ui/i18n.js" as I18n

ConfigModel {
    ConfigCategory {
        name: I18n.tr("Accounts")
        icon: "system-users"
        source: "configGeneral.qml"
    }
}
