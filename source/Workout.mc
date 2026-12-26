import Toybox.Lang;

enum Mode { READY, LIVE, REVIEW }

//! Training state machine. It knows nothing about screens, so browsing cannot change it.
class Workout {
    const MAX_REPS = 999;

    var active as Session;
    //! False when the active session is only a placeholder, not yet chosen by the user.
    var isOpen as Boolean = false;
    //! True when the last write failed. Data is then only in memory.
    var saveFailed as Boolean = false;
    //! Lines for the log file: a second copy of every saved set and edit, outside app storage.
    var journal as Array<String> = [] as Array<String>;
    //! Plans from plan.json, and the same with exercises added on the phone.
    var filePlans as Array<Dictionary>;
    var plans as Array<Dictionary>;
    private var _watchHand as Hand;

    //! Expects a plan that passed Plan.problem().
    function initialize(raw as Dictionary, now as Number) {
        filePlans = Plan.list(raw);
        plans = Custom.merge(filePlans, Custom.load());
        _watchHand = "right".equals(raw["watchHand"] as Object?) ? RIGHT : LEFT;
        var ids = Store.ids();
        var saved = ids.size() == 0 ? null : Store.load(ids[0]);
        active = saved == null ? Session.fromPlan(freshId(ids, now), plans[0]) : saved;
        if (saved == null) {
            rotate(ids, now);
        } else if (saved.isEmpty()) {
            var plan = planIndex();
            if (plan < 0 || !saved.samePlan(Session.fromPlan(0, plans[plan]))) {
                newSession(now, plan < 0 ? 0 : plan); // plan.json changed before the first set
            }
        }
        journal.add(Lang.format("OPEN;$1$;$2$;$3$", [active.id, active.sets.size(), Store.ids().size()]));
        // Motion while the app was closed is unknown, so an interrupted set goes to review.
        var d = active.draft;
        if (d != null && d.endedAt == null) {
            d.endedAt = max(active.savedAt, d.startedAt);
            save(now);
        }
        isOpen = !active.isEmpty();
    }

    function mode() as Mode {
        var d = active.draft;
        return d == null ? READY : (d.endedAt == null ? LIVE : REVIEW);
    }

    //! Changes the weight before a set, or the reps after it. Saved with the next confirmed action.
    function adjust(delta as Number) as Void {
        var d = active.draft;
        if (d == null) {
            var i = active.current;
            active.weights[i] = clamp(active.weights[i] + delta, Plan.MAX_STEPS);
        } else if (d.endedAt != null) {
            d.setCurrentReps(clamp(d.currentReps() + delta, MAX_REPS));
        }
    }

    function startSet(now as Number) as Boolean {
        if (mode() != READY) { return false; }
        var d = new WorkSet(active.current, active.weights[active.current], now);
        if (active.oneHanded[active.current]) { d.hand = RIGHT; }
        active.draft = d;
        isOpen = true;
        save(now);
        return true;
    }

    //! In a one-handed set: the right hand is corrected, now the left one works.
    function startLeft(now as Number) as Boolean {
        var d = active.draft;
        if (d == null || d.endedAt == null || d.hand != RIGHT) { return false; }
        d.hand = LEFT;
        d.left = 0;
        d.endedAt = null;
        d.partStartedAt = now;
        save(now);
        return true;
    }

    //! False when the hand without the watch is working, so its reps cannot be seen.
    function canDetect() as Boolean {
        var d = active.draft;
        return d != null && (d.hand == BOTH || d.hand == _watchHand);
    }

    //! Switches an exercise between normal and one-handed. Only between sets.
    function toggleOneHanded(exercise as Number, now as Number) as Boolean {
        if (mode() != READY) { return false; }
        active.oneHanded[exercise] = !active.oneHanded[exercise];
        save(now);
        return true;
    }

    //! Called by the rep detector. Without a reading, detected stays null.
    function setDetected(count as Number) as Void {
        var d = active.draft;
        if (d == null || d.endedAt != null) { return; }
        var reps = clamp(count, MAX_REPS);
        if (d.hand == LEFT) { d.detectedLeft = reps; } else { d.detected = reps; }
        d.setCurrentReps(reps);
    }

    function finishSet(now as Number) as Boolean {
        var d = active.draft;
        if (d == null || d.endedAt != null) { return false; }
        d.endedAt = max(now, d.startedAt);
        save(now);
        return true;
    }

    //! Saves the set under review.
    function saveSet(now as Number) as Boolean {
        if (!commit()) { return false; }
        save(now);
        return true;
    }

    //! Switches exercise. Refused during a set. A set under review is saved first.
    function choose(exercise as Number, now as Number) as Boolean {
        if (exercise == active.current) { return true; }
        if (mode() == LIVE || exercise < 0 || exercise >= active.exerciseIds.size()) { return false; }
        commit();
        active.current = exercise;
        save(now);
        return true;
    }

    //! Position of the active session's plan, or -1 when it is no longer in the file.
    private function planIndex() as Number {
        for (var i = 0; i < plans.size(); i++) {
            if (active.name.equals(plans[i]["name"] as Object?)) { return i; }
        }
        return -1;
    }

    //! The plan to offer next, so Upper and Lower alternate. A placeholder already has it.
    function nextPlan() as Number {
        return isOpen ? (planIndex() + 1) % plans.size() : max(planIndex(), 0);
    }

