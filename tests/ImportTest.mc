import Toybox.Application;
import Toybox.Lang;
import Toybox.Test;

(:test)
function bundledHistoryIsImportedOnce(logger as Logger) as Boolean {
    var t = Fixture.T0;                            // later than the imported days
    Application.Storage.clearValues();
    var plan = Application.loadResource(Rez.JsonData.Plan) as Dictionary;
    var raw = Application.loadResource(Rez.JsonData.History) as Dictionary;
    var w = new Workout(plan, t);
    var activeId = w.active.id;
    Test.assert(Import.run(raw, w));
    var ids = Store.ids();
    Test.assertEqual(ids.size(), 10);
    Test.assertEqual(ids[0], activeId);
    var upper = w.session(ids[1]) as Session;
    var lower = w.session(ids[2]) as Session;
    var counts = "";
    for (var i = 1; i < ids.size(); i++) {
        var s = w.session(ids[i]) as Session;
        counts += Format.day(s.id) + s.name + s.sets.size() + " ";
    }
    logger.debug(counts);
    Test.assertEqual(counts, "24.12Upper34 23.12Lower17 21.12Upper31 17.12Upper31 16.12Lower17 14.12Upper31 13.12Lower17 10.12Upper31 09.12Lower17 ");
    Test.assertEqual(upper.name + upper.sets.size(), "Upper34");
    Test.assertEqual(lower.name + lower.sets.size(), "Lower17");
    Test.assertEqual(Format.result(upper.setsOf("cuffed-triceps", true)[1]), "20 × P7 L9");
    Test.assertEqual(Format.result(lower.setsOf("leg-curl", false)[2]), "42,5 × 6");
    Test.assertEqual(Format.day(upper.id) + " " + Format.day(lower.id), "24.12 23.12");
    Test.assertEqual(upper.minutes(), 0);

    w = new Workout(plan, t + 100);                // restart
    Test.assert(Import.run(raw, w));
    Test.assertEqual(Store.ids().toString(), ids.toString());
    Test.assertEqual(w.active.id, activeId);
    var nav = new Navigator(w);
    Test.assertEqual(nav.previousResults().toString(), ["24.12  52,5 × 6", "21.12  52,5 × 5"].toString());
    return true;
}

(:test)
function listedSessionsAreRemovedOnce(logger as Logger) as Boolean {
    var t = Fixture.T0;
    var nav = TwoPlans.clean();
    TwoPlans.add(nav, 320, 8, t);
    var id = nav.workout.active.id;
    var raw = { "remove" => [id, 123], "sessions" => [] } as Dictionary;
    Import.run(raw, nav.workout);                  // never the active one
    Test.assertEqual(nav.workout.active.id, id);
    Test.assertEqual(nav.workout.active.sets.size(), 1);
    TwoPlans.finish(nav, t + 100);
    Import.run(raw, nav.workout);
    Test.assertEqual(Store.ids().size(), 1);
    Test.assert(Store.load(id) == null);
    return true;
}

(:test)
function appStartsWithSessions(logger as Logger) as Boolean {
    var t = Fixture.T0;
    Application.Storage.clearValues();
    var nav = new Navigator(new Workout(TwoPlans.plans(), t));
    nav.openHome();
    Test.assertEqual(WithExtras.titles(nav), ">+ Nowa sesja,Diagnostyka,Wyjdź");
    Buttons.press(nav, "M", t);                    // no workout to go back to
    Test.assertEqual((nav.overlay as Overlay).level, SESSIONS);
    Buttons.press(nav, "G", t + 1);
    Test.assertEqual(Buttons.selected(nav), "NOWA SESJA|Upper|");
    Buttons.press(nav, "G", t + 2);
    Test.assert(nav.overlay == null);

    nav = new Navigator(new Workout(TwoPlans.plans(), t + 10)); // nothing recorded, so no session
    nav.openHome();
    Test.assertEqual(WithExtras.titles(nav), ">+ Nowa sesja,Diagnostyka,Wyjdź");
    Buttons.press(nav, "GGGG++G", t + 20);
    nav = new Navigator(new Workout(TwoPlans.plans(), t + 40)); // an unfinished one is first
    nav.openHome();
    Test.assertEqual(WithExtras.titles(nav), ">UpperTeraz,Zakończ trening,+ Nowa sesja,Diagnostyka,Wyjdź");
    Buttons.press(nav, "G", t + 41);
    Test.assert(nav.overlay == null);
    TwoPlans.finish(nav, t + 50);
    Test.assertEqual(WithExtras.titles(nav), ">+ Nowa sesja,Upper" + Format.day(t) + " · 1,Diagnostyka,Wyjdź");
    Buttons.press(nav, "G", t + 60);
    Test.assertEqual(Buttons.selected(nav), "NOWA SESJA|Lower|");
    Buttons.press(nav, "BB", t + 61);
    Test.assert(nav.exitRequested);
    return true;
}

(:test)
function importKeepsOrderAndRejectsMistakes(logger as Logger) as Boolean {
    Test.assertEqual(Import.insert([50, 90, 70, 20] as Array<Number>, 60).toString(), [50, 90, 70, 60, 20].toString());
    Test.assertEqual(Import.insert([50] as Array<Number>, 60).toString(), [50, 60].toString());
    var w = Fixture.clean();
    var bad = { "sessions" => [{ "startedAt" => 5, "plan" => "Push A", "exercises" => [{ "id" => "brak", "sets" => [[10, 5]] }] }] };
    Test.assert(!Import.run(bad as Dictionary, w));
    Test.assertEqual(Store.ids().size(), 1);
    return true;
}
