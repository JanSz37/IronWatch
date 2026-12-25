import Toybox.Application;
import Toybox.Lang;
import Toybox.Test;

(:test)
module TwoPlans {
    const DAY = 86400;

    function plans() as Dictionary {
        return { "version" => 1, "plans" => [
            { "name" => "Upper", "exercises" => [
                { "id" => "bench", "name" => "Ławka", "startKg" => 80 }, { "id" => "ohp", "name" => "OHP", "startKg" => 45 }] },
            { "name" => "Lower", "exercises" => [
                { "id" => "squat", "name" => "Przysiad", "startKg" => 100 }, { "id" => "ohp", "name" => "OHP", "startKg" => 40 }] }
        ] } as Dictionary;
    }

    function clean() as Navigator {
        Application.Storage.clearValues();
        return new Navigator(new Workout(plans(), Fixture.T0));
    }

    //! Saves one set of the current exercise. Takes one minute.
    function add(nav as Navigator, steps as Number, reps as Number, at as Number) as Void {
        var s = nav.workout.active;
        s.weights[s.current] = steps;
        nav.workout.startSet(at);
        nav.workout.finishSet(at + 60);
        nav.workout.adjust(reps);
        nav.workout.commitAndRepeat(at + 61);
    }

    //! Opens the sessions list and presses START on the row with this title.
    function pick(nav as Navigator, title as String, at as Number) as Void {
        nav.overlay = null;
        Buttons.press(nav, "MB", at);
        var o = nav.overlay as Overlay;
        for (var i = 0; !nav.row(o, o.pos).title.equals(title); i++) {
            Test.assertMessage(i < 20, "no row " + title);
            Buttons.press(nav, "-", at);
        }
        Buttons.press(nav, "G", at);
    }

    function finish(nav as Navigator, at as Number) as Void {
        pick(nav, "Zakończ trening", at);
        Buttons.press(nav, "GB", at);
    }
}

(:test)
function earlierResultsMatchSetAndExercise(logger as Logger) as Boolean {
    var t = Fixture.T0;
    var d = TwoPlans.DAY;
    var nav = TwoPlans.clean();
    Test.assertEqual(nav.previousResults().size(), 0);
    TwoPlans.add(nav, 300, 9, t);                  // Upper 1: bench 75 x 9, 70 x 8, 65 x 7
    TwoPlans.add(nav, 280, 8, t + 100);
    TwoPlans.add(nav, 260, 7, t + 200);
    TwoPlans.finish(nav, t + 300);
    Test.assertEqual(nav.workout.active.name, "Lower");
    nav.workout.choose(1, t + d);                  // Lower 1: OHP only, also present in Upper
    TwoPlans.add(nav, 160, 10, t + d);
    TwoPlans.finish(nav, t + d + 100);
    Test.assertEqual(nav.workout.active.name, "Upper");
    TwoPlans.add(nav, 320, 8, t + 2 * d);          // Upper 2: bench 80 x 8, 72.5 x 8
    TwoPlans.add(nav, 290, 8, t + 2 * d + 100);
    TwoPlans.finish(nav, t + 2 * d + 200);
    Test.assertEqual(nav.workout.active.name, "Lower");
    TwoPlans.pick(nav, "+ Nowa sesja", t + 3 * d); // choose Upper instead of Lower
    Test.assertEqual(Buttons.selected(nav), "NOWA SESJA|Upper|");
    Buttons.press(nav, "G", t + 3 * d + 5);
    Test.assertEqual(nav.workout.active.name, "Upper");

    var one = Format.day(t);
    var two = Format.day(t + d);
    var three = Format.day(t + 2 * d);
    Test.assertEqual(nav.previousResults().toString(), [three + "  80 × 8", one + "  75 × 9"].toString());
    TwoPlans.add(nav, 320, 9, t + 3 * d + 10);
    Test.assertEqual(nav.previousResults().toString(), [three + "  72,5 × 8", one + "  70 × 8"].toString());
    TwoPlans.add(nav, 300, 9, t + 3 * d + 110);
    Test.assertEqual(nav.previousResults().toString(), [three + "  -", one + "  65 × 7"].toString());
    nav.workout.choose(1, t + 3 * d + 200);        // OHP was done only on the Lower day
    Test.assertEqual(nav.previousResults().toString(), [two + "  40 × 10"].toString());

    nav = new Navigator(new Workout(TwoPlans.plans(), t + 3 * d + 300)); // restart
    Test.assertEqual(nav.previousResults().toString(), [two + "  40 × 10"].toString());
    return true;
}

