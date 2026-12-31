import "../layers"

Layer {
    required property BarContext bar
    readonly property bool enabled: bar.enabled(key)
}
