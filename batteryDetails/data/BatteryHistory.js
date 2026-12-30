// Battery level per time slot as { percent, pluggedIn }, null before the first reading.
// UPower only records changes, so a slot without a reading keeps the previous level.
// rows: UPower GetHistory("charge") entries [time, percent, state]; state 0 is a restart marker, 2 discharging.
function slots(rows, end, span, count) {
    const result = new Array(count).fill(null);
    const readings = (rows || []).filter(([time, , state]) => state !== 0 && time > end - span && time <= end);
    readings.sort((a, b) => a[0] - b[0]);
    for (const [time, percent, state] of readings) {
        const slot = Math.min(count - 1, Math.floor((time - (end - span)) / span * count));
        result[slot] = { percent: percent, pluggedIn: state !== 2 };
    }
    for (let i = 1; i < count; i++)
        result[i] = result[i] ?? result[i - 1];
    return result;
}

// Average watts per time slot, null where nothing was measured (asleep, off or idle on AC).
// rows: UPower GetHistory("rate") entries [time, watts, state].
function averageWatts(rows, end, span, count) {
    const sums = new Array(count).fill(0);
    const seen = new Array(count).fill(0);
    for (const [time, watts, state] of rows || []) {
        // UPower logs 0 W right after every plug or unplug; that is not a measurement.
        if (!(watts > 0) || (state !== 1 && state !== 2) || time <= end - span || time > end)
            continue;
        const slot = Math.min(count - 1, Math.floor((time - (end - span)) / span * count));
        sums[slot] += watts;
        seen[slot]++;
    }
    return sums.map((sum, i) => seen[i] ? sum / seen[i] : null);
}
