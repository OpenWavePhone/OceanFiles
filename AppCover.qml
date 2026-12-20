import QtQml
import OpenWave.Cover 1.0

ApplicationCover {
    id: cover

    required property var app
    required property var listing
    readonly property var backend: app.filesBackend
    property string folder: ""
    property var entries: []
    property int total: 0

    function update() {
        if (!backend || app.showingLocations)
            return
        folder = backend.breadcrumb.split(" > ").pop()
        total = listing.count
        entries = backend.peek(10)
    }

    window: app
    style: ApplicationCover.List
    headline: folder || qsTr("Locations")
    detail: !folder ? "" : total === 0 ? qsTr("Empty folder") : total === 1 ? qsTr("1 item") : qsTr("%1 items").arg(total)
    lines: folder ? entries : app.locations.map(location => location.title)
    onBackendChanged: Qt.callLater(cover.update)
    Component.onCompleted: update()

    Connections {
        target: cover.app
        function onShowingLocationsChanged() { Qt.callLater(cover.update) }
    }
    Connections {
        target: cover.listing
        function onCountChanged() { Qt.callLater(cover.update) }
    }
    Connections {
        target: cover.backend
        ignoreUnknownSignals: true
        function onViewChanged() { Qt.callLater(cover.update) }
        function onModelReset() { Qt.callLater(cover.update) }
        function onDataChanged() { Qt.callLater(cover.update) }
    }
}
