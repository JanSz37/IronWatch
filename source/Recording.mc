import Toybox.Activity;
import Toybox.ActivityRecording;
import Toybox.Lang;
import Toybox.Sensor;
import Toybox.SensorLogging;

//! Records the workout as a Garmin strength activity. The watch measures heart rate and calories itself.
class Recording {
    //! Shorter recordings are dropped, so trying the app leaves no activities behind.
    const MIN_SECONDS = 120;
    //! Adds raw wrist movement to the activity file, for tuning the rep detector.
    var withMotion as Boolean = false;

    private var _workout as Workout;
    private var _session as ActivityRecording.Session? = null;
    private var _sessionId as Number = 0;
    private var _startedAt as Number = 0;
    private var _failedId as Number? = null;

    function initialize(workout as Workout) {
        _workout = workout;
    }

    function isRunning() as Boolean {
        return _session != null;
    }

    //! Call after every action and every second. Starts with the first set and ends when the workout is closed or replaced.
    function sync(now as Number) as Void {
        if (_session != null && (!_workout.isOpen || _workout.active.id != _sessionId)) { finish(now); }
        if (_session == null && _workout.mode() == LIVE) { start(now); }
    }

    private function start(now as Number) as Void {
        try {
            Sensor.setEnabledSensors([Sensor.SENSOR_HEARTRATE] as Array<Sensor.SensorType>);
            var options = {
                :name => _workout.active.name,
                :sport => Activity.SPORT_TRAINING,
                :subSport => Activity.SUB_SPORT_STRENGTH_TRAINING
            };
            if (withMotion) {
                options.put(:sensorLogger, new SensorLogging.SensorLogger({ :accelerometer => { :enabled => true } }));
            }
            var session = ActivityRecording.createSession(options);
            if (!session.start()) {
                session.discard();
                fail();
                return;
            }
            _session = session;
            _sessionId = _workout.active.id;
            _startedAt = now;
        } catch (e) {
            fail();
        }
    }

    //! The workout goes on without it. The next second tries again, but only the first failure is logged.
    private function fail() as Void {
        if (_failedId == _workout.active.id) { return; }
        _failedId = _workout.active.id;
        _workout.journal.add("ACTIVITY;" + _failedId + ";0;0;null;error");
    }

    //! Also called when the app closes, so a workout left open still reaches Garmin Connect.
    function finish(now as Number) as Void {
        var session = _session;
        if (session == null) { return; }
        _session = null;
        var info = Activity.getActivityInfo();
        var calories = info == null ? null : info.calories;
        var seconds = now - _startedAt;
        session.stop();
        var result = seconds < MIN_SECONDS ? (session.discard() ? "discarded" : "error") : (session.save() ? "saved" : "error");
        Sensor.setEnabledSensors([] as Array<Sensor.SensorType>);
        _workout.journal.add(Lang.format("ACTIVITY;$1$;$2$;$3$;$4$;$5$",
            [_sessionId, _startedAt, seconds, calories == null ? "null" : calories, result]));
    }
}
