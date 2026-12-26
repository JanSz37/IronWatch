import Toybox.Lang;
import Toybox.Time;

enum Key { KEY_GO, KEY_BACK, KEY_PLUS, KEY_MINUS, KEY_OVERVIEW, KEY_FINE }
//! What the user should feel: TICK for one step, ACTION for a started, finished or saved set.
enum Feedback { NONE, TICK, ACTION }
enum Level { SESSIONS, EXERCISES, SETS, CONFIRM_NEW, EDIT, DIAGNOSTICS, SUMMARY, NEXT, DONE, CONFIRM_DELETE, SHORT }

//! One list row. The mark points at the current exercise.
class Row {
    var title as String;
    var detail as String;
    var marked as Boolean;

    function initialize(title_ as String, detail_ as String, marked_ as Boolean) {
        title = title_;
        detail = detail_;
        marked = marked_;
    }
}

//! What is open on top of the training screen.
class Overlay {
    var level as Level;
    var session as Session;
    var exercise as Number;
    var pos as Number;
    // Used only by EDIT.
    var order as Number = 0;
    var steps as Number = 0;
    var reps as Number = 0;
    var left as Number? = null; // null for a normal set
    var onLeft as Boolean = false;
    var onWeight as Boolean = false;
    var parent as Overlay? = null;
    // Used only by SUMMARY.
    var justFinished as Boolean = false;
    // Used only by SHORT: leave the app after the answer.
    var thenExit as Boolean = false;

    function initialize(level_ as Level, session_ as Session, exercise_ as Number, pos_ as Number) {
        level = level_;
        session = session_;
        exercise = exercise_;
        pos = pos_;
    }

    function currentReps() as Number {
        var l = left;
        return onLeft && l != null ? l : reps;
    }

    function setReps(value as Number) as Void {
        if (onLeft) { left = value; } else { reps = value; }
    }
}

//! Turns button presses into workout actions and list navigation. Draws nothing.
class Navigator {
    const FINISH_FIRST = "Finish the set";
    const NO_SPACE = "No space";
    const NO_SETS = "No sets";
    const NO_PHONE = "No phone";
    const SAVED = "Workout saved";
    private const ROW_NEW = -1;
    private const ROW_FINISH = -2;
    private const ROW_DIAGNOSTICS = -3;
    private const ROW_EXIT = -4;
    private const ROW_PHONE = -5;
    const PHONE_ROW = "+ Add on phone";
    private const FINISH_ROW = "Finish workout";
    private const DONE_ROW = "Done";
    private const SUMMARY_ROW = "Summary";
    private const COMPARE_ROW = "Compare";

    var workout as Workout;
    var motion as Motion;
    var history as History;
    var overlay as Overlay? = null;
    var message as String? = null;
    var exitRequested as Boolean = false;
    //! Set while sessions from history.json are being added.
    var importer as Import? = null;
    //! Null in tests and until the app is ready.
    var phone as Phone? = null;
    //! Null in tests that do not need a real activity.
    var recording as Recording? = null;
    var feedback as Feedback = NONE;
    //! True when weight changes by 0.25 kg instead of 1 kg.
    var fine as Boolean = false;
    private var _ids as Array<Number> = [] as Array<Number>;
    //! Rows of the sessions list: a position in _ids, or one of the negative row codes.
    private var _sessionList as Array<Number> = [] as Array<Number>;
    private var _sessionRows as Dictionary<Number, Row> = {} as Dictionary<Number, Row>;

    function initialize(workout_ as Workout) {
        workout = workout_;
        motion = new Motion(workout_);
        history = new History(workout_);
        history.suggestWeights();
        motion.sync();
    }

