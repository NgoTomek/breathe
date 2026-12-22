using Toybox.Sensor;
using Toybox.System;
using Toybox.Math;
using Toybox.Lang;

//
// HeartMonitor — the single, audited gateway to all heart data.
//
// No view reads the sensor directly; everything flows through here. It:
//   * streams live HR (Sensor.enableSensorEvents)
//   * attempts beat-to-beat R-R intervals (registerSensorDataListener) for
//     true HRV, and detects whether those intervals are *real* (a chest
//     strap) or HR-derived/flat (the wrist optical sensor)
//   * computes RMSSD (HRV) when intervals are real, and an honest
//     HR-trend "calm score" otherwise
//

// Connect IQ callbacks must be bound INSTANCE methods — a `module` has no
// instance for method() to bind to — so this tiny class is the callback
// target and simply forwards into the HeartMonitor module.
class SensorBridge {
    function initialize() {}
    function onHeartRate(info as Sensor.Info) as Void {
        HeartMonitor.handleHeartRate(info);
    }
    function onSensorData(data as Sensor.SensorData) as Void {
        HeartMonitor.handleSensorData(data);
    }
}

module HeartMonitor {

    // Live + session-window stats
    var currentHr = null;
    var startHr = null;
    var minHr = null;
    var maxHr = null;
    var hrSum = 0;
    var hrCount = 0;

    // R-R interval analysis
    var rr = [];            // recent intervals, ms (bounded)
    var rrReal = false;     // true => genuine beat-to-beat variation (strap)
    var rmssd = 0.0;        // HRV metric, ms
    var rrSupported = false;
    var sensorOk = false;   // false => Sensor permission denied/unavailable

    var accesses = 0;       // audited count of sensor reads
    var bridge = null;      // SensorBridge instance (callback target)

    const RR_MAX = 64;
    const REAL_SD_THRESHOLD = 8.0;  // ms; below this the "intervals" are flat (optical)

    // Full reset (new session).
    function reset() {
        currentHr = null;
        startHr = null;
        resetWindow();
        rr = [];
        rrReal = false;
        rmssd = 0.0;
    }

    // Reset only the HR min/max/avg window (used between calibration paces).
    function resetWindow() {
        minHr = null;
        maxHr = null;
        startHr = null;
        hrSum = 0;
        hrCount = 0;
    }

    function start() {
        reset();
        var b = new SensorBridge();
        bridge = b;
        // These two require the Sensor permission; if it's denied they throw,
        // so guard them — the breathing session must still run (just no HR).
        sensorOk = true;
        try {
            Sensor.setEnabledSensors([Sensor.SENSOR_HEARTRATE, Sensor.SENSOR_ONBOARD_HEARTRATE]);
            Sensor.enableSensorEvents(b.method(:onHeartRate));
        } catch (ex) {
            sensorOk = false;
        }
        try {
            Sensor.registerSensorDataListener(
                b.method(:onSensorData),
                { :period => 1, :heartBeatIntervals => { :enabled => true } });
            rrSupported = true;
        } catch (ex) {
            // Device does not support live R-R; we fall back to HR-only.
            rrSupported = false;
        }
    }

    function stop() {
        Sensor.enableSensorEvents(null);
        try {
            Sensor.unregisterSensorDataListener();
        } catch (ex) {
        }
    }

    // Live HR handler (~1 Hz), invoked via SensorBridge.
    function handleHeartRate(info) {
        accesses += 1;
        if (info != null && info.heartRate != null) {
            var hr = info.heartRate;
            currentHr = hr;
            if (startHr == null) { startHr = hr; }
            if (minHr == null || hr < minHr) { minHr = hr; }
            if (maxHr == null || hr > maxHr) { maxHr = hr; }
            hrSum += hr;
            hrCount += 1;
        }
    }

    // High-frequency R-R interval handler, invoked via SensorBridge.
    function handleSensorData(data) {
        if (data == null || data.heartRateData == null) { return; }
        var intervals = data.heartRateData.heartBeatIntervals;
        if (intervals == null) { return; }
        for (var i = 0; i < intervals.size(); i += 1) {
            var v = intervals[i];
            if (v != null && v > 0) {
                rr.add(v);
            }
        }
        if (rr.size() > RR_MAX) {
            rr = rr.slice(rr.size() - RR_MAX, null);
        }
        recompute();
    }

    function recompute() {
        if (rr.size() < 5) { return; }

        // RMSSD = root-mean-square of successive interval differences (HRV).
        var sumSq = 0.0;
        for (var i = 1; i < rr.size(); i += 1) {
            var d = (rr[i] - rr[i - 1]).toFloat();
            sumSq += d * d;
        }
        rmssd = Math.sqrt(sumSq / (rr.size() - 1));

        // Are the intervals genuinely varying, or flat (optical-derived)?
        var mean = 0.0;
        for (var i = 0; i < rr.size(); i += 1) { mean += rr[i]; }
        mean = mean / rr.size();
        var varSum = 0.0;
        for (var i = 0; i < rr.size(); i += 1) {
            var d = rr[i] - mean;
            varSum += d * d;
        }
        var sd = Math.sqrt(varSum / rr.size());
        rrReal = (sd > REAL_SD_THRESHOLD);
    }

    // Peak-to-trough HR swing over the current window (drives calibration).
    function swing() {
        if (minHr == null || maxHr == null) { return 0; }
        return maxHr - minHr;
    }

    function avgHr() {
        if (hrCount == 0) { return null; }
        return ((hrSum.toFloat() / hrCount) + 0.5).toNumber();
    }

    // How far HR settled below where it started, in bpm (never negative).
    function drop() {
        if (startHr == null || minHr == null) { return 0; }
        var d = startHr - minHr;
        return d < 0 ? 0 : d;
    }

    // Honest 0..100 wrist proxy for relaxation, from how much HR settled.
    function calmScore() {
        var s = drop() * 10;
        if (s > 100) { s = 100; }
        return s;
    }
}
