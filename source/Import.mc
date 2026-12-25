import Toybox.Application;
import Toybox.Lang;

//! Adds sessions from history.json to the watch, each only once, and removes the listed ones.
//! It works in small steps, because the watch stops an app that is busy for too long.
//! A set is [kg, reps] or [kg, right, left]. Set times are unknown, so all equal the session start.
class Import {
    //! False when any session could not be read or saved.
    var isComplete as Boolean = true;
    private var _workout as Workout;
    private var _remove as Array<Number>;
    private var _sessions as Array<Dictionary>;
    private var _done as Array<Number>;

    function initialize(raw as Dictionary, workout as Workout) {
        _workout = workout;
        _remove = raw.hasKey("remove") ? raw["remove"] as Array<Number> : [] as Array<Number>;
        _sessions = raw.hasKey("sessions") ? raw["sessions"] as Array<Dictionary> : [] as Array<Dictionary>;
        var done = Application.Storage.getValue("imported") as Array<Number>?;
        _done = done == null ? [] as Array<Number> : done;
    }

    //! Removes or adds one session. Returns false when there was nothing left to do.
    function step() as Boolean {
        while (_remove.size() > 0) {
            var id = _remove[0];
            _remove = _remove.slice(1, null);
            if (_workout.deleteSession(id)) { return true; }
        }
        while (_sessions.size() > 0) {
            var raw = _sessions[0];
            _sessions = _sessions.slice(1, null);
            if (_done.indexOf(raw["startedAt"] as Number) < 0) {
                if (!add(raw)) { isComplete = false; }
                return true;
            }
        }
        return false;
    }

    private function add(raw as Dictionary) as Boolean {
        var id = raw["startedAt"] as Number;
        var s = build(raw, _workout.plans);
        if (s == null || !Store.save(s, id) || !Store.saveIds(insert(Store.ids(), id))) { return false; }
        _done.add(id);
        Store.put("imported", _done as Application.Storage.ValueType);
        _workout.journal.add("IMPORT;" + id + ";" + s.name + ";" + s.sets.size());
        return true;
    }

    //! Null when the plan, an exercise or a weight is unknown.
    function build(raw as Dictionary, plans as Array<Dictionary>) as Session? {
        var id = raw["startedAt"] as Number;
        var plan = null as Dictionary?;
        for (var i = 0; i < plans.size(); i++) {
            if ((plans[i]["name"] as String).equals(raw["plan"] as Object?)) { plan = plans[i]; }
        }
        if (plan == null) { return null; }
        var s = Session.fromPlan(id, plan);
        var exercises = raw["exercises"] as Array<Dictionary>;
        for (var i = 0; i < exercises.size(); i++) {
            var exercise = s.exerciseIds.indexOf(exercises[i]["id"] as String);
            var sets = exercises[i]["sets"] as Array<Array<Numeric> >;
            for (var k = 0; k < sets.size(); k++) {
                var steps = Plan.toSteps(sets[k][0]);
                if (exercise < 0 || steps == null) { return null; }
                var set = new WorkSet(exercise, steps, id);
                set.endedAt = id;
                set.reps = sets[k][1].toNumber();
                if (sets[k].size() > 2) {
                    set.hand = LEFT;
                    set.left = sets[k][2].toNumber();
                }
                s.sets.add(set);
            }
        }
        return s.sets.size() == 0 ? null : s;
    }

    //! Keeps the active session first and the rest from newest to oldest.
    static function insert(ids as Array<Number>, id as Number) as Array<Number> {
        var at = 1;
        while (at < ids.size() && ids[at] > id) { at++; }
        var result = ids.slice(0, at);
        result.add(id);
        result.addAll(ids.slice(at, null));
        return result;
    }
}