    //! Starts a new session and keeps the previous one in history, unless it is empty.
    function newSession(now as Number, plan as Number) as Boolean {
        if (mode() == LIVE) { return false; }
        if (commit() && !save(now)) { return false; }
        var ids = Store.ids();
        var previous = active;
        if (previous.isEmpty()) { ids.remove(previous.id); }
        active = Session.fromPlan(freshId(ids, now), plans[plan]);
        if (!rotate(ids, now)) {
            active = previous;
            return false;
        }
        if (previous.isEmpty() && previous.id != active.id) { Store.remove(previous.id); }
        isOpen = true;
        journal.add(Lang.format("NEW;$1$;$2$;$3$", [active.id, active.name, ids.size() + 1]));
        return true;
    }

    //! Takes the edited list from the phone. New exercises join the open session at once,
    //! other changes wait for the next one, so that saved sets keep their exercise.
    function setCustom(items as Array<Array>, now as Number) as Boolean {
        if (!Custom.save(items)) { return false; }
        plans = Custom.merge(filePlans, items);
        var plan = planIndex();
        if (plan >= 0) {
            var fresh = Session.fromPlan(0, plans[plan]);
            for (var i = fresh.extraFrom; i < fresh.exerciseIds.size(); i++) {
                if (active.exerciseIds.indexOf(fresh.exerciseIds[i]) < 0) { active.addExercise(fresh, i); }
            }
        }
        return save(now);
    }

    //! Removes an old session for good. The active one cannot be removed.
    function deleteSession(id as Number) as Boolean {
        var ids = Store.ids();
        if (id == active.id || !ids.remove(id) || !Store.saveIds(ids)) { return false; }
        Store.remove(id);
        journal.add("DELETE;" + id);
        return true;
    }

    //! Leaves an old session out of comparisons, or takes it back.
    function toggleSkipped(sessionId as Number, now as Number) as Boolean {
        var s = session(sessionId);
        if (s == null || s.id == active.id) { return false; }
        s.isSkipped = !s.isSkipped;
        if (!Store.save(s, now)) { return false; }
        journal.add("SKIP;" + s.id + ";" + (s.isSkipped ? 1 : 0));
        return true;
    }

    //! Seconds since the last effort ended, also during review. Null before the first set.
    function restSeconds(now as Number) as Number? {
        var d = active.draft;
        var last = d != null ? d : (active.sets.size() == 0 ? null : active.sets[active.sets.size() - 1]);
        if (last == null || last.endedAt == null) { return null; }
        return max(0, now - last.endedAt as Number);
    }

    //! Returns the live object for the active session, so an edit cannot be overwritten.
    function session(id as Number) as Session? {
        return id == active.id ? active : Store.load(id);
    }

    //! Corrects a saved set. The left value is used only by one-handed sets.
    //! Its order, times and detected reps stay unchanged.
    function editSet(sessionId as Number, order as Number, steps as Number, reps as Number, left as Number, now as Number) as Boolean {
        var s = session(sessionId);
        if (s == null || order < 1 || order > s.sets.size()) { return false; }
        var item = s.sets[order - 1];
        item.steps = clamp(steps, Plan.MAX_STEPS);
        item.reps = clamp(reps, MAX_REPS);
        if (item.hand != BOTH) { item.left = clamp(left, MAX_REPS); }
        journal.add(Lang.format("EDIT;$1$;$2$;$3$;$4$", [s.id, order, Plan.toKg(item.steps).format("%.2f"), pair(item, item.reps, item.left)]));
        if (s.id == active.id) { return save(now); }
        return Store.save(s, now);
    }

    function save(now as Number) as Boolean {
        saveFailed = !Store.save(active, now);
        return !saveFailed;
    }

    //! "8" for a normal set, "right/left" for a one-handed one.
    private function pair(s as WorkSet, first as Number?, left as Number?) as String {
        var text = first == null ? "null" : first.toString();
        return s.hand == BOTH ? text : text + "/" + (left == null ? "null" : left.toString());
    }

    private function commit() as Boolean {
        var d = active.draft;
        if (d == null || d.endedAt == null) { return false; }
        if (d.hand == RIGHT) { d.left = 0; } // the left hand was skipped
        active.sets.add(d);
        journal.add(Lang.format("SET;$1$;$2$;$3$;$4$;$5$;$6$;$7$;$8$", [active.id, active.sets.size(),
            active.exerciseIds[d.exercise], Plan.toKg(d.steps).format("%.2f"),
            pair(d, d.detected, d.detectedLeft), pair(d, d.reps, d.left), d.startedAt, d.endedAt]));
        active.draft = null;
        return true;
    }

    //! Writes the session before the list, so an interruption never loses the previous one.
    private function rotate(ids as Array<Number>, now as Number) as Boolean {
        var all = [active.id] as Array<Number>;
        all.addAll(ids);
        saveFailed = !(Store.save(active, now) && Store.saveIds(all));
        return !saveFailed;
    }

    private function freshId(ids as Array<Number>, now as Number) as Number {
        return ids.size() == 0 ? now : max(now, ids[0] + 1);
    }

    private function max(a as Number, b as Number) as Number {
        return a > b ? a : b;
    }

    function clamp(value as Number, limit as Number) as Number {
        return value < 0 ? 0 : (value > limit ? limit : value);
    }
}