    function press(key as Key, now as Number) as Void {
        message = null;
        feedback = NONE;
        var before = workout.mode();
        var o = overlay;
        if (o != null && o.level == SHORT) {
            pressShort(o, key);
        } else if (key == KEY_OVERVIEW) {
            if (o == null) { openExercises(workout.active, workout.active.current); }
            else if (o.parent != null) { overlay = o.parent; }
            else { close(); }
        } else if (key == KEY_FINE) {
            if (isWeight()) {
                fine = !fine;
                feedback = TICK;
            }
        } else if (o == null) {
            pressTraining(key, now);
        } else if (o.level == EDIT) {
            pressEdit(o, key, now);
        } else {
            pressList(o, key, now);
        }
        if (workout.mode() != before) { feedback = ACTION; }
        if (!isWeight()) { fine = false; }
        var r = recording;
        if (r != null) {
            r.withMotion = motion.diagnostics;
            r.sync(now);
            if (r.isShort()) { askAboutShort(); }
        }
        motion.sync();
        if (workout.saveFailed) { message = NO_SPACE; }
    }

    //! A very short activity may be just a try, so the user decides if it goes to Garmin Connect.
    private function askAboutShort() as Void {
        var o = overlay;
        if (o != null && o.level == SHORT) { return; }
        var question = new Overlay(SHORT, workout.active, 0, 0);
        question.parent = o;
        question.thenExit = exitRequested;
        exitRequested = false;
        message = null; // "Workout saved" would look like an answer
        overlay = question;
    }

    //! Only START answers. Every other way out would have to guess.
    private function pressShort(o as Overlay, key as Key) as Void {
        if (key == KEY_PLUS || key == KEY_MINUS) { turn(key == KEY_PLUS ? -1 : 1); }
        if (key != KEY_GO) { return; }
        var r = recording;
        if (r != null) { r.answer(o.pos == 0); }
        var parent = o.parent;
        if (parent != null && parent.justFinished) { message = SAVED; }
        overlay = parent;
        exitRequested = o.thenExit;
        feedback = ACTION;
    }

    //! True when the current screen changes a weight.
    function isWeight() as Boolean {
        var o = overlay;
        return o == null ? workout.mode() == READY : (o.level == EDIT && o.onWeight);
    }

    //! Changes the visible value, or moves down the list, by any number of steps.
    //! Returns false when nothing changed, for example at the end of a list.
    function turn(steps as Number) as Boolean {
        message = null;
        feedback = NONE;
        var before = value();
        if (isWeight() && !fine) { steps *= 4; }
        var o = overlay;
        if (o == null) {
            workout.adjust(steps);
        } else if (o.level == EDIT) {
            if (o.onWeight) { o.steps = workout.clamp(o.steps + steps, Plan.MAX_STEPS); }
            else { o.setReps(workout.clamp(o.currentReps() + steps, workout.MAX_REPS)); }
        } else {
            o.pos = workout.clamp(o.pos + steps, rowCount(o) - 1);
        }
        if (value() == before) { return false; }
        feedback = TICK;
        return true;
    }

    //! The number that turn() changes on the current screen.
    private function value() as Number {
        var o = overlay;
        if (o != null) { return o.level != EDIT ? o.pos : (o.onWeight ? o.steps : o.currentReps()); }
        var d = workout.active.draft;
        return d != null ? d.currentReps() : workout.active.weights[workout.active.current];
    }

    //! Called every second. Imports one session at a time, so the watch stays responsive.
    function tick() as Void {
        var r = recording;
        if (r != null) { r.sync(Time.now().value()); }
        var i = importer;
        if (i == null || workout.mode() == LIVE) { return; }
        if (!i.step()) { importer = null; return; }
        motion.sync();
        history.reset();
        var o = overlay;
        if (o == null || o.level != SESSIONS) { return; }
        var entry = _sessionList[o.pos];
        var id = entry > 0 ? _ids[entry] : 0;
        openSessions(null);
        var pos = _sessionList.indexOf(entry > 0 ? _ids.indexOf(id) : entry);
        if (pos >= 0) { (overlay as Overlay).pos = pos; } // keeps the selected row
    }

