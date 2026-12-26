import Toybox.Application;
import Toybox.Lang;
import Toybox.Test;

(:test)
module TwoPlans {
    const DAY = 86400;

    function plans() as Dictionary {
        return { "version" => 1, "plans" => [
            { "name" => "Upper", "exercises" => [
                { "id" => "bench", "name" => "Bench", "startKg" => 80 }, { "id" => "ohp", "name" => "OHP", "startKg" => 45 }] },
            { "name" => "Lower", "exercises" => [
                { "id" => "squat", "name" => "Squat", "startKg" => 100 }, { "id" => "ohp", "name" => "OHP", "startKg" => 40 }] }
        ] } as Dictionary;
    }

    function clean() as Navigator {
        Application.Storage.clearValues();
        var w = new Workout(plans(), Fixture.T0);
        w.isOpen = true;
        return new Navigator(w);
    }

    //! Saves one set of the current exercise. Takes one minute.
    function add(nav as Navigator, steps as Number, reps as Number, at as Number) as Void {
        var s = nav.workout.active;
        s.weights[s.current] = steps;
        nav.workout.startSet(at);
        nav.workout.finishSet(at + 60);
        nav.workout.adjust(reps);
        nav.workout.saveSet(at + 61);
    }

    //! Opens the sessions list and presses START on the row with this title.
    function pick(nav as Navigator, title as String, at as Number) as Void {
        nav.openHome();
        Buttons.press(nav, "++++++++++++++++++++", at);
        var o = nav.overlay as Overlay;
        for (var i = 0; !nav.row(o, o.pos).title.equals(title); i++) {
            Test.assertMessage(i < 20, "no row " + title);
            Buttons.press(nav, "-", at);
        }
        Buttons.press(nav, "G", at);
    }

    //! Opens the old session with this many sets.
    function openOld(nav as Navigator, sets as Number, at as Number) as Void {
        nav.openHome();
        var o = nav.overlay as Overlay;
        o.pos = 0;
        for (var i = 0; nav.row(o, o.pos).detail.find(" · " + sets) == null; i++) {
            Test.assertMessage(i < 20, "no session with " + sets);
            Buttons.press(nav, "-", at);
        }
        Buttons.press(nav, "G", at);
    }

