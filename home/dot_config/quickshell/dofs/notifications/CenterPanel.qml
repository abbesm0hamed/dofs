import QtQuick
import "../components"
import QtQuick.Controls
import QtQuick.Layouts
import "History.js" as History

Rectangle {
    id: root
    required property var service
    required property var palette
    required property bool opened
    signal closeRequested()
    objectName: "notificationCenterPanel"
    implicitWidth: 464
    radius: 0
    color: palette.background
    border.width: 1
    border.color: palette.border
    property bool clearConfirmation: false
    property string filter: "All"
    readonly property bool filtered: filter !== "All" || !!search.text.trim()
    readonly property int inset: service.settings.options.padding
    function resetSearch() {
        clearConfirmation = false;
        history.view.positionViewAtBeginning();
    }
    onFilterChanged: resetSearch()
    onOpenedChanged: if (opened) {
        filter = "All";
        search.text = "";
        resetSearch();
        Qt.callLater(() => search.forceActiveFocus());
    }
    readonly property var results: {
        var groups = {}, order = [];
        History.filtered(service.entries, search.text, false).forEach(e => {
            var day = History.day(e.timestamp);
            if (filter === "Today" && day !== "Today") return;
            if (filter === "Critical" && e.urgency !== 2) return;
            var section = day + " · " + e.appName;
            if (!groups[section]) { groups[section] = []; order.push(section); }
            groups[section].push(Object.assign({}, e, {section: section}));
        });
        return order.reduce((all, key) => all.concat(groups[key]), []);
    }
    // Preserve focused cards and reply drafts while incoming messages arrive.
    function syncHistory() {
        if (!historyModel) return;
        for (var i = 0; i < results.length; i++) {
            var entry = results[i], found = i;
            while (found < historyModel.count && historyModel.get(found).key !== entry.id) found++;
            if (found === historyModel.count) historyModel.insert(i, {key: entry.id, section: entry.section, record: entry});
            else {
                if (found !== i) historyModel.move(found, i, 1);
                var old = historyModel.get(i);
                if (old.section !== entry.section) historyModel.setProperty(i, "section", entry.section);
                if (Object.keys(entry).some(key => old.record[key] !== entry[key])) historyModel.setProperty(i, "record", entry);
            }
        }
        if (historyModel.count > results.length) historyModel.remove(results.length, historyModel.count - results.length);
    }
    onResultsChanged: syncHistory()
    Component.onCompleted: syncHistory()
    ListModel { id: historyModel; dynamicRoles: true }
    MouseArea { anchors.fill: parent }
    Keys.onEscapePressed: root.closeRequested()
    ColumnLayout {
        anchors.fill: parent
        anchors.topMargin: root.inset
        anchors.bottomMargin: root.inset
        spacing: 12
        PanelHeader {
            Layout.fillWidth: true
            Layout.leftMargin: root.inset
            Layout.rightMargin: root.inset
            palette: root.palette
            title: "Notifications"
            onCloseRequested: root.closeRequested()
        }
        Switch {
            id: dnd
            Layout.fillWidth: true
            Layout.leftMargin: root.inset
            Layout.rightMargin: root.inset
            padding: 0
            checked: root.service.dnd
            text: "Do not disturb"
            onClicked: root.service.toggleDnd()
            contentItem: Text {
                text: dnd.text
                font.family: "Inter"
                font.pixelSize: 14
                color: root.palette.text
                verticalAlignment: Text.AlignVCenter
            }
            indicator: Rectangle {
                implicitWidth: 34; implicitHeight: 20
                x: dnd.width - width
                y: (dnd.height - height) / 2
                color: dnd.checked ? root.palette.accent : root.palette.surface
                border.width: dnd.visualFocus ? 1 : 0
                border.color: root.palette.text
                Rectangle {
                    x: dnd.checked ? 17 : 3
                    y: 3; width: 14; height: 14
                    color: dnd.checked ? root.palette.background : root.palette.text
                }
            }
        }
        TextField {
            id: search
            Layout.fillWidth: true
            Layout.leftMargin: root.inset
            Layout.rightMargin: root.inset
            placeholderText: "Search apps and messages"
            onTextChanged: root.resetSearch()
            color: root.palette.text
            placeholderTextColor: root.palette.muted
            font.family: "Inter"
            font.pixelSize: 13
            selectByMouse: true
            padding: 10
            rightPadding: 40
            Accessible.name: "Search notification history"
            background: Rectangle {
                color: Qt.alpha(root.palette.surface, 0.5)
                border.color: search.activeFocus ? (root.palette.selectedBorder ?? root.palette.accent) : root.palette.border
            }
            ActionButton {
                anchors { right: parent.right; verticalCenter: parent.verticalCenter; rightMargin: 3 }
                visible: !!search.text
                palette: root.palette
                text: "×"
                Accessible.name: "Clear search"
                onClicked: { search.clear(); search.forceActiveFocus(); }
            }
            Keys.onEscapePressed: root.closeRequested()
            Keys.onDownPressed: history.view.forceActiveFocus()
        }
        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: root.inset
            Layout.rightMargin: root.inset
            spacing: 4
            Repeater {
                model: ["All", "Today", "Critical"]
                delegate: ActionButton {
                    required property string modelData
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    palette: root.palette
                    text: modelData
                    active: root.filter === modelData
                    Accessible.checkable: true
                    Accessible.checked: active
                    background: Rectangle {
                        color: parent.active || parent.hovered ? root.palette.surface : Qt.alpha(root.palette.surface, 0.35)
                        border.width: parent.visualFocus ? 1 : 0
                        border.color: root.palette.selectedBorder ?? root.palette.accent
                        Rectangle {
                            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                            height: 2
                            visible: root.filter === modelData
                            color: root.palette.accent
                        }
                    }
                    onClicked: root.filter = modelData
                }
            }
        }
        Text {
            Layout.fillWidth: true
            Layout.leftMargin: root.service.settings.options.padding
            Layout.rightMargin: root.service.settings.options.padding
            visible: !!text
            text: root.service.error
            textFormat: Text.PlainText
            color: root.palette.yellow
            font.family: "Inter"
            font.pixelSize: 11
            wrapMode: Text.Wrap
            Accessible.role: Accessible.AlertMessage
        }
        HistoryList {
            id: history
            objectName: "notificationCenterHistory"
            Layout.fillWidth: true
            Layout.fillHeight: true
            model: historyModel
            service: root.service
            palette: root.palette
            query: root.filtered ? (search.text.trim() || root.filter) : ""
            onClearSection: section => root.results.filter(e => e.section === section).forEach(e => root.service.remove(e.id))
        }
        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: root.inset
            Layout.rightMargin: root.inset
            Text {
                Layout.fillWidth: true
                text: root.filtered ? root.results.length + " of " + root.service.entries.length + " shown"
                    : root.service.entries.length + " saved · " + root.service.settings.options.retentionDays + "-day history"
                color: root.palette.muted
                font.family: "Inter"
                font.pixelSize: 12
                elide: Text.ElideRight
            }
            ActionButton {
                palette: root.palette
                text: root.filtered ? "Reset filters" : root.clearConfirmation ? "Confirm clear" : "Clear all"
                destructive: root.clearConfirmation
                enabled: root.filtered || root.service.entries.length > 0
                opacity: enabled ? 1 : 0.5
                onClicked: {
                    if (root.filtered) { search.clear(); root.filter = "All"; search.forceActiveFocus(); }
                    else if (root.clearConfirmation) { root.service.clear(); root.clearConfirmation = false; }
                    else { root.clearConfirmation = true; confirmationTimeout.restart(); }
                }
            }
        }
    }
    Timer { id: confirmationTimeout; interval: 3000; onTriggered: root.clearConfirmation = false }
}