    //! The first screen of the app.
    function openHome() as Void {
        openSessions(workout.isOpen ? workout.active.id : null);
    }

    //! Leaves the lists. Without an open session there is no training to return to.
    private function close() as Void {
        if (workout.isOpen) { overlay = null; } else { openSessions(null); }
    }

    private function pressTraining(key as Key, now as Number) as Void {
        var mode = workout.mode();
        if (key == KEY_PLUS || key == KEY_MINUS) {
            turn(key == KEY_PLUS ? 1 : -1);
        } else if (key == KEY_GO) {
            if (mode == READY) { workout.startSet(now); }
            else if (mode == LIVE) { workout.finishSet(now); }
            else if (!workout.startLeft(now)) { workout.saveSet(now); }
        } else if (mode == REVIEW && (workout.active.draft as WorkSet).hand == RIGHT) {
            workout.saveSet(now); // skips the left hand
        } else if (workout.saveSet(now)) {
            openNext();
        } else {
            openExercises(workout.active, workout.active.current);
        }
    }

    private function pressEdit(o as Overlay, key as Key, now as Number) as Void {
        if (key == KEY_PLUS || key == KEY_MINUS) {
            turn(key == KEY_PLUS ? 1 : -1);
        } else if (key == KEY_BACK) {
            if (o.onWeight) {
                o.onWeight = false;
                o.onLeft = o.left != null;
            } else if (o.onLeft) {
                o.onLeft = false;
            } else {
                overlay = o.parent;
            }
        } else if (!o.onWeight && o.left != null && !o.onLeft) {
            o.onLeft = true;
        } else if (!o.onWeight) {
            o.onLeft = false;
            o.onWeight = true;
        } else {
            var list = o.parent as Overlay;
            var left = o.left;
            if (!workout.editSet(o.session.id, o.order, o.steps, o.reps, left == null ? 0 : left, now)) { message = NO_SPACE; }
            else { feedback = ACTION; }
            history.reset();
            list.session = workout.session(o.session.id) as Session;
            overlay = list;
        }
    }

    private function pressList(o as Overlay, key as Key, now as Number) as Void {
        if (key == KEY_PLUS) { turn(-1); }
        else if (key == KEY_MINUS) { turn(1); }
        else if (key == KEY_GO) { select(o, now); }
        else if (o.level == SESSIONS) {
            if (workout.isOpen) { overlay = null; } else { exitRequested = true; }
        }
        else if (o.level == EXERCISES) { openSessions(o.session.id); }
        else if (o.level == SETS) { openExercises(o.session, o.exercise); }
        else if (o.level == SUMMARY && o.justFinished) { openSessions(null); }
        else if (o.level == SUMMARY && o.session.id != workout.active.id) { openExercises(o.session, -1); }
        else if (o.level == CONFIRM_DELETE) { openExercises(o.session, -1); }
        else if (o.level == NEXT) { overlay = null; }
        else if (o.level == DONE) { openNext(); }
        else { openSessions(null); }
    }

