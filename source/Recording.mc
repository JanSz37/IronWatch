import Toybox.Activity;
import Toybox.ActivityRecording;
import Toybox.FitContributor;
import Toybox.Lang;
import Toybox.Sensor;
import Toybox.SensorLogging;

//! Records the workout as a Garmin strength activity. The watch measures heart rate and calories itself.
//! An app cannot write Garmin's own sets, so the last saved set is repeated in every record, once a second,
//! and in the totals, in case the last one had no record. tools/garmin.py turns them into real sets.
//! Not laps: the phone reads every lap aloud.
class Recording {
    //! The user decides about shorter recordings, so trying the app leaves no activities behind.
    const MIN_SECONDS = 120;
    private const NO_LEFT = 0xFFFF;
    //! Adds raw wrist movement to the activity file, for tuning the rep detector.
    var withMotion as Boolean = false;

    private var _workout as Workout;
    private var _session as ActivityRecording.Session? = null;
    private var _recorded as Session;
    private var _short as ActivityRecording.Session? = null; // stopped, waits for answer()
    private var _log as String = "";
    private var _firstSet as Number = 0;       // sets saved before this recording started
    private var _savedSets as Number = 0;
    private var _totals as Array<FitContributor.Field> = [] as Array<FitContributor.Field>;
    private var _setFields as Array<FitContributor.Field> = [] as Array<FitContributor.Field>;
    private var _startedAt as Number = 0;
    private var _failedId as Number? = null;

    function initialize(workout as Workout) {
        _workout = workout;
        _recorded = workout.active;
    }

    function isRunning() as Boolean {
        return _session != null;
    }

    //! Call after every action and every second. Starts with the first set and ends when the workout is closed or replaced.
    function sync(now as Number) as Void {
        if (_session != null && (!_workout.isOpen || _workout.active.id != _recorded.id)) { finish(now); }
        if (_session == null && _workout.mode() == LIVE) { start(now); }
        if (_session != null) { updateSet(); }
    }

    private function updateSet() as Void {
        var saved = _recorded.sets.size();
        if (saved <= _savedSets) { return; }
        _savedSets = saved;
        var last = _recorded.sets[saved - 1];
        var left = last.left;
        var values = [code(_recorded.exerciseIds[last.exercise]), last.steps, last.reps, last.hand == BOTH || left == null ? NO_LEFT : left,
            ((last.endedAt as Number) - last.startedAt) & 0xFFFF, last.startedAt] as Array<Number>;
        for (var i = 0; i < _setFields.size(); i++) { _setFields[i].setData(values[i % values.size()]); }
        updateTotals();
    }

    private function updateTotals() as Void {
        var part = new Session(0);
        part.sets = _recorded.sets.slice(_firstSet, null);
        _totals[0].setData(part.volume());
        _totals[1].setData(part.sets.size());
        _totals[2].setData(part.totalReps());
    }

    //! Labels are in resources.xml. Ids 0, 1 and 5 were used by laps in older versions.
    private function addFields(session as ActivityRecording.Session) as Void {
        var total = FitContributor.MESG_TYPE_SESSION;
        _totals = [
            session.createField("volume", 2, FitContributor.DATA_TYPE_UINT32, { :mesgType => total, :units => "kg" }),
            session.createField("sets", 3, FitContributor.DATA_TYPE_UINT16, { :mesgType => total }),
            session.createField("reps", 4, FitContributor.DATA_TYPE_UINT16, { :mesgType => total })
        ] as Array<FitContributor.Field>;
        _setFields = [] as Array<FitContributor.Field>;
        addSetFields(session, FitContributor.MESG_TYPE_RECORD, 10);
        addSetFields(session, total, 20);
    }

    //! Only numbers, because records cannot hold text.
    private function addSetFields(session as ActivityRecording.Session, type as FitContributor.MessageType, id as Number) as Void {
        var names = ["exercise", "quarters", "right", "left", "work", "start"] as Array<String>;
        for (var i = 0; i < names.size(); i++) {
            var isLong = i == 0 || i == 5;
            _setFields.add(session.createField(names[i], id + i, isLong ? FitContributor.DATA_TYPE_UINT32 : FitContributor.DATA_TYPE_UINT16,
                { :mesgType => type }));
        }
    }

    //! A number that stands for an exercise id. tools/garmin.py counts the same for every id in plan.json.
    static function code(id as String) as Number {
        var bytes = id.toUtf8Array();
        var result = 7;
        for (var i = 0; i < bytes.size(); i++) { result = (result * 31 + bytes[i]) % 16777213; }
        return result;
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
            addFields(session);
            if (!session.start()) {
                session.discard();
                fail();
                return;
            }
            _session = session;
            _recorded = _workout.active;
            _firstSet = _recorded.sets.size();
            _savedSets = _firstSet;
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

    //! Saves the activity, or leaves a short one for answer().
    function finish(now as Number) as Void {
        var session = _session;
        if (session == null) { return; }
        updateSet(); // the last set, when it was saved by the same button press
        updateTotals(); // corrections made after a set count too
        _session = null;
        var info = Activity.getActivityInfo();
        var calories = info == null ? null : info.calories;
        var seconds = now - _startedAt;
        session.stop();
        Sensor.setEnabledSensors([] as Array<Sensor.SensorType>);
        _log = Lang.format("ACTIVITY;$1$;$2$;$3$;$4$;", [_recorded.id, _startedAt, seconds, calories == null ? "null" : calories]);
        _short = session;
        if (seconds >= MIN_SECONDS) { answer(true); }
    }

    //! True when a stopped activity waits for answer().
    function isShort() as Boolean {
        return _short != null;
    }

    function answer(save as Boolean) as Void {
        var session = _short;
        if (session == null) { return; }
        _short = null;
        var done = save ? session.save() : session.discard();
        _workout.journal.add(_log + (!done ? "error" : (save ? "saved" : "discarded")));
    }

    //! For the end of the app, when nobody can be asked: a workout left open still reaches Garmin Connect.
    function close(now as Number) as Void {
        finish(now);
        answer(true);
    }
}
