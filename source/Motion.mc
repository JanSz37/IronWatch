import Toybox.Application;
import Toybox.Lang;
import Toybox.Sensor;
import Toybox.System;
import Toybox.WatchUi;

//! Connects the accelerometer to the running set and writes the log.
class Motion {
    //! True while the accelerometer is delivering data for a set.
    var running as Boolean = false;
    var diagnostics as Boolean = false;
    private var _workout as Workout;
    private var _detector as RepDetector = new RepDetector();

    function initialize(workout as Workout) {
        _workout = workout;
        diagnostics = Application.Storage.getValue("diag") as Boolean? == true;
    }

    function toggleDiagnostics() as Void {
        diagnostics = !diagnostics;
        Store.put("diag", diagnostics);
    }

    //! Call after every action. Starts and stops the sensor together with the set.
    function sync() as Void {
        writeLog();
        var isLive = _workout.mode() == LIVE;
        if (isLive && !running) {
            if (_workout.canDetect()) { start(); }
            // A new set without a reading must not log the movement of the previous one.
            else if ((_workout.active.draft as WorkSet).hand != LEFT) { _detector = new RepDetector(); }
        }
        if (!isLive && running) { stop(); }
    }

    function writeLog() as Void {
        var lines = _workout.journal;
        for (var i = 0; i < lines.size(); i++) {
            var isSet = lines[i].find("SET;") == 0;
            System.println(lines[i] + (isSet && diagnostics ? ";" + cycles() : ""));
        }
        _workout.journal = [] as Array<String>;
    }

    private function start() as Void {
        _detector = new RepDetector();
        try {
            Sensor.registerSensorDataListener(method(:onData), {
                :period => 1, :accelerometer => { :enabled => true, :sampleRate => RepDetector.RATE }
            });
            running = true;
        } catch (e) {
            running = false; // the set continues without a reading
        }
    }

    function stop() as Void {
        if (!running) { return; }
        Sensor.unregisterSensorDataListener();
        running = false;
    }

    function onData(data as Sensor.SensorData) as Void {
        var a = data.accelerometerData;
        if (a == null || !running) { return; }
        feed(a.x, a.y, a.z);
        WatchUi.requestUpdate();
    }

    function feed(x as Array<Number>, y as Array<Number>, z as Array<Number>) as Void {
        _detector.feed(x, y, z);
        var count = _detector.count();
        if (count > 0) { _workout.setDetected(count); }
    }

    //! Last movement strength for the diagnostic line, in mG.
    function strength() as Number {
        var peaks = _detector.halfCycles()[1];
        return peaks.size() == 0 ? 0 : peaks[peaks.size() - 1].toNumber();
    }

    //! Start sample and peak in mG of every counted half cycle, for tuning the detector.
    function cycles() as String {
        var found = _detector.halfCycles();
        var line = "";
        for (var i = 0; i < found[0].size(); i++) {
            line += (i == 0 ? "" : ",") + found[0][i] + ":" + found[1][i].toNumber();
        }
        return line;
    }
}
