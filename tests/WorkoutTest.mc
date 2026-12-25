import Toybox.Application;
import Toybox.Lang;
import Toybox.Test;

(:test)
module Fixture {
    const T0 = 1800000000;

    function plan() as Dictionary {
        return {
            "version" => 1, "name" => "Push A",
            "exercises" => [
                { "id" => "bench", "name" => "Bench press", "startKg" => 80 },
                { "id" => "incline", "name" => "Incline dumbbells", "startKg" => 32.5 },
                { "id" => "ohp", "name" => "OHP" }
            ]
        } as Dictionary;
    }

    function clean() as Workout {
        Application.Storage.clearValues();
        var w = new Workout(plan(), T0);
        w.isOpen = true;                           // as if the user had started a session
        return w;
    }

    //! Does one set up to the review screen.
    function perform(w as Workout, detected as Number?, at as Number) as Void {
        Test.assert(w.startSet(at));
        if (detected != null) { w.setDetected(detected); }
        Test.assert(w.finishSet(at + 30));
    }

    function row(s as Session, order as Number) as String {
        return s.sets[order - 1].pack().toString();
    }
}

(:test)
function acceptanceScenario(logger as Logger) as Boolean {
    var t = Fixture.T0;
    var w = Fixture.clean();
    Fixture.perform(w, 7, t + 10);                 // bench 80 x 7, corrected to 8
    w.adjust(1);
    Test.assert(w.saveSet(t + 45));
    w.adjust(-15);                                 // 76.25
    Fixture.perform(w, 9, t + 100);
    Test.assert(w.saveSet(t + 140));
    Test.assert(w.choose(2, t + 150));             // dumbbells are busy
    w.adjust(180);                                 // 45
    Fixture.perform(w, 6, t + 200);
    Test.assert(w.saveSet(t + 240));
    Test.assert(w.choose(0, t + 250));
    Test.assert(w.editSet(w.active.id, 1, 325, 8, 0, t + 260)); // 81.25

    Test.assertEqual(w.active.ordersFor(0).size() + 1, 3);
    Test.assertEqual(w.active.weights[0], 305);     // hint is still the last used weight

    var firstId = w.active.id;
    w = new Workout(Fixture.plan(), t + 300);      // restart
    var s = w.active;
    Test.assertEqual(s.id, firstId);
    Test.assertEqual(s.current, 0);
    Test.assertEqual(s.sets.size(), 3);
    Test.assertEqualMessage(Fixture.row(s, 1), [0, 325, 8, 7, t + 10, t + 40].toString(), "set 1");
    Test.assertEqualMessage(Fixture.row(s, 2), [0, 305, 9, 9, t + 100, t + 130].toString(), "set 2");
    Test.assertEqualMessage(Fixture.row(s, 3), [2, 180, 6, 6, t + 200, t + 230].toString(), "set 3");

    Test.assert(w.newSession(t + 400, 0));
    Test.assert(w.active.isEmpty());
    w = new Workout(Fixture.plan(), t + 500);
    var ids = Store.ids();
    Test.assertEqual(ids.size(), 2);
    Test.assertEqual(ids[1], firstId);
    Test.assertEqual((w.session(firstId) as Session).sets.size(), 3);
    return true;
}

(:test)
function eachActionSavesOnce(logger as Logger) as Boolean {
    var t = Fixture.T0;
    var w = Fixture.clean();
    Test.assert(!w.saveSet(t));
    Test.assert(!w.finishSet(t));
    Fixture.perform(w, 5, t);
    Test.assert(!w.startSet(t + 31));
    Test.assert(!w.finishSet(t + 31));
    Test.assert(w.saveSet(t + 32));
    Test.assert(!w.saveSet(t + 32));
    Test.assertEqual(w.active.current, 0);
    Test.assertEqual(w.active.sets.size(), 1);
    return true;
}

(:test)
function runningSetBlocksSwitching(logger as Logger) as Boolean {
    var t = Fixture.T0;
    var w = Fixture.clean();
    w.startSet(t);
    w.setDetected(4);
    Test.assert(!w.choose(1, t + 5));
    Test.assert(!w.newSession(t + 5, 0));
    w.adjust(3);
    var d = w.active.draft as WorkSet;
    Test.assertEqual(w.mode(), LIVE);
    Test.assertEqual(d.exercise, 0);
    Test.assertEqual(d.reps, 4);
    Test.assertEqual(d.steps, 320);
    return true;
}