    function finish(nav as Navigator, at as Number) as Void {
        pick(nav, "Finish workout", at);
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
    TwoPlans.pick(nav, "+ New session", t + 3 * d); // choose Upper instead of Lower
    Test.assertEqual(Buttons.selected(nav), "NEW SESSION|Lower|");
    Buttons.press(nav, "+G", t + 3 * d + 5);
    Test.assertEqual(nav.workout.active.name, "Upper");

    var one = Format.day(t);
    var two = Format.day(t + d);
    var three = Format.day(t + 2 * d);
    Test.assertEqual(nav.previousResults().toString(), [three + "  80 × 8", one + "  75 × 9"].toString());
    TwoPlans.add(nav, 320, 9, t + 3 * d + 10);
    Test.assertEqual(nav.previousResults().toString(), [three + "  72.5 × 8", one + "  70 × 8"].toString());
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
    TwoPlans.pick(nav, "+ New session", t + 200);
    Buttons.press(nav, "+G", t + 210);
    Test.assertEqual(nav.previousResults()[0], Format.day(t) + "  75 × 9");
    TwoPlans.openOld(nav, 1, t + 300);
    Buttons.press(nav, "---GG+GGMM", t + 300);      // bench, set 1, 10 reps
    Test.assertEqual(nav.previousResults()[0], Format.day(t) + "  75 × 10");
    return true;
}

(:test)
function finishingShowsSummaryFirst(logger as Logger) as Boolean {
    var t = Fixture.T0;
    var nav = TwoPlans.clean();
    TwoPlans.pick(nav, "Finish workout", t);
    Test.assertEqual(nav.message as String, nav.NO_SETS);
    TwoPlans.add(nav, 300, 10, t);                 // 750 kg
    nav.workout.startSet(t + 240);
    nav.workout.finishSet(t + 300);
    nav.workout.adjust(10);                        // still under review
    var id = nav.workout.active.id;
    TwoPlans.pick(nav, "Finish workout", t + 310);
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
    Buttons.press(nav, "+G-G", t + 330);           // START on an exercise page only goes to the totals
    Test.assertEqual(nav.workout.active.id, id);
    Buttons.press(nav, "G", t + 335);
    Test.assertEqual(nav.workout.active.name, "Lower");
    Test.assert((nav.overlay as Overlay).justFinished);
    Buttons.press(nav, "G", t + 340);              // a second press only asks for the report
    Test.assertEqual(nav.message as String, nav.NO_PHONE); // tests have none
    Test.assertEqual(Store.ids().size(), 2);
    Buttons.press(nav, "B", t + 345);
    Test.assertEqual(Buttons.selected(nav), "SESSIONS|+ New session|");
    Test.assert(!nav.workout.isOpen);
    TwoPlans.openOld(nav, 2, t + 350);
    Buttons.press(nav, "---G", t + 350);            // its only trained exercise, then the summary
    Test.assertEqual((nav.overlay as Overlay).level, SETS);
    Buttons.press(nav, "B+++G", t + 360);
    Test.assertEqual((nav.overlay as Overlay).level, SUMMARY);
    Buttons.press(nav, "G", t + 370);
    Test.assertEqual(Store.ids().size(), 2);
    Buttons.press(nav, "B", t + 375);
    Test.assertEqual(Buttons.selected(nav), "EXERCISES|Summary|");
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
    Test.assertEqual(Format.thousands(5840), "5,840");
    Test.assertEqual(Format.thousands(12005), "12,005");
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
    (renamed["plans"] as Array<Object>).add({ "name" => "X", "exercises" => [{ "id" => "bench", "name" => "Other" }] });
    Test.assert(Plan.problem(renamed) != null);
    return true;
}

(:test)
function skippedSessionIsNeverCompared(logger as Logger) as Boolean {
    var t = Fixture.T0;
    var nav = TwoPlans.clean();
    TwoPlans.add(nav, 300, 9, t);                  // the usual gym, 75 kg
    nav.workout.newSession(t + 1000, 0);
    nav.history.reset();
    TwoPlans.add(nav, 200, 9, t + 1000);           // another gym, 50 kg
    TwoPlans.add(nav, 200, 9, t + 1100);
    TwoPlans.finish(nav, t + 1200);
    TwoPlans.pick(nav, "+ New session", t + 1300);
    Buttons.press(nav, "+G", t + 1310);
    Test.assertEqual(nav.workout.active.name, "Upper");
    Test.assertEqual(nav.workout.active.weights[0], 200);
    nav.workout.active.weights[1] = 999;

    TwoPlans.openOld(nav, 2, t + 1400);
    Test.assertEqual(WithExtras.titles(nav), ">Summary,CompareYES,Delete session,Bench2");
    var other = (nav.overlay as Overlay).session;
    Test.assert(nav.history.samePlan(other) != null);
    Buttons.press(nav, "-G", t + 1410);
    Test.assertEqual(Buttons.selected(nav), "EXERCISES|Compare|NO");
    Test.assertEqual(nav.workout.active.weights[0], 300); // suggested from the usual gym again
    Test.assertEqual(nav.workout.active.weights[1], 180);
    Test.assertEqual(nav.previousResults().toString(), [Format.day(t) + "  75 × 9"].toString());
    Test.assertEqual((nav.history.samePlan(nav.workout.active) as Session).volume(), 675);
    other = (nav.overlay as Overlay).session;
    Test.assert(nav.history.samePlan(other) == null); // it is not compared with others either
    var report = Report.params(other, nav.history);
    Test.assertEqual(report["x"] as String, "Bench~200x9,200x9~~");
    Test.assertEqual(report["n"] as String, "1");

    nav = new Navigator(new Workout(TwoPlans.plans(), t + 1500)); // stays after a restart
    Test.assertEqual(nav.previousResults().size(), 1);
    nav.workout.startSet(t + 1500);
    TwoPlans.openOld(nav, 2, t + 1510);
    Test.assert(nav.row(nav.overlay as Overlay, 1).detail.equals("NO"));
    Buttons.press(nav, "-G", t + 1520);            // compared again, also during a set
    Test.assertEqual(nav.previousResults().size(), 2);
    Test.assertEqual(nav.workout.active.weights[0], 300); // the running exercise keeps its weight
    Test.assertEqual(nav.workout.mode(), LIVE);
    Test.assert(!nav.workout.toggleSkipped(nav.workout.active.id, t));
    return true;
}
