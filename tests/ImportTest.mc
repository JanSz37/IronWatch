import Toybox.Application;
import Toybox.Lang;
import Toybox.Test;

(:test)
module Steps {
    //! Runs all steps at once. The app does one per second.
    function runAll(raw as Dictionary, workout as Workout) as Boolean {
        var importer = new Import(raw, workout);
        while (importer.step()) { }
        return importer.isComplete;
    }
}

(:test)
function bundledHistoryImportsCompletely(logger as Logger) as Boolean {
    Application.Storage.clearValues();
    var w = new Workout(Application.loadResource(Rez.JsonData.Plan) as Dictionary, Fixture.T0);
    var raw = Application.loadResource(Rez.JsonData.History) as Dictionary;
    Test.assert(Steps.runAll(raw, w));
    Test.assertEqual(Store.ids().size(), (raw["sessions"] as Array).size() + 1);
    return true;
}

(:test)
function historyIsImportedOnce(logger as Logger) as Boolean {
    var t = Fixture.T0;                            // later than the imported days
    var day = 1796799240;                          // 9 Dec
    var plan = { "version" => 1, "plans" => [
        { "name" => "Upper", "exercises" => [
            { "id" => "bench", "name" => "Bench", "startKg" => 80 },
            { "id" => "triceps", "name" => "Triceps", "oneHanded" => true }] },
        { "name" => "Lower", "exercises" => [{ "id" => "squat", "name" => "Squat" }] }
    ] } as Dictionary;
    var raw = { "sessions" => [                    // not in date order
        { "startedAt" => day + 86400, "plan" => "Upper", "exercises" => [{ "id" => "bench", "sets" => [[75, 5]] }] },
        { "startedAt" => day + 2 * 86400, "plan" => "Upper", "exercises" => [
            { "id" => "bench", "sets" => [[77.5, 6], [70, 8]] },
            { "id" => "triceps", "sets" => [[22.5, 4, 5], [20, 7, 9]] }] },
        { "startedAt" => day, "plan" => "Lower", "exercises" => [{ "id" => "squat", "sets" => [[100, 6], [90, 5], [42.5, 6]] }] }
    ] } as Dictionary;
    Application.Storage.clearValues();
    var w = new Workout(plan, t);
    var activeId = w.active.id;
    Test.assert(Steps.runAll(raw, w));
    var ids = Store.ids();
    Test.assertEqual(ids.size(), 4);
    Test.assertEqual(ids[0], activeId);
    var counts = "";
    for (var i = 1; i < ids.size(); i++) {
        var s = w.session(ids[i]) as Session;
        counts += Format.day(s.id) + s.name + s.sets.size() + " ";
    }
    logger.debug(counts);
    Test.assertEqual(counts, "11 DecUpper4 10 DecUpper1 9 DecLower3 ");
    var upper = w.session(ids[1]) as Session;
    var lower = w.session(ids[3]) as Session;
    Test.assertEqual(Format.result(upper.setsOf("triceps", true)[1]), "20 × R7 L9");
    Test.assertEqual(Format.result(lower.setsOf("squat", false)[2]), "42.5 × 6");
    Test.assertEqual(upper.minutes(), 0);

    w = new Workout(plan, t + 100);                // restart
    Test.assert(Steps.runAll(raw, w));
    Test.assertEqual(Store.ids().toString(), ids.toString());
    Test.assertEqual(w.active.id, activeId);
    var nav = new Navigator(w);
    Test.assertEqual(nav.previousResults().toString(), ["11 Dec  77.5 × 6", "10 Dec  75 × 5"].toString());
    return true;
}

(:test)
function listedSessionsAreRemovedOnce(logger as Logger) as Boolean {
    var t = Fixture.T0;
    var nav = TwoPlans.clean();
    TwoPlans.add(nav, 320, 8, t);
    var id = nav.workout.active.id;
    var raw = { "remove" => [id, 123], "sessions" => [] } as Dictionary;
    Steps.runAll(raw, nav.workout);                  // never the active one
    Test.assertEqual(nav.workout.active.id, id);
    Test.assertEqual(nav.workout.active.sets.size(), 1);
    TwoPlans.finish(nav, t + 100);
    Steps.runAll(raw, nav.workout);
    Test.assertEqual(Store.ids().size(), 1);
    Test.assert(Store.load(id) == null);

    var past = { "sessions" => [{ "startedAt" => 5000, "plan" => "Upper", "exercises" => [{ "id" => "bench", "sets" => [[75, 5]] }] }] };
    Test.assert(Steps.runAll(past as Dictionary, nav.workout));
    Test.assertEqual(Store.ids().size(), 2);
    past.put("remove", [5000]);                    // imported sessions can be removed too, and stay away
    Steps.runAll(past as Dictionary, nav.workout);
    Steps.runAll(past as Dictionary, nav.workout);
    Test.assertEqual(Store.ids().size(), 1);
    Test.assert(Steps.runAll({} as Dictionary, nav.workout));
    return true;
}

