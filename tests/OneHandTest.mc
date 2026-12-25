import Toybox.Application;
import Toybox.Lang;
import Toybox.Test;

(:test)
module OneHand {
    //! Turns the one-handed mode on for the current exercise and returns to the weight screen.
    function enable(nav as Navigator, at as Number) as Void {
        Buttons.press(nav, "BG", at);
        var o = nav.overlay as Overlay;
        while (!nav.row(o, o.pos).title.equals("Jednorącz")) { Buttons.press(nav, "-", at); }
        Buttons.press(nav, "G", at);
        Test.assert(nav.overlay == null);
    }
}

(:test)
function rightThenLeftIsOneSet(logger as Logger) as Boolean {
    var t = Fixture.T0;
    var nav = new Navigator(Fixture.clean());
    OneHand.enable(nav, t);
    Buttons.press(nav, "G", t + 10);               // right hand, the watch is on the left
    Test.assert(!nav.workout.canDetect());
    Test.assert(!nav.motion.running);
    Buttons.press(nav, "G+++++G", t + 30);         // 5 reps, then the left hand starts
    Test.assertEqual(nav.workout.mode(), LIVE);
    Test.assert(nav.workout.canDetect());
    nav.workout.setDetected(5);
    Buttons.press(nav, "G+", t + 60);              // 5 detected, corrected to 6
    Test.assertEqual(nav.workout.restSeconds(t + 70) as Number, 10);
    Buttons.press(nav, "G", t + 70);
    var s = nav.workout.active;
    Test.assertEqual(s.sets.size(), 1);
    Test.assertEqual(Fixture.row(s, 1), [0, 320, 5, null, t + 10, t + 60, LEFT, 6, 5].toString());
    Test.assertEqual(s.totalReps(), 11);
    Test.assertEqual(s.volume(), 880);
    s = new Workout(Fixture.plan(), t + 100).active;
    Test.assertEqual(Format.result(s.sets[0]), "80 × P5 L6");
    Test.assert(s.oneHanded[0] && !s.oneHanded[1]);
    return true;
}

(:test)
function leftHandCanBeSkipped(logger as Logger) as Boolean {
    var t = Fixture.T0;
    var nav = new Navigator(Fixture.clean());
    OneHand.enable(nav, t);
    Buttons.press(nav, "GG++B", t + 10);
    Test.assertEqual(nav.workout.active.current, 0);
    Test.assertEqual(Format.result(nav.workout.active.sets[0]), "80 × P2 L0");
    Buttons.press(nav, "GG+GG+B", t + 30);         // the second set has both hands, BACK moves on
    Test.assertEqual((nav.overlay as Overlay).level, NEXT);
    Test.assertEqual(Format.result(nav.workout.active.sets[1]), "80 × P1 L1");
    return true;
}

(:test)
function interruptedLeftHandKeepsRight(logger as Logger) as Boolean {
    var t = Fixture.T0;
    var nav = new Navigator(Fixture.clean());
    OneHand.enable(nav, t);
    Buttons.press(nav, "GG++++G", t + 10);
    nav.workout.save(t + 40);
    nav = new Navigator(new Workout(Fixture.plan(), t + 500));
    var d = nav.workout.active.draft as WorkSet;
    Test.assertEqual(nav.workout.mode(), REVIEW);
    Test.assertEqual(d.hand, LEFT);
    Test.assertEqual(d.reps, 4);
    Test.assertEqual(d.endedAt as Number, t + 40);
    return true;
}

(:test)
function oneHandedSetCanBeEdited(logger as Logger) as Boolean {
    var t = Fixture.T0;
    var nav = new Navigator(Fixture.clean());
    OneHand.enable(nav, t);
    Buttons.press(nav, "GG+++++GG++++++G", t + 10);
    Buttons.press(nav, "BG-", t + 40);
    Test.assertEqual(Buttons.selected(nav), "Ławka płaska|80 kg × P5 L6|S1");
    Buttons.press(nav, "G+G-G+G", t + 50);         // right 6, left 5, weight 81
    Test.assertEqual(Buttons.selected(nav), "Ławka płaska|81 kg × P6 L5|S1");
    Buttons.press(nav, "G+G+GBBB", t + 70);        // back through all three screens
    Test.assertEqual(Buttons.selected(nav), "Ławka płaska|81 kg × P6 L5|S1");
    return true;
}

(:test)
function oneHandedHistoryIsSeparate(logger as Logger) as Boolean {
    var t = Fixture.T0;
    var d = TwoPlans.DAY;
    var nav = TwoPlans.clean();
    TwoPlans.add(nav, 320, 8, t);                  // two hands
    OneHand.enable(nav, t + 100);
    nav.workout.active.weights[0] = 120;
    Buttons.press(nav, "GG+++++GG++++++G", t + 110);
    TwoPlans.finish(nav, t + 200);
    TwoPlans.pick(nav, "+ Nowa sesja", t + d);
    Buttons.press(nav, "+G", t + d);
    Test.assert(!nav.workout.active.oneHanded[0]); // a new session starts with both hands
    Test.assertEqual(nav.previousResults().toString(), [Format.day(t) + "  80 × 8"].toString());
    OneHand.enable(nav, t + d + 10);
    Test.assertEqual(nav.previousResults().toString(), [Format.day(t) + "  30 × P5 L6"].toString());
    return true;
}

(:test)
function modeCannotChangeDuringSet(logger as Logger) as Boolean {
    var t = Fixture.T0;
    var nav = new Navigator(Fixture.clean());
    Buttons.press(nav, "GBG-G", t);
    Test.assertEqual(nav.message as String, nav.FINISH_FIRST);
    Test.assert(!nav.workout.active.oneHanded[0]);
    var raw = Fixture.plan();
    raw.put("watchHand", "right");
    Test.assert(Plan.problem(raw) == null);
    var w = new Workout(raw, t + 100);
    w.saveSet(t + 100);
    w.toggleOneHanded(0, t + 100);
    w.startSet(t + 101);
    Test.assert(w.canDetect());                    // right hand wears the watch
    raw.put("watchHand", "noga");
    Test.assert(Plan.problem(raw) != null);
    return true;
}

(:test)
function planCanStartOneHanded(logger as Logger) as Boolean {
    var t = Fixture.T0;
    Application.Storage.clearValues();
    var raw = Fixture.plan();
    var exercises = raw["exercises"] as Array<Dictionary>;
    exercises[0].put("oneHanded", true);
    Test.assert(Plan.problem(raw) == null);
    var w = new Workout(raw, t);
    Test.assert(w.active.oneHanded[0] && !w.active.oneHanded[1]);
    w.toggleOneHanded(0, t + 5);                   // the choice survives a restart
    Test.assert(!new Workout(raw, t + 10).active.oneHanded[0]);
    exercises[0].put("oneHanded", "tak");
    Test.assert(Plan.problem(raw) != null);
    return true;
}

(:test)
function skippedReadingLogsNoOldMovement(logger as Logger) as Boolean {
    var t = Fixture.T0;
    var nav = new Navigator(Fixture.clean());
    nav.workout.startSet(t);
    Wave.feed(nav.motion, 6, 2.0, 600);
    nav.workout.finishSet(t + 12);
    nav.workout.saveSet(t + 15);
    Test.assert(nav.motion.cycles().length() > 0);
    OneHand.enable(nav, t + 20);
    Buttons.press(nav, "G", t + 30);               // the hand without the watch
    Test.assertEqual(nav.motion.cycles(), "");
    return true;
}