    private function select(o as Overlay, now as Number) as Void {
        var isActive = o.session.id == workout.active.id;
        if (o.level == SESSIONS) {
            selectSession(o.pos, now);
        } else if (o.level == CONFIRM_NEW) {
            if (o.pos == 0) { openSessions(null); }
            else if (workout.newSession(now, o.pos - 1)) {
                history.reset();
                history.suggestWeights();
                overlay = null;
                feedback = ACTION;
            } else { message = NO_SPACE; }
        } else if (o.level == SUMMARY) {
            if (o.pos > 0) { o.pos = 0; } // the buttons are on the first page
            else if (isActive) { finish(o, now); }
            else { openReport(o.session); }
        } else if (o.level == CONFIRM_DELETE) {
            if (o.pos == 0) { openExercises(o.session, -1); }
            else if (workout.deleteSession(o.session.id)) {
                history.reset();
                openSessions(workout.active.id);
                feedback = ACTION;
            } else { message = NO_SPACE; }
        } else if (o.level == EXERCISES || o.level == NEXT || o.level == DONE) {
            selectExercise(o, isActive, now);
        } else if (o.level == DIAGNOSTICS) {
            if (o.pos == 0) { motion.toggleDiagnostics(); }
        } else if (isActive && o.pos == 0) {
            train(o.exercise, now);
        } else if (isActive && o.pos == 1) {
            if (workout.toggleOneHanded(o.exercise, now)) {
                history.restoreWeight(o.exercise);
                train(o.exercise, now);
            } else { message = FINISH_FIRST; }
        } else {
            var orders = o.session.ordersFor(o.exercise);
            var index = o.pos - actionCount(o);
            if (index >= orders.size()) { openExercises(o.session, o.exercise); return; }
            var item = o.session.sets[orders[index] - 1];
            var edit = new Overlay(EDIT, o.session, o.exercise, index);
            edit.order = orders[index];
            edit.steps = item.steps;
            edit.reps = item.reps;
            edit.left = item.left;
            edit.parent = o;
            overlay = edit;
        }
    }

    private function selectExercise(o as Overlay, isActive as Boolean, now as Number) as Void {
        var actions = actionsOn(o);
        var action = o.pos < actions.size() ? actions[o.pos] : "";
        if (o.pos >= actions.size()) {
            var exercise = exercisesOn(o)[o.pos - actions.size()];
            if (o.level != EXERCISES) { train(exercise, now); }
            else if (isActive && exercise != o.session.current && o.session.ordersFor(exercise).size() == 0) { train(exercise, now); }
            else { overlay = new Overlay(SETS, o.session, exercise, 0); }
        } else if (action.equals(COMPARE_ROW)) {
            if (workout.toggleSkipped(o.session.id, now)) {
                o.session = workout.session(o.session.id) as Session;
                history.reset();
                history.refreshWeights();
                feedback = ACTION;
            } else { message = NO_SPACE; }
        } else if (o.level == EXERCISES) {
            overlay = new Overlay(action.equals(SUMMARY_ROW) ? SUMMARY : CONFIRM_DELETE, o.session, 0, 0);
        } else if (action.equals(PHONE_ROW)) {
            openPhone();
        } else if (action.equals(DONE_ROW)) {
            overlay = new Overlay(DONE, o.session, 0, 0);
        } else {
            openFinish(now);
        }
    }

    private function selectSession(pos as Number, now as Number) as Void {
        var entry = _sessionList[pos];
        if (entry == 0) {
            overlay = null; // back to the workout
        } else if (entry > 0) {
            var s = workout.session(_ids[entry]);
            if (s != null) { openExercises(s, -1); }
        } else if (entry == ROW_PHONE) {
            openPhone();
        } else if (entry == ROW_DIAGNOSTICS) {
            overlay = new Overlay(DIAGNOSTICS, workout.active, 0, 0);
        } else if (workout.mode() == LIVE) {
            overlay = null;
            message = FINISH_FIRST;
        } else if (entry == ROW_NEW) {
            overlay = new Overlay(CONFIRM_NEW, workout.active, 0, workout.nextPlan() + 1);
        } else if (entry == ROW_FINISH) {
            openFinish(now);
        } else {
            var r = recording;
            if (r != null) { r.finish(now); }
            exitRequested = true;
        }
    }

    private function openPhone() as Void {
        var p = phone;
        message = p != null ? p.openExercises() : NO_PHONE;
    }

    private function openReport(s as Session) as Void {
        var p = phone;
        message = p != null ? p.openReport(s) : NO_PHONE;
    }

    //! The list edited on the phone. A wrong one is refused as a whole.
    function receiveExercises(text as String) as Void {
        var items = Custom.fromPhone(text, workout.filePlans, Custom.load());
        if (items == null) { message = "Bad list"; return; }
        if (!workout.setCustom(items, Time.now().value())) { message = NO_SPACE; return; }
        message = "Exercises: " + items.size();
        feedback = ACTION;
        var o = overlay;
        if (o != null && o.level == NEXT) { openNext(); }
    }

