import Toybox.Activity;
import Toybox.ActivityRecording;
import Toybox.FitContributor;
import Toybox.Lang;
import Toybox.Sensor;
import Toybox.SensorLogging;

//! Records the workout as a Garmin strength activity. The watch measures heart rate and calories itself.
//! An app cannot write Garmin's own sets, so every set is a lap, from its start to the next one.
//! tools/garmin.py turns these laps into real sets on the computer.
class Recording {
    //! The user decides about shorter recordings, so trying the app leaves no activities behind.
    const MIN_SECONDS = 120;
    private const EXERCISE_BYTES = 40;
    private const RESULT_BYTES = 24;
    //! Adds raw wrist movement to the activity file, for tuning the rep detector.
    var withMotion as Boolean = false;

    private var _workout as Workout;
    private var _session as ActivityRecording.Session? = null;
    private var _recorded as Session;
    private var _short as ActivityRecording.Session? = null; // stopped, waits for answer()
    private var _log as String = "";
    private var _firstSet as Number = 0;       // sets saved before this recording started
    private var _savedSets as Number = 0;
    private var _lapSet as WorkSet? = null;
    private var _fields as Array<FitContributor.Field> = [] as Array<FitContributor.Field>;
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
        if (_session != null) { updateLaps(); }
    }

    private function updateLaps() as Void {
        var saved = _recorded.sets.size();
        if (saved > _savedSets) {
            _savedSets = saved;
            var last = _recorded.sets[saved - 1];
            _fields[0].setData(Format.fitText(_recorded.exerciseNames[last.exercise], EXERCISE_BYTES));
            _fields[5].setData(((last.endedAt as Number) - last.startedAt) & 0xFFFF);
            _fields[1].setData(Format.fitText(Format.kg(last.steps) + " kg x " + Format.reps(last), RESULT_BYTES));
            updateTotals();
        }
        var draft = _recorded.draft;
        if (draft != null && draft != _lapSet) {
            if (_lapSet != null) { (_session as ActivityRecording.Session).addLap(); }
            _lapSet = draft;
        }
    }

    private function updateTotals() as Void {
        var part = new Session(0);
        part.sets = _recorded.sets.slice(_firstSet, null);
        _fields[2].setData(part.volume());
        _fields[3].setData(part.sets.size());
        _fields[4].setData(part.totalReps());
    }

    //! Ids and labels are in resources.xml.
    private function addFields(session as ActivityRecording.Session) as Void {
        var lap = FitContributor.MESG_TYPE_LAP;
        var total = FitContributor.MESG_TYPE_SESSION;
        _fields = [
            session.createField("exercise", 0, FitContributor.DATA_TYPE_STRING, { :mesgType => lap, :count => EXERCISE_BYTES }),
            session.createField("result", 1, FitContributor.DATA_TYPE_STRING, { :mesgType => lap, :count => RESULT_BYTES }),
            session.createField("volume", 2, FitContributor.DATA_TYPE_UINT32, { :mesgType => total, :units => "kg" }),
            session.createField("sets", 3, FitContributor.DATA_TYPE_UINT16, { :mesgType => total }),
            session.createField("reps", 4, FitContributor.DATA_TYPE_UINT16, { :mesgType => total }),
            session.createField("work", 5, FitContributor.DATA_TYPE_UINT16, { :mesgType => lap, :units => "s" })
        ] as Array<FitContributor.Field>;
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
            _lapSet = null;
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
        updateLaps(); // the last set, when it was saved by the same button press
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
