import Toybox.Application;
import Toybox.Lang;

//! Adds sessions from history.json to the watch, and removes the listed ones, each only once.
//! A set is [kg, reps] or [kg, right, left]. Set times are unknown, so all equal the session start.
module Import {
    //! Returns false when any session could not be read or saved.
    function run(raw as Dictionary, workout as Workout) as Boolean {
        var done = Application.Storage.getValue("imported") as Array<Number>?;
        if (done == null) { done = [] as Array<Number>; }
        var remove = raw.hasKey("remove") ? raw["remove"] as Array<Number> : [] as Array<Number>;
        for (var i = 0; i < remove.size(); i++) {
            if (done.indexOf(remove[i]) < 0 && workout.deleteSession(remove[i])) {
                done.add(remove[i]);
                Store.put("imported", done as Application.Storage.ValueType);
            }
        }
        var sessions = raw["sessions"] as Array<Dictionary>;
        var isComplete = true;
        for (var i = 0; i < sessions.size(); i++) {
            var id = sessions[i]["startedAt"] as Number;
            if (done.indexOf(id) >= 0) { continue; }
            var s = build(sessions[i], workout.plans);
            if (s == null || !Store.save(s, id) || !Store.saveIds(insert(Store.ids(), id))) {
                isComplete = false;
                continue;
            }
            done.add(id);
            Store.put("imported", done as Application.Storage.ValueType);
            workout.journal.add("IMPORT;" + id + ";" + s.name + ";" + s.sets.size());
        }
        return isComplete;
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
    function insert(ids as Array<Number>, id as Number) as Array<Number> {
        var at = 1;
        while (at < ids.size() && ids[at] > id) { at++; }
        var result = ids.slice(0, at);
        result.add(id);
        result.addAll(ids.slice(at, null));
        return result;
    }
}
