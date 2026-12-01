import QtQuick
import org.kde.kirigami as Kirigami
import "format.js" as Format

Rectangle {
    id: bar

    property real value: 0 // de 0 a 1

    implicitHeight: 6
    radius: height / 2
    color: Qt.alpha(Kirigami.Theme.textColor, 0.18)

    Rectangle {
        width: bar.value > 0 ? Math.max(bar.height, bar.width * bar.value) : 0
        height: parent.height
        radius: parent.radius
        color: Qt.hsla(Format.usageHue(bar.value), 0.78, 0.48, 1)
    }
}