(:test)
function editDuringSetKeepsCounter(logger as Logger) as Boolean {
    var t = Fixture.T0;
    var w = Fixture.clean();
    Fixture.perform(w, 5, t);
    w.saveSet(t + 31);
    w.startSet(t + 60);
    w.setDetected(3);
    Test.assert(w.editSet(w.active.id, 1, 300, 6, 0, t + 65));
    Test.assert(!w.editSet(w.active.id, 2, 300, 6, 0, t + 65)); // the running set is not saved yet
    Test.assertEqual(w.mode(), LIVE);
    Test.assertEqual((w.active.draft as WorkSet).reps, 3);
    return true;
}

(:test)
function reviewSurvivesBrowsingAndRestart(logger as Logger) as Boolean {
    var t = Fixture.T0;
    var w = Fixture.clean();
    Fixture.perform(w, 7, t);
    w.adjust(2);
    Test.assert(w.choose(0, t + 35));              // "continue" must not save the set
    Test.assertEqual(w.mode(), REVIEW);
    w.save(t + 40);                                // app closed by the user
    w = new Workout(Fixture.plan(), t + 90);
    var d = w.active.draft as WorkSet;
    Test.assertEqual(w.mode(), REVIEW);
    Test.assertEqual(d.reps, 9);
    Test.assertEqual(d.detected as Number, 7);
    Test.assertEqual(d.endedAt as Number, t + 30);
    Test.assert(w.choose(1, t + 95));              // another exercise saves it
    Test.assertEqual(w.active.sets.size(), 1);
    return true;
}

(:test)
function interruptedSetReturnsToReview(logger as Logger) as Boolean {
    var t = Fixture.T0;
    var w = Fixture.clean();
    w.startSet(t);
    w.setDetected(4);
    w.save(t + 12);
    w = new Workout(Fixture.plan(), t + 900);
    var d = w.active.draft as WorkSet;
    Test.assertEqual(w.mode(), REVIEW);
    Test.assertEqual(d.reps, 4);
    Test.assertEqual(d.endedAt as Number, t + 12);
    return true;
}

(:test)
function missingReadingStaysNull(logger as Logger) as Boolean {
    var t = Fixture.T0;
    var w = Fixture.clean();
    Fixture.perform(w, null, t);
    w.adjust(10);
    w.saveSet(t + 35);
    var s = new Workout(Fixture.plan(), t + 40).active;
    Test.assertEqualMessage(Fixture.row(s, 1), [0, 320, 10, null, t, t + 30].toString(), "null reading");
    return true;
}

(:test)
function historyEditLeavesActiveAlone(logger as Logger) as Boolean {
    var t = Fixture.T0;
    var w = Fixture.clean();
    Fixture.perform(w, 5, t);
    var oldId = w.active.id;
    Test.assert(w.newSession(t + 50, 0));             // set under review is saved first
    Test.assert(w.editSet(oldId, 1, 350, 6, 0, t + 60));
    Test.assert(w.active.isEmpty());
    var old = w.session(oldId) as Session;
    Test.assertEqualMessage(Fixture.row(old, 1), [0, 350, 6, 5, t, t + 30].toString(), "history");
    return true;
}

(:test)
function emptySessionsAreNotArchived(logger as Logger) as Boolean {
    var t = Fixture.T0;
    var w = Fixture.clean();
    var firstId = w.active.id;
    Test.assert(w.newSession(t, 0));                  // same second
    Test.assert(w.newSession(t + 5, 0));
    Test.assertEqual(Store.ids().size(), 1);
    Test.assert(w.active.id != firstId);
    Test.assert(Store.load(firstId) == null);
    Test.assert(Store.load(w.active.id) != null);
    return true;
}

(:test)
function changedPlanWaitsForNewSession(logger as Logger) as Boolean {
    var t = Fixture.T0;
    var other = Fixture.plan();
    other.put("name", "Pull A");
    Fixture.clean();
    var w = new Workout(other, t + 10);
    Test.assertEqual(w.active.name, "Pull A");     // nothing recorded yet
    Fixture.perform(w, 5, t + 20);
    w = new Workout(Fixture.plan(), t + 60);
    Test.assertEqual(w.active.name, "Pull A");
    w.newSession(t + 70, 0);
    Test.assertEqual(w.active.name, "Push A");
    return true;
}

