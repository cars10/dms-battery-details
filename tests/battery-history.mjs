// Run: node tests/battery-history.mjs
import assert from "node:assert";
import { readFileSync } from "node:fs";

const source = readFileSync(new URL("../batteryDetails/data/BatteryHistory.js", import.meta.url), "utf8");
const { slots, averageWatts } = new Function(source + "; return { slots, averageWatts };")();

// Range 100..200 in 4 slots, newest first like UPower: too old and marker rows ignored, last reading wins, gaps hold.
const rows = [[200, 52, 1], [180, 0, 0], [140, 48, 2], [130, 49, 2], [90, 60, 2]];
assert.deepStrictEqual(slots(rows, 200, 100, 4), [null, { percent: 48, pluggedIn: false }, { percent: 48, pluggedIn: false }, { percent: 52, pluggedIn: true }]);
assert.deepStrictEqual(slots(undefined, 200, 100, 2), [null, null]);

// Same range: averaged per slot, gaps stay empty, old, marker and 0 W rows ignored.
assert.deepStrictEqual(averageWatts([[200, 40, 1], [180, 0, 0], [140, 8, 2], [135, 0, 2], [130, 10, 2], [90, 99, 2]], 200, 100, 4), [null, 9, null, 40]);
console.log("ok");
