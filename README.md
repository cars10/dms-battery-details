# Battery Details

A battery widget for the [DMS](https://duxlabs.dev) bar with charging power, power draw, capacity, health, power mode and a 24 hour graph.

![Popout while charging](screenshots/charging.png) ![Popout on battery with the graph open](screenshots/on-battery.png)

**Disclaimer:** this plugin, including this README, was written by AI (Claude). It was only tested on a Framework Laptop 13 Pro with an Intel Core Ultra X7 358H.

## Dependencies

- [DMS](https://duxlabs.dev) 2.2.1 or newer
- UPower
- power-profiles-daemon (optional, for the power mode switch)

## Install

```sh
git clone https://github.com/cars10/dms-battery-details.git
mkdir -p ~/.config/dms/plugins
ln -s "$PWD/dms-battery-details/batteryDetails" ~/.config/dms/plugins/batteryDetails
dms ipc call plugin-scan rescan batteryDetails
dms ipc call plugins enable batteryDetails
```

Then add it to your bar in the DMS settings. You can remove the builtin battery widget. Style, percentage, time and power in the bar can be changed in the plugin settings.

## Notes

- Power draw is only available on battery.
- Values come from UPower and update about every 30 seconds.
- The charge limit is only a marker, the plugin does not enforce it.
- It uses DMS internals, so DMS updates may break it.

## License

[MIT](LICENSE)