(:test)
function limitsAreRespected(logger as Logger) as Boolean {
    var t = Fixture.T0;
    var w = Fixture.clean();
    w.adjust(-1000);
    Test.assertEqual(w.active.weights[0], 0);
    w.adjust(5000);
    Test.assertEqual(w.active.weights[0], Plan.MAX_STEPS);
    Fixture.perform(w, null, t);
    w.adjust(-1);
    Test.assertEqual((w.active.draft as WorkSet).reps, 0);
    return true;
}

(:test)
function bundledPlanIsValid(logger as Logger) as Boolean {
    var problem = Plan.problem(Application.loadResource(Rez.JsonData.Plan) as Object);
    if (problem != null) { logger.error("plan.json: " + problem); }
    return problem == null;
}

(:test)
function badPlansAreRejected(logger as Logger) as Boolean {
    Test.assert(Plan.problem(Fixture.plan()) == null);
    Test.assert(Plan.problem(null) != null);
    Test.assert(Plan.problem({ "version" => 1, "name" => "x", "exercises" => [] }) != null);
    var bad = [
        { "id" => "bench", "name" => "Duplicate" }, { "id" => "x", "name" => "  " }, { "name" => "No id" },
        { "id" => "x", "name" => "x", "startKg" => 81.1 }, { "id" => "x", "name" => "x", "startKg" => -1.25 },
        { "id" => "x", "name" => "x", "startKg" => 1000 }, { "id" => "x", "name" => "x", "startKg" => "80" }
    ] as Array<Object>;
    for (var i = 0; i < bad.size(); i++) {
        var plan = Fixture.plan();
        (plan["exercises"] as Array<Object>).add(bad[i]);
        Test.assertMessage(Plan.problem(plan) != null, "accepted bad plan " + i);
    }
    Test.assertEqual(Plan.toSteps(998.75) as Number, 3995);
    Test.assertEqual(Plan.toKg(325), 81.25);
    return true;
}

(:test)
function fullStorageLosesNothing(logger as Logger) as Boolean {
    var t = Fixture.T0;
    var w = Fixture.clean();
    Fixture.perform(w, 5, t);
    var chunk = "0123456789abcdef";
    while (chunk.length() < 16384) { chunk += chunk; }
    var n = 0;
    while (n < 2000 && Store.put("fill" + n, chunk)) { n++; }
    while (chunk.length() > 16) {
        chunk = chunk.substring(0, chunk.length() / 2) as String;
        if (Store.put("tail" + chunk.length(), chunk)) { n++; }
    }
    logger.debug("chunks stored: " + n);
    for (var i = 0; i < 40; i++) { w.active.sets.add(new WorkSet(0, 320, t)); }
    var firstId = w.active.id;
    var refused = !w.newSession(t + 50, 0);
    Application.Storage.clearValues();
    Test.assert(refused);
    Test.assert(w.saveFailed);
    Test.assertEqual(w.active.id, firstId);
    Test.assertEqual(w.active.sets.size(), 41);    // the set under review is kept too
    Test.assert(w.save(t + 60));
    return true;
}

(:test)
function oldWeightsAreConvertedOnce(logger as Logger) as Boolean {
    var t = Fixture.T0;
    Application.Storage.clearValues();
    Store.saveIds([t, t - 100] as Array<Number>);
    for (var i = 0; i < 2; i++) {
        Application.Storage.setValue("s" + (t - i * 100), {
            "v" => 1, "id" => t - i * 100, "name" => "Push A", "ids" => ["bench", "ohp"], "names" => ["Ławka", "OHP"],
            "start" => [64, 0], "weights" => [61, 36], "current" => 0,
            "sets" => [[0, 65, 8, 7, t, t + 30], [1, 36, 6, null, t + 60, t + 90]],
            "draft" => [0, 61, 9, 9, t + 100, t + 130], "savedAt" => t + 130
        } as Dictionary<Application.Storage.KeyType, Application.Storage.ValueType>);
    }
    for (var restart = 0; restart < 3; restart++) {
        var w = new Workout(Fixture.plan(), t + 200);
        w.save(t + 200);
        Test.assertEqual(w.active.exerciseNames[0], "Ławka"); // non-ASCII names survive storage
        Test.assertEqual(w.active.weights.toString(), [305, 180].toString());
        Test.assertEqual(w.active.startSteps.toString(), [320, 0].toString());
        Test.assertEqual((w.active.draft as WorkSet).steps, 305);
        Test.assertEqual(Fixture.row(w.active, 1), [0, 325, 8, 7, t, t + 30].toString());
        Test.assertEqual(Fixture.row(w.session(t - 100) as Session, 2), [1, 180, 6, null, t + 60, t + 90].toString());
    }
    return true;
}
