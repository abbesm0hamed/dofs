import QtQuick

BarButton {
    required property BarContext bar
    palette: bar.palette
    height: bar.settings.height
    fontFamily: bar.settings.font
    fontSize: bar.settings.fontSize
    iconSize: bar.settings.iconSize
}
