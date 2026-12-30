import QtQuick
import qs.Modules.Plugins

// Keys, values and defaults are the builtin battery widget's, which reads them as they are.
PluginSettings {
    pluginId: "batteryDetails"

    SelectionSetting {
        settingKey: "batteryStyle"
        label: "Battery style"
        options: [
            {
                label: "Icon",
                value: "icon"
            },
            {
                label: "Solid",
                value: "solid"
            },
            {
                label: "Circle",
                value: "circle"
            },
            {
                label: "Duo",
                value: "duo"
            }
        ]
        defaultValue: "solid"
    }

    SelectionSetting {
        settingKey: "batteryDirection"
        label: "Direction"
        options: [
            {
                label: "Horizontal",
                value: "horizontal"
            },
            {
                label: "Vertical",
                value: "vertical"
            }
        ]
        defaultValue: "horizontal"
    }

    ToggleSetting {
        settingKey: "showBatteryPercent"
        label: "Show percentage"
        defaultValue: true
    }

    ToggleSetting {
        settingKey: "showBatteryTime"
        label: "Show remaining time"
    }

    ToggleSetting {
        settingKey: "showBatteryPowerCharging"
        label: "Show charging power"
    }

    ToggleSetting {
        settingKey: "showBatteryPowerDischarging"
        label: "Show power draw"
    }

    ToggleSetting {
        settingKey: "scrollEnabled"
        label: "Scroll to change brightness"
        defaultValue: true
    }
}