    //! Shows the summary with the button that ends the workout.
    private function openFinish(now as Number) as Void {
        workout.saveSet(now);
        if (workout.active.sets.size() == 0) { message = NO_SETS; }
        else { overlay = new Overlay(SUMMARY, workout.active, 0, 0); }
    }

    //! Closes the session shown in the summary and prepares the next plan.
    private function finish(o as Overlay, now as Number) as Void {
        if (!workout.newSession(now, workout.nextPlan())) { message = NO_SPACE; return; }
        history.reset();
        history.suggestWeights();
        workout.isOpen = false;
        o.justFinished = true;
        message = SAVED;
        feedback = ACTION;
    }

    //! Returns to training on the given exercise. A running set always wins.
    private function train(exercise as Number, now as Number) as Void {
        if (!workout.choose(exercise, now)) { message = FINISH_FIRST; }
        overlay = null;
    }

    //! Exercise -1 selects the summary row of an old session.
    private function openExercises(session as Session, exercise as Number) as Void {
        var o = new Overlay(EXERCISES, session, exercise, 0);
        var listed = exercisesOn(o);
        o.pos = exercise < 0 ? 0 : actionCount(o) + workout.clamp(listed.indexOf(exercise), listed.size() - 1);
        overlay = o;
    }

    //! What to do next: selects the following exercise of the plan, or the end when the plan is done.
    private function openNext() as Void {
        var s = workout.active;
        var o = new Overlay(NEXT, s, 0, 0);
        var listed = exercisesOn(o);
        var above = actionCount(o);
        o.pos = listed.size() == 0 || listed[0] >= s.extraFrom ? above - 1 : above;
        for (var i = 0; i < listed.size(); i++) {
            if (listed[i] > s.slots[s.current] && listed[i] < s.extraFrom) { o.pos = above + i; break; }
        }
        overlay = o;
    }

    //! Rows that do something, above the exercises, sets or plans of a list. The lists grow, so these stay at the top.
    private function actionsOn(o as Overlay) as Array<String> {
        var s = o.session;
        var isActive = s.id == workout.active.id;
        if (o.level == CONFIRM_NEW) { return ["Back"] as Array<String>; }
        if (o.level == EXERCISES && !isActive) { return [SUMMARY_ROW, COMPARE_ROW, "Delete session"] as Array<String>; }
        if (o.level == NEXT) {
            return (s.trained().size() > 0 ? [PHONE_ROW, DONE_ROW, FINISH_ROW] : [PHONE_ROW, FINISH_ROW]) as Array<String>;
        }
        if (o.level == SETS && isActive) {
            var go = o.exercise != s.current ? "Go here" : (workout.mode() == LIVE ? "Back to set" : "Continue");
            return [go, "One-handed"] as Array<String>;
        }
        return [] as Array<String>;
    }

    //! How many rows are above the line that separates actions from the things listed below. Zero means no line.
    function actionCount(o as Overlay) as Number {
        if (o.level == SESSIONS) { return _sessionList.size() - (_ids.size() - 1); }
        return o.level == DIAGNOSTICS ? 2 : actionsOn(o).size();
    }

    //! Exercises shown on a list: all of the active session, or only the ones that fit the list.
    private function exercisesOn(o as Overlay) as Array<Number> {
        var trained = o.session.trained();
        if (o.level == DONE || (o.level == EXERCISES && o.session.id != workout.active.id)) { return trained; }
        var result = [] as Array<Number>;
        for (var i = 0; i < o.session.exerciseIds.size(); i++) {
            if (o.level == EXERCISES || !o.session.isCovered(i)) { result.add(i); }
        }
        return result;
    }

