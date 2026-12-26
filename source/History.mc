import Toybox.Lang;

//! Finds earlier results of an exercise. Exercises are matched by id, also across plans.
//! Skipped sessions are never found, and they are not compared with anything themselves.
class History {
    private const MAX_LOADED = 30;   // sessions read from storage at most, protects memory

    private var _workout as Workout;
    private var _loaded as Dictionary<Number, Session> = {} as Dictionary<Number, Session>;
    private var _found as Dictionary<String, Array<Session> > = {} as Dictionary<String, Array<Session> >;

    function initialize(workout as Workout) {
        _workout = workout;
    }

    //! Call after a session was edited, finished or started.
    function reset() as Void {
        _loaded = {} as Dictionary<Number, Session>;
        _found = {} as Dictionary<String, Array<Session> >;
    }

    //! The last two sessions before the given one that contain sets of this exercise
    //! done in the same way, newest first.
    function before(session as Session, exerciseId as String, isOneHanded as Boolean) as Array<Session> {
        var key = session.id + ":" + isOneHanded + ":" + exerciseId;
        var known = _found[key];
        if (known != null) { return known; }
        var result = [] as Array<Session>;
        var older = olderThan(session);
        for (var i = 0; i < older.size() && result.size() < 2; i++) {
            var s = load(older[i]);
            if (s != null && !s.isSkipped && s.setsOf(exerciseId, isOneHanded).size() > 0) { result.add(s); }
        }
        _found.put(key, result);
        return result;
    }

    //! Sets the weights of a fresh session to the first set of the last time, per exercise.
    function suggestWeights() as Void {
        var s = _workout.active;
        if (s.hinted || !s.isEmpty()) { return; }
        s.hinted = true;
        suggest(s, {} as Dictionary<String, Boolean>);
    }

    //! The same again after older sessions changed, for exercises not started yet.
    function refreshWeights() as Void {
        var s = _workout.active;
        var started = {} as Dictionary<String, Boolean>;
        for (var i = 0; i < s.exerciseIds.size(); i++) {
            if (s.ordersFor(i).size() > 0 || (s.draft != null && i == s.current)) { started.put(s.exerciseIds[i], true); }
            else { s.weights[i] = s.startSteps[i]; }
        }
        suggest(s, started);
    }

    //! Leaves the known exercises alone.
    private function suggest(s as Session, known as Dictionary<String, Boolean>) as Void {
        var older = olderThan(s);
        for (var i = 0; i < older.size() && known.size() < s.exerciseIds.size(); i++) {
            var past = load(older[i]);
            if (past == null || past.isSkipped) { continue; }
            for (var k = 0; k < past.sets.size(); k++) {
                var id = past.exerciseIds[past.sets[k].exercise];
                var exercise = known.hasKey(id) ? -1 : s.exerciseIds.indexOf(id);
                if (exercise >= 0 && (past.sets[k].hand != BOTH) == s.oneHanded[exercise]) {
                    s.weights[exercise] = past.sets[k].steps;
                    known.put(id, true);
                }
            }
        }
    }

    //! After switching to one-handed or back: the last weight used that way, if there is one.
    function restoreWeight(exercise as Number) as Void {
        var s = _workout.active;
        var id = s.exerciseIds[exercise];
        var isOneHanded = s.oneHanded[exercise];
        var today = s.setsOf(id, isOneHanded);
        var older = before(s, id, isOneHanded);
        if (today.size() > 0) { s.weights[exercise] = today[today.size() - 1].steps; }
        else if (older.size() > 0) { s.weights[exercise] = older[0].setsOf(id, isOneHanded)[0].steps; }
    }

    //! The previous session done with the same plan.
    function samePlan(session as Session) as Session? {
        var older = olderThan(session);
        for (var i = 0; i < older.size(); i++) {
            var s = load(older[i]);
            if (s != null && !s.isSkipped && s.name.equals(session.name)) { return s; }
        }
        return null;
    }

    private function olderThan(session as Session) as Array<Number> {
        if (session.isSkipped) { return [] as Array<Number>; }
        var ids = Store.ids();
        var from = ids.indexOf(session.id) + 1;
        return ids.slice(from, from + MAX_LOADED);
    }

    private function load(id as Number) as Session? {
        var known = _loaded[id];
        if (known != null) { return known; }
        var s = _workout.session(id);
        if (s != null) { _loaded.put(id, s); }
        return s;
    }
}
