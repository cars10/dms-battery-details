# Battery Details

A battery widget for the [DMS](https://duxlabs.dev) bar. Same icon as the builtin one, but the popout also shows charging power, power draw, capacity, health, power mode and a 24 hour graph.

![Popout while charging](screenshots/charging.png) ![Popout on battery with the graph open](screenshots/on-battery.png)

**Disclaimer:** this plugin, including this README, was written by AI (Claude) and only tested on one laptop.

## Install

```sh
git clone https://github.com/cars10/dms-battery-details.git
mkdir -p ~/.config/dms/plugins
ln -s "$PWD/dms-battery-details/batteryDetails" ~/.config/dms/plugins/batteryDetails
dms ipc call plugin-scan rescan batteryDetails
dms ipc call plugins enable batteryDetails
```

Then add it to your bar in the DMS settings. Hide the builtin battery widget instead of removing it, the plugin uses its display settings.

## Notes

- Power draw is only available on battery.
- Values come from UPower and update about every 30 seconds.
- The charge limit is only a marker, the plugin does not enforce it.
- Tested with DMS 2.2.1. It uses DMS internals, so updates may break it.

## License

[MIT](LICENSE)