(:test)
function appStartsWithSessions(logger as Logger) as Boolean {
    var t = Fixture.T0;
    Application.Storage.clearValues();
    var nav = new Navigator(new Workout(TwoPlans.plans(), t));
    nav.openHome();
    Test.assertEqual(WithExtras.titles(nav), ">+ New session,My exercises,Diagnostics,Exit");
    Buttons.press(nav, "M", t);                    // no workout to go back to
    Test.assertEqual((nav.overlay as Overlay).level, SESSIONS);
    Buttons.press(nav, "G", t + 1);
    Test.assertEqual(Buttons.selected(nav), "NEW SESSION|Upper|");
    Buttons.press(nav, "G", t + 2);
    Test.assert(nav.overlay == null);

    nav = new Navigator(new Workout(TwoPlans.plans(), t + 10)); // nothing recorded, so no session
    nav.openHome();
    Test.assertEqual(WithExtras.titles(nav), ">+ New session,My exercises,Diagnostics,Exit");
    Buttons.press(nav, "GGGG++G", t + 20);
    nav = new Navigator(new Workout(TwoPlans.plans(), t + 40)); // an unfinished one is first
    nav.openHome();
    Test.assertEqual(WithExtras.titles(nav), ">UpperNow,Finish workout,+ New session,My exercises,Diagnostics,Exit");
    Buttons.press(nav, "G", t + 41);
    Test.assert(nav.overlay == null);
    TwoPlans.finish(nav, t + 50);
    Test.assertEqual(WithExtras.titles(nav), ">+ New session,My exercises,Diagnostics,Exit,Upper" + Format.day(t) + " · 1");
    Buttons.press(nav, "G", t + 60);
    Test.assertEqual(Buttons.selected(nav), "NEW SESSION|Lower|");
    Buttons.press(nav, "BB", t + 61);
    Test.assert(nav.exitRequested);
    return true;
}

(:test)
function importKeepsOrderAndRejectsMistakes(logger as Logger) as Boolean {
    Test.assertEqual(Import.insert([50, 90, 70, 20] as Array<Number>, 60).toString(), [50, 90, 70, 60, 20].toString());
    Test.assertEqual(Import.insert([50] as Array<Number>, 60).toString(), [50, 60].toString());
    var w = Fixture.clean();
    var bad = { "sessions" => [{ "startedAt" => 5, "plan" => "Push A", "exercises" => [{ "id" => "none", "sets" => [[10, 5]] }] }] };
    Test.assert(!Steps.runAll(bad as Dictionary, w));
    Test.assertEqual(Store.ids().size(), 1);
    return true;
}

(:test)
function importWorksInTheBackground(logger as Logger) as Boolean {
    var t = Fixture.T0;
    var nav = TwoPlans.clean();
    TwoPlans.add(nav, 320, 8, t);
    TwoPlans.finish(nav, t + 100);
    Buttons.press(nav, "----", t + 110);           // the recorded session is selected
    var row = Buttons.selected(nav);
    var sets = [{ "id" => "bench", "sets" => [[75, 5]] }];
    nav.importer = new Import({ "sessions" => [
        { "startedAt" => t - 2000, "plan" => "Upper", "exercises" => sets },
        { "startedAt" => t + 50, "plan" => "Upper", "exercises" => sets }] } as Dictionary, nav.workout);
    nav.tick();
    Test.assertEqual(Store.ids().size(), 3);       // one per call
    nav.tick();
    Test.assertEqual(Store.ids().size(), 4);
    Test.assertEqual(Buttons.selected(nav), row);  // the selection does not jump
    nav.tick();
    Test.assert(nav.importer == null);
    return true;
}