    //! Null selects the row for a new session.
    private function openSessions(id as Number?) as Void {
        _ids = Store.ids();
        _sessionRows = {} as Dictionary<Number, Row>;
        _sessionList = (workout.isOpen ? [0, ROW_FINISH, ROW_NEW] : [ROW_NEW]) as Array<Number>;
        _sessionList.addAll([ROW_PHONE, ROW_DIAGNOSTICS, ROW_EXIT] as Array<Number>);
        for (var i = 1; i < _ids.size(); i++) { _sessionList.add(i); }
        var pos = _sessionList.indexOf(id == null ? ROW_NEW : _ids.indexOf(id));
        overlay = new Overlay(SESSIONS, workout.active, 0, pos < 0 ? 0 : pos);
    }

    function title(o as Overlay) as String {
        if (o.level == SESSIONS) { return "SESSIONS"; }
        if (o.level == EXERCISES) { return "EXERCISES"; }
        if (o.level == CONFIRM_NEW) { return "NEW SESSION"; }
        if (o.level == CONFIRM_DELETE) { return "DELETE " + Format.day(o.session.sets[0].startedAt).toUpper() + "?"; }
        if (o.level == NEXT) { return "WHAT NEXT?"; }
        if (o.level == DONE) { return "DONE"; }
        if (o.level == SHORT) { return "SHORT ACTIVITY"; }
        if (o.level == DIAGNOSTICS) { return "READING / RESULT"; }
        return o.session.exerciseNames[o.exercise];
    }

    function rowCount(o as Overlay) as Number {
        if (o.level == SESSIONS) { return _sessionList.size(); }
        if (o.level == EXERCISES || o.level == NEXT || o.level == DONE) { return actionCount(o) + exercisesOn(o).size(); }
        if (o.level == CONFIRM_DELETE || o.level == SHORT) { return 2; }
        if (o.level == CONFIRM_NEW) { return workout.plans.size() + 1; }
        if (o.level == SUMMARY) { return o.session.trained().size() + 1; }
        if (o.level == DIAGNOSTICS) { return o.session.sets.size() + 2; }
        var count = o.session.ordersFor(o.exercise).size();
        return o.session.id == workout.active.id ? actionCount(o) + count : (count == 0 ? 1 : count);
    }

    function row(o as Overlay, i as Number) as Row {
        if (o.level == SESSIONS) {
            var entry = _sessionList[i];
            if (entry >= 0) { return sessionRow(entry); }
            return new Row((["+ New session", FINISH_ROW, "Diagnostics", "Exit", "My exercises"] as Array<String>)[-1 - entry], "", false);
        }
        if (o.level == CONFIRM_NEW) {
            return new Row(i == 0 ? "Back" : workout.plans[i - 1]["name"] as String, "", false);
        }
        if (o.level == SHORT) { return new Row(i == 0 ? "Save to Garmin" : "Do not save", "", false); }
        var s = o.session;
        if (o.level == DIAGNOSTICS) { return diagnosticsRow(s, i); }
        var isActive = s.id == workout.active.id;
        if (o.level == CONFIRM_DELETE) { return new Row(i == 0 ? "Back" : "Delete", "", false); }
        var actions = actionsOn(o);
        if (i < actions.size()) {
            if (o.level != SETS) { return new Row(actions[i], !actions[i].equals(COMPARE_ROW) ? "" : (s.isSkipped ? "NO" : "YES"), false); }
            return i == 0 ? new Row(actions[i], "", o.exercise == s.current) : new Row(actions[i], s.oneHanded[o.exercise] ? "YES" : "NO", false);
        }
        var n = i - actions.size();
        if (o.level == EXERCISES || o.level == NEXT || o.level == DONE) {
            var exercise = exercisesOn(o)[n];
            var detail = o.level != NEXT ? s.ordersFor(exercise).size().toString() : (exercise < s.extraFrom ? "" : "+");
            return new Row(s.exerciseNames[exercise], detail, isActive && exercise == s.current);
        }
        var orders = s.ordersFor(o.exercise);
        if (orders.size() == 0) { return new Row("No sets", "", false); }
        var item = s.sets[orders[n] - 1];
        return new Row(Format.kg(item.steps) + " kg × " + Format.reps(item), "S" + (n + 1), false);
    }