(:test)
function editedHistoryIsShownAtOnce(logger as Logger) as Boolean {
    var t = Fixture.T0;
    var nav = TwoPlans.clean();
    TwoPlans.add(nav, 300, 9, t);
    TwoPlans.finish(nav, t + 100);
    TwoPlans.pick(nav, "+ Nowa sesja", t + 200);
    Buttons.press(nav, "G", t + 210);
    Test.assertEqual(nav.previousResults()[0], Format.day(t) + "  75 × 9");
    Buttons.press(nav, "MB-GGG+GGMM", t + 300);     // old session, bench, set 1, 10 reps
    Test.assertEqual(nav.previousResults()[0], Format.day(t) + "  75 × 10");
    return true;
}

(:test)
function finishingShowsSummaryFirst(logger as Logger) as Boolean {
    var t = Fixture.T0;
    var nav = TwoPlans.clean();
    Buttons.press(nav, "MB--G", t);
    Test.assertEqual(nav.message as String, nav.NO_SETS);
    TwoPlans.add(nav, 300, 10, t);                 // 750 kg
    nav.workout.startSet(t + 240);
    nav.workout.finishSet(t + 300);
    nav.workout.adjust(10);                        // still under review
    var id = nav.workout.active.id;
    Buttons.press(nav, "MMB--G", t + 310);
    var o = nav.overlay as Overlay;
    Test.assertEqual(o.level, SUMMARY);
    Test.assertEqual(o.session.sets.size(), 2);    // the reviewed set was saved
    Test.assertEqual(o.session.volume(), 1500);
    Test.assertEqual(o.session.totalReps(), 20);
    Test.assertEqual(o.session.minutes(), 5);
    Test.assertEqual(nav.rowCount(o), 2);
    Test.assertEqual(nav.workout.active.id, id);   // only a preview
    Buttons.press(nav, "B", t + 320);
    Test.assertEqual((nav.overlay as Overlay).level, SESSIONS);
    Test.assertEqual(nav.workout.active.id, id);
    Buttons.press(nav, "-G-G", t + 330);           // START on an exercise page only goes to the totals
    Test.assertEqual(nav.workout.active.id, id);
    Buttons.press(nav, "G", t + 335);
    Test.assertEqual(nav.workout.active.name, "Lower");
    Test.assert((nav.overlay as Overlay).justFinished);
    Buttons.press(nav, "G", t + 340);              // a second press does nothing
    Test.assertEqual(Store.ids().size(), 2);
    Buttons.press(nav, "B", t + 345);
    Test.assert(nav.overlay == null);
    Buttons.press(nav, "MB-G++G", t + 350);        // summary of the old session: list starts at the top
    Test.assertEqual((nav.overlay as Overlay).level, SETS);
    Buttons.press(nav, "B--G", t + 360);
    Test.assertEqual((nav.overlay as Overlay).level, SUMMARY);
    Buttons.press(nav, "G", t + 370);
    Test.assertEqual(Store.ids().size(), 2);
    Buttons.press(nav, "B", t + 375);
    Test.assertEqual(Buttons.selected(nav), "ĆWICZENIA|Podsumowanie|");
    return true;
}

(:test)
function bestSetPrefersWeight(logger as Logger) as Boolean {
    var a = new WorkSet(0, 320, 0);
    var b = new WorkSet(0, 300, 0);
    var c = new WorkSet(0, 320, 0);
    a.reps = 8;
    b.reps = 12;
    c.reps = 9;
    Test.assertEqual(Sets.best([a, b, c] as Array<WorkSet>).reps, 9);
    Test.assert(!Sets.isBetter(a, a));
    Test.assertEqual(Format.thousands(5840), "5 840");
    Test.assertEqual(Format.thousands(12005), "12 005");
    return true;
}

(:test)
function planFileWithManyPlans(logger as Logger) as Boolean {
    Test.assert(Plan.problem(TwoPlans.plans()) == null);
    Test.assert(Plan.problem({ "version" => 1, "plans" => [] }) != null);
    var twice = TwoPlans.plans();
    (twice["plans"] as Array<Object>).add((twice["plans"] as Array<Object>)[0]);
    Test.assert(Plan.problem(twice) != null);
    var renamed = TwoPlans.plans();
    (renamed["plans"] as Array<Object>).add({ "name" => "X", "exercises" => [{ "id" => "bench", "name" => "Inna" }] });
    Test.assert(Plan.problem(renamed) != null);
    return true;
}
