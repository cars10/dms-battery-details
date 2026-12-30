pragma ComponentBehavior: Bound

import QtQuick
import qs.Common
import qs.DCommon.Widgets
import qs.Modules.DBar.Widgets
import qs.Modules.Plugins
import qs.Services
import "data/BatteryHistory.js" as BatteryHistory

// Extends the builtin widget itself, so icon and percentage cannot drift from it.
Battery {
    id: root

    property string pluginId: ""
    property var pluginService: null
    property string widgetInstanceId: ""
    property var surfaceContext: null
    // PluginPopout reads this from its creator.
    property string layerNamespacePlugin: "battery-details"

    // Replaces the builtin "91% (5h 2m) -8.9W"; the icon already shows the direction, so the sign goes.
    readonly property string horizontalSideText: [
        sidePercentShown ? `${BatteryService.displayBatteryLevelText}%` : "",
        showTime ? batteryTimeText : "",
        batteryPowerText.replace(/^[+-]/, "").replace("W", " W")
    ].filter(part => part).join(" · ")

    // The builtin "level" mode turns yellow at twice the low threshold; stay green until the threshold itself.
    // shortcut: icon style only, the other styles color themselves in BatteryMeter; extend when it offers a color hook
    function entryColor(item, neutral) {
        const system = item.kind === "system";
        const percentage = system ? BatteryService.batteryLevel : item.percentage;
        if (colorMode === "level" && percentage > SettingsData.batteryLowThreshold)
            return Theme.success;
        return BatteryService.colorFor(colorMode, percentage, item.charging, neutral, system && BatteryService.isPluggedIn, Theme.widgetActiveIconColor);
    }

    // The builtin widget reads its display options from widgetData; hand it this plugin's settings instead of the bar entry.
    function syncOptions() {
        widgetData = SettingsData.getPluginSettingsForPlugin(pluginId);
    }

    function openPopout(request) {
        if (surfaceContext?.positionPopout(popout, root, section))
            request(popout, undefined, widgetInstanceId || pluginId);
    }

    function triggerPopout() {
        openPopout(PopoutManager.requestPopout);
    }

    function triggerHoverPopout() {
        openPopout(PopoutManager.requestHoverPopout);
    }

    onPluginIdChanged: syncOptions()
    // Only bar entries carry an id, so this catches the host assigning one and not our own assignment.
    onWidgetDataChanged: {
        if (widgetData?.id !== undefined)
            syncOptions();
    }

    Connections {
        target: root.pluginService

        function onPluginDataChanged(changedPluginId) {
            if (changedPluginId === root.pluginId)
                root.syncOptions();
        }
    }

    popoutTarget: popout
    batteryPopupVisible: popout.shouldBeVisible
    onToggleBatteryPopup: triggerPopout()

    PluginPopout {
        id: popout

        pluginId: root.pluginId
        contentWidth: Theme.iconButtonSize * 8

        pluginContent: BatteryPanel {
            active: popout.shouldBeVisible
        }
    }

    component BatteryPanel: Column {
        id: panel

        property bool active: false

        readonly property bool charging: BatteryService.isCharging
        readonly property bool pluggedIn: BatteryService.isPluggedIn
        // False on desktops and without UPower; only the status and power mode are shown then.
        readonly property bool hasBattery: BatteryService.batteryAvailable
        readonly property real watts: Math.abs(BatteryService.signedChangeRate)
        readonly property color accent: BatteryService.colorFor("primary", BatteryService.batteryLevel, charging, Theme.surfaceText, pluggedIn)
        // Compares energy like BatteryService's time estimate does, so both switch from the limit to full together.
        readonly property real chargeLimit: {
            const limit = SettingsData.batteryChargeLimit;
            return !SettingsData.batteryScaleToChargeLimit && BatteryService.batteryEnergy < BatteryService.batteryCapacity * limit / 100 ? limit : 100;
        }
        readonly property string status: {
            if (!hasBattery)
                return "No battery";
            if (pluggedIn && !charging)
                return "Plugged in, not charging";
            const time = BatteryService.formatTimeRemaining();
            if (time === "Unknown")
                return BatteryService.batteryStatus;
            if (charging)
                return `${time} to ${chargeLimit < 100 ? chargeLimit + "%" : "full"}`;
            return `${time} left · until ${BatteryService.formatEstimatedTime()}`;
        }

        readonly property int historySpan: 24 * 3600
        readonly property int slotCount: 96
        property bool showHistory: false
        property var history: []
        property var wattHistory: []
        property real historyEnd: 0

        function refreshHistory() {
            const name = BatteryService.device?.nativePath;
            if (!name)
                return;
            // shortcut: plain names like BAT0 and the first battery only; look the path up via EnumerateDevices if either stops holding
            const path = "/org/freedesktop/UPower/devices/battery_" + name;
            DMSService.dbusCall("system", "org.freedesktop.UPower", path, "org.freedesktop.UPower.Device", "GetHistory", ["charge", historySpan, 288], response => {
                historyEnd = Date.now() / 1000;
                const now = [historyEnd, BatteryService.batteryLevel, pluggedIn ? 1 : 2];
                history = BatteryHistory.slots([...(response.result?.values?.[0] ?? []), now], historyEnd, historySpan, slotCount);
            });
            DMSService.dbusCall("system", "org.freedesktop.UPower", path, "org.freedesktop.UPower.Device", "GetHistory", ["rate", historySpan, 1000], response => {
                wattHistory = BatteryHistory.averageWatts(response.result?.values?.[0], Date.now() / 1000, historySpan, slotCount);
            });
        }

        // One line per power source; each run includes the next run's first point so the line stays connected.
        function levels(onAc) {
            return history.map((slot, i) => slot && (slot.pluggedIn === onAc || history[i - 1]?.pluggedIn === onAc) ? slot.percent : null);
        }

        function clock(seconds) {
            return new Date(seconds * 1000).toLocaleTimeString(Qt.locale(), SettingsData.use24HourClock ? "HH:mm" : "h:mm ap");
        }

        spacing: Theme.spacingM
        onActiveChanged: {
            if (active)
                showHistory = false;
        }

        // Only while the graph is on screen; everything else follows UPower's own updates.
        Timer {
            interval: 60000
            repeat: true
            triggeredOnStart: true
            running: panel.active && panel.showHistory
            onTriggered: panel.refreshHistory()
        }

        Column {
            width: parent.width
            spacing: Theme.spacingS

            Item {
                width: parent.width
                height: level.height

                StyledText {
                    id: level
                    text: BatteryService.hasBatteryReading ? BatteryService.displayBatteryLevelText + "%" : "–"
                    font.pixelSize: Theme.fontSizeXLarge
                    font.weight: Theme.fontWeightMedium
                    color: panel.accent
                }

                StyledText {
                    anchors.right: parent.right
                    anchors.baseline: level.baseline
                    text: panel.status
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.surfaceVariantText
                }
            }

            // Charged, room up to the charge limit, and a hollow part above the limit.
            Item {
                id: bar

                readonly property real percent: BatteryService.displayBatteryLevel
                readonly property bool limited: panel.chargeLimit < 100
                readonly property var parts: [
                    {
                        from: 0,
                        to: percent,
                        fill: panel.accent,
                        tip: `Charged: ${BatteryService.batteryEnergy.toFixed(1)} Wh`
                    },
                    {
                        from: percent,
                        to: panel.chargeLimit,
                        fill: Theme.secondaryContainer,
                        tip: `${Math.round(panel.chargeLimit - percent)}% left until ${limited ? "your charge limit" : "full"}`
                    },
                    {
                        from: panel.chargeLimit,
                        to: 100,
                        fill: "transparent",
                        tip: `Above your ${panel.chargeLimit}% charge limit`
                    }
                ].filter(part => part.to > part.from)

                visible: panel.hasBattery
                width: parent.width
                height: 8 + (limited ? limitLabel.height + Theme.spacingXXS : 0)

                Repeater {
                    model: bar.parts

                    Rectangle {
                        id: part

                        required property var modelData
                        required property int index

                        x: modelData.from / 100 * bar.width + (index > 0 ? 1.5 : 0)
                        width: Math.max(height, modelData.to / 100 * bar.width - x - (index < bar.parts.length - 1 ? 1.5 : 0))
                        height: 8
                        radius: height / 2
                        color: modelData.fill
                        border.width: modelData.from >= panel.chargeLimit ? 1 : 0
                        border.color: Theme.withAlpha(Theme.surfaceVariantText, 0.5)

                        MouseArea {
                            id: partHover
                            anchors.fill: parent
                            anchors.topMargin: -Theme.spacingXS
                            anchors.bottomMargin: -Theme.spacingXS
                            hoverEnabled: true
                            acceptedButtons: Qt.NoButton
                        }

                        DTooltipHost {
                            target: part
                            hoverArea: partHover
                            text: part.modelData.tip
                        }
                    }
                }

                AxisLabel {
                    id: limitLabel
                    visible: bar.limited
                    x: Math.min(bar.width - width, panel.chargeLimit / 100 * bar.width - width / 2)
                    anchors.bottom: parent.bottom
                    text: `Limit ${panel.chargeLimit}%`
                }
            }
        }

        Column {
            width: parent.width

            InfoRow {
                visible: panel.hasBattery && (!panel.pluggedIn || panel.charging)
                label: panel.charging ? "Charging power" : "Power draw"
                // UPower reports 0 W for about 10 s after every plug or unplug.
                value: panel.watts > 0 ? panel.watts.toFixed(1) + " W" : "– W"
            }

            InfoRow {
                visible: panel.hasBattery
                label: "Capacity"
                value: `${BatteryService.batteryEnergy.toFixed(1)} / ${BatteryService.batteryCapacity.toFixed(1)} Wh`
            }

            InfoRow {
                visible: panel.hasBattery
                label: "Health"
                value: BatteryService.batteryHealth
                valueColor: parseInt(BatteryService.batteryHealth) < 80 ? Theme.error : Theme.surfaceText
            }

            InfoRow {
                id: powerMode

                visible: PowerProfileWatcher.available
                label: "Power mode"

                Row {
                    anchors.right: parent.right
                    anchors.rightMargin: -Theme.spacingXS
                    anchors.verticalCenter: parent.verticalCenter

                    Repeater {
                        model: PowerProfileWatcher.availableProfiles

                        DActionButton {
                            required property var modelData
                            readonly property bool current: modelData === PowerProfileWatcher.currentProfile

                            buttonSize: powerMode.height - 4
                            iconSize: Theme.iconSizeSmall
                            iconName: Theme.getPowerProfileIcon(modelData)
                            iconColor: current ? Theme.primary : Theme.surfaceVariantText
                            backgroundColor: current ? Theme.withAlpha(Theme.primary, 0.16) : "transparent"
                            tooltipText: Theme.getPowerProfileLabel(modelData)
                            checkable: true
                            checked: current
                            Accessible.role: Accessible.RadioButton
                            onClicked: {
                                if (!PowerProfileWatcher.applyProfile(modelData))
                                    ToastService.showError("Failed to set power mode");
                            }
                        }
                    }
                }
            }

            StyledButton {
                id: historyRow

                visible: panel.hasBattery
                width: parent.width
                height: powerMode.height
                checkable: true
                checked: panel.showHistory
                Accessible.name: "Last 24 hours"
                onClicked: panel.showHistory = !panel.showHistory

                FocusRing {
                    visible: historyRow.visualFocus
                }

                StyledText {
                    anchors.verticalCenter: parent.verticalCenter
                    // The hovered point's details take the whole row.
                    visible: graph.hovered < 0
                    text: "Last 24 hours"
                    font.pixelSize: Theme.fontSizeSmall
                    color: historyRow.hovered ? Theme.surfaceText : Theme.surfaceVariantText
                }

                StyledText {
                    anchors.right: chevron.left
                    anchors.rightMargin: Theme.spacingXS
                    anchors.verticalCenter: parent.verticalCenter
                    visible: graph.hovered >= 0
                    text: {
                        const value = panel.history[graph.hovered] ?? null;
                        const time = panel.clock(panel.historyEnd - panel.historySpan * (1 - graph.hovered / (panel.slotCount - 1)));
                        if (value === null)
                            return `${time} · no data`;
                        const watts = panel.wattHistory[graph.hovered] ?? null;
                        const power = watts === null ? "" : ` · ${watts.toFixed(1)} W ${value.pluggedIn ? "charging" : "draw"}`;
                        return `${time} · ${Math.round(value.percent)}%${power}`;
                    }
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.surfaceText
                }

                DIcon {
                    id: chevron
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    name: "expand_more"
                    size: Theme.iconSizeSmall
                    rotation: panel.showHistory ? 180 : 0
                    color: historyRow.hovered ? Theme.surfaceText : Theme.surfaceVariantText
                }
            }

            Column {
                width: parent.width
                visible: panel.hasBattery && panel.showHistory
                topPadding: Theme.spacingS
                spacing: Theme.spacingXS

                Item {
                    id: graph

                    readonly property int hovered: hover.containsMouse ? Math.max(0, Math.min(panel.slotCount - 1, Math.round(hover.mouseX / plot.width * (panel.slotCount - 1)))) : -1
                    // The marked point: the hovered one, otherwise now.
                    readonly property int marked: hovered >= 0 ? hovered : panel.slotCount - 1
                    readonly property var markedSlot: panel.history[marked] ?? null

                    width: parent.width
                    height: 72
                    Accessible.role: Accessible.Chart
                    Accessible.name: "Battery level over the last 24 hours"

                    Repeater {
                        model: [100, 50, 0]

                        Item {
                            id: guide

                            required property int modelData

                            y: (1 - modelData / 100) * graph.height
                            width: graph.width

                            Rectangle {
                                width: plot.width
                                height: 1
                                color: Theme.withAlpha(Theme.surfaceText, 0.07)
                            }

                            AxisLabel {
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                text: guide.modelData + "%"
                            }
                        }
                    }

                    Item {
                        id: plot

                        width: parent.width - Theme.spacingXL - Theme.spacingM
                        height: parent.height

                        Repeater {
                            model: [true, false]

                            DSparkline {
                                required property bool modelData

                                anchors.fill: parent
                                values: panel.levels(modelData)
                                maximum: 100
                                insetTop: 0
                                insetBottom: 0
                                lineColor: modelData ? Theme.success : Theme.primary
                            }
                        }

                        Rectangle {
                            visible: graph.hovered >= 0
                            x: graph.marked / (panel.slotCount - 1) * plot.width
                            width: 1
                            height: parent.height
                            color: Theme.withAlpha(Theme.surfaceText, 0.3)
                        }

                        Rectangle {
                            visible: graph.markedSlot !== null
                            x: graph.marked / (panel.slotCount - 1) * plot.width - width / 2
                            y: (1 - (graph.markedSlot?.percent ?? 0) / 100) * plot.height - height / 2
                            width: 8
                            height: 8
                            radius: 4
                            color: graph.markedSlot?.pluggedIn ? Theme.success : Theme.primary
                        }

                        MouseArea {
                            id: hover
                            anchors.fill: parent
                            hoverEnabled: true
                            acceptedButtons: Qt.NoButton
                        }
                    }
                }

                Item {
                    width: plot.width
                    height: startLabel.height

                    AxisLabel {
                        id: startLabel
                        text: "24 h ago"
                    }

                    AxisLabel {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "12 h"
                    }

                    AxisLabel {
                        anchors.right: parent.right
                        text: "Now"
                    }
                }
            }
        }
    }

    // Label on the left, value or control on the right.
    component InfoRow: Item {
        id: row

        property string label: ""
        property string value: ""
        property color valueColor: Theme.surfaceText

        width: parent.width
        height: 28

        StyledText {
            anchors.verticalCenter: parent.verticalCenter
            text: row.label
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.surfaceVariantText
        }

        StyledText {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            text: row.value
            font.pixelSize: Theme.fontSizeSmall
            font.weight: Theme.fontWeightMedium
            color: row.valueColor
        }
    }

    component AxisLabel: StyledText {
        font.pixelSize: Math.round(Theme.fontSizeSmall * 0.85)
        color: Theme.withAlpha(Theme.surfaceVariantText, 0.7)
    }
}
