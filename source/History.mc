import Toybox.Lang;

//! Finds earlier results of an exercise. Exercises are matched by id, also across plans.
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
            if (s != null && s.setsOf(exerciseId, isOneHanded).size() > 0) { result.add(s); }
        }
        _found.put(key, result);
        return result;
    }

    //! The previous session done with the same plan.
    function samePlan(session as Session) as Session? {
        var older = olderThan(session);
        for (var i = 0; i < older.size(); i++) {
            var s = load(older[i]);
            if (s != null && s.name.equals(session.name)) { return s; }
        }
        return null;
    }

    private function olderThan(session as Session) as Array<Number> {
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