    //! Compares the reading with the corrected result, newest set first.
    private function diagnosticsRow(s as Session, i as Number) as Row {
        if (i == 0) { return new Row("Motion log", motion.diagnostics ? "ON" : "OFF", false); }
        if (i == 1) {
            var exact = 0;
            for (var n = 0; n < s.sets.size(); n++) {
                var pair = s.sets[n].reading();
                if (pair[0] == pair[1]) { exact++; }
            }
            return new Row("Exact", exact + " of " + s.sets.size(), false);
        }
        var item = s.sets[s.sets.size() + 1 - i];
        var pair = item.reading();
        var detected = pair[0];
        return new Row(s.exerciseNames[item.exercise], (detected == null ? "--" : detected.toString()) + " / " + pair[1], false);
    }

    //! Results of the set with the same number in the last two sessions with this exercise.
    function previousResults() as Array<String> {
        var s = workout.active;
        var id = s.exerciseIds[s.current];
        var isOneHanded = s.oneHanded[s.current];
        var index = s.setsOf(id, isOneHanded).size();
        var older = history.before(s, id, isOneHanded);
        var lines = [] as Array<String>;
        for (var i = 0; i < older.size(); i++) {
            var sets = older[i].setsOf(id, isOneHanded);
            lines.add(Format.day(older[i].sets[0].startedAt) + "  " + (index < sets.size() ? Format.result(sets[index]) : "-"));
        }
        return lines;
    }

    //! Only visible sessions are read from storage, and each one only once per visit.
    private function sessionRow(i as Number) as Row {
        var cached = _sessionRows[_ids[i]];
        if (cached != null) { return cached; }
        var s = workout.session(_ids[i]);
        var result = new Row("Read error", "", false);
        if (s != null && i == 0) { result = new Row(s.name, "Now", false); }
        else if (s != null) {
            var detail = Format.day(s.sets[0].startedAt) + " · " + s.sets.size();
            result = new Row(s.name, s.isSkipped ? "(" + detail + ")" : detail, false);
        }
        _sessionRows.put(_ids[i], result);
        return result;
    }
}

module Format {
    const MONTHS = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"] as Array<String>;

    //! Quarters of a kilogram to text without rounding: 325 gives "81.25".
    function kg(quarters as Number) as String {
        return (quarters / 4).toString() + (["", ".25", ".5", ".75"] as Array<String>)[quarters % 4];
    }

    function result(s as WorkSet) as String {
        return kg(s.steps) + " × " + reps(s);
    }

    //! "8" for a normal set, "R5 L6" for a one-handed one.
    function reps(s as WorkSet) as String {
        var l = s.left;
        return s.hand == BOTH ? s.reps.toString() : "R" + s.reps + " L" + (l == null ? 0 : l);
    }

    //! Whole kilograms with a comma between thousands.
    function thousands(value as Number) as String {
        return value < 1000 ? value.toString() : (value / 1000) + "," + (value % 1000).format("%03d");
    }

    function clock(seconds as Number) as String {
        if (seconds >= 3600) {
            return Lang.format("$1$:$2$:$3$", [seconds / 3600, (seconds / 60 % 60).format("%02d"), (seconds % 60).format("%02d")]);
        }
        return (seconds / 60).format("%02d") + ":" + (seconds % 60).format("%02d");
    }

    function day(epoch as Number) as String {
        var info = Time.Gregorian.info(new Time.Moment(epoch), Time.FORMAT_SHORT);
        // Own names: the Gregorian ones follow the watch language.
        return info.day + " " + MONTHS[(info.month as Number) - 1];
    }
}
