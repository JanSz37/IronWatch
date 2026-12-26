import Toybox.Lang;
import Toybox.Test;

(:test)
module Buttons {
    //! G start, B back, + up, - down, M hold up, F hold down. Each press takes one second.
    function press(nav as Navigator, keys as String, at as Number) as Void {
        var map = { 'G' => KEY_GO, 'B' => KEY_BACK, '+' => KEY_PLUS, '-' => KEY_MINUS, 'M' => KEY_OVERVIEW, 'F' => KEY_FINE };
        var chars = keys.toCharArray();
        for (var i = 0; i < chars.size(); i++) { nav.press(map[chars[i]] as Key, at + i); }
    }

    function selected(nav as Navigator) as String {
        var o = nav.overlay as Overlay;
        var row = nav.row(o, o.pos);
        return nav.title(o) + "|" + row.title + "|" + row.detail;
    }
}

(:test)
function buttonsOnlyAcceptance(logger as Logger) as Boolean {
    var t = Fixture.T0;
    var nav = new Navigator(Fixture.clean());
    Buttons.press(nav, "G", t);
    nav.workout.setDetected(7);
    Buttons.press(nav, "G+G---F---G", t + 30);     // 80 x 8 saved, 76.25 started
    nav.workout.setDetected(9);
    Buttons.press(nav, "GB", t + 100);             // 76.25 x 9 saved, what next
    Test.assertEqual(Buttons.selected(nav), "WHAT NEXT?|Incline dumbbells|");
    Buttons.press(nav, "-G", t + 110);             // skip the busy dumbbells
    Test.assert(nav.overlay == null);
    Test.assertEqual(nav.workout.active.current, 2);
    for (var i = 0; i < 45; i++) { Buttons.press(nav, "+", t + 120); }
    Buttons.press(nav, "G", t + 130);
    nav.workout.setDetected(6);
    Buttons.press(nav, "GB", t + 150);             // only the skipped exercise is left
    Test.assertEqual(Buttons.selected(nav), "WHAT NEXT?|Incline dumbbells|");
    Buttons.press(nav, "++", t + 152);
    Test.assertEqual(Buttons.selected(nav), "WHAT NEXT?|Done|");
    Buttons.press(nav, "BB++G", t + 155);          // close it, open all exercises, bench
    Test.assertEqual(Buttons.selected(nav), "Bench press|Go here|");
    Buttons.press(nav, "--", t + 163);
    Test.assertEqual(Buttons.selected(nav), "Bench press|80 kg × 8|S1");
    Buttons.press(nav, "GG+F+G", t + 170);         // reps stay, weight 81.25, save
    Test.assertEqual(Buttons.selected(nav), "Bench press|81.25 kg × 8|S1");
    Buttons.press(nav, "++G", t + 180);            // back to bench
    var s = nav.workout.active;
    Test.assertEqual(s.current, 0);
    Test.assertEqual(s.ordersFor(0).size() + 1, 3);
    Test.assertEqualMessage(Fixture.row(s, 1), [0, 325, 8, 7, t, t + 30].toString(), "set 1");
    Test.assertEqualMessage(Fixture.row(s, 2), [0, 305, 9, 9, t + 40, t + 100].toString(), "set 2");
    Test.assertEqualMessage(Fixture.row(s, 3), [2, 180, 6, 6, t + 130, t + 150].toString(), "set 3");

    nav = new Navigator(new Workout(Fixture.plan(), t + 300));
    Test.assertEqual(nav.workout.active.sets.size(), 3);
    Buttons.press(nav, "BB--G", t + 300);          // sessions, new session
    Test.assertEqual(Buttons.selected(nav), "NEW SESSION|Push A|");
    Buttons.press(nav, "G", t + 310);
    Test.assert(nav.overlay == null);
    Test.assert(nav.workout.active.isEmpty());
    Buttons.press(nav, "BB------", t + 320);
    var o = nav.overlay as Overlay;
    Test.assertEqual(nav.row(o, 6).title, "Push A");
    Test.assertEqual(nav.row(o, 6).detail, Format.day(t) + " · 3");
    Buttons.press(nav, "G---G", t + 330);
    Test.assertEqual(Buttons.selected(nav), "Bench press|81.25 kg × 8|S1");
    return true;
}

(:test)
function browsingDuringSet(logger as Logger) as Boolean {
    var t = Fixture.T0;
    var nav = new Navigator(Fixture.clean());
    Buttons.press(nav, "G", t);
    nav.workout.setDetected(4);
    Buttons.press(nav, "M-G", t + 1);              // try to switch exercise
    Test.assert(nav.overlay == null);
    Test.assertEqual(nav.message as String, nav.FINISH_FIRST);
    Buttons.press(nav, "BB--G", t + 5);            // try to start a new session
    Test.assert(nav.overlay == null);
    Test.assertEqual(nav.message as String, nav.FINISH_FIRST);
    Buttons.press(nav, "BB-G", t + 10);            // try to finish
    Test.assertEqual(nav.message as String, nav.FINISH_FIRST);
    Buttons.press(nav, "BB-----G", t + 20);        // try to quit
    Test.assert(!nav.exitRequested);
    var d = nav.workout.active.draft as WorkSet;
    Test.assertEqual(nav.workout.mode(), LIVE);
    Test.assertEqual(d.reps, 4);
    Test.assertEqual(d.startedAt, t);
    return true;
}

(:test)
function overviewKeepsCorrection(logger as Logger) as Boolean {
    var t = Fixture.T0;
    var nav = new Navigator(Fixture.clean());
    Buttons.press(nav, "GG+++M", t);
    Test.assert(nav.overlay != null);
    Buttons.press(nav, "M", t + 10);
    Test.assert(nav.overlay == null);
    Test.assertEqual(nav.workout.mode(), REVIEW);
    Test.assertEqual((nav.workout.active.draft as WorkSet).reps, 3);
    Test.assertEqual(nav.workout.restSeconds(t + 61) as Number, 60);
    return true;
}

(:test)
function editCanBeCancelled(logger as Logger) as Boolean {
    var t = Fixture.T0;
    var nav = new Navigator(Fixture.clean());
    Buttons.press(nav, "GG+++++GMG--G", t);        // one set, open its edit
    Test.assertEqual((nav.overlay as Overlay).level, EDIT);
    Buttons.press(nav, "+G+BB", t + 20);           // change both values, back twice
    Test.assertEqual(Buttons.selected(nav), "Bench press|80 kg × 5|S1");
    Buttons.press(nav, "G+GM", t + 30);            // holding UP also drops the edit
    Test.assertEqual(Buttons.selected(nav), "Bench press|80 kg × 5|S1");
    return true;
}

(:test)
function historyEditByButtons(logger as Logger) as Boolean {
    var t = Fixture.T0;
    var nav = new Navigator(Fixture.clean());
    Buttons.press(nav, "GG+++++G", t);
    Buttons.press(nav, "BB--GG", t + 20);          // new session
    Buttons.press(nav, "BB------G---GG-GG", t + 30); // old session, bench, set 1, 4 reps
    Test.assertEqual(Buttons.selected(nav), "Bench press|80 kg × 4|S1");
    Test.assertEqual(nav.rowCount(nav.overlay as Overlay), 1);
    Buttons.press(nav, "B+++", t + 50);             // only trained exercises are listed
    Test.assertEqual(Buttons.selected(nav), "EXERCISES|Summary|");
    Buttons.press(nav, "BB", t + 55);
    Test.assert(nav.overlay == null);
    Test.assert(nav.workout.active.isEmpty());
    TwoPlans.pick(nav, "Exit", t + 60);
    Test.assert(nav.exitRequested);
    return true;
}

(:test)
function weightsAreShownExactly(logger as Logger) as Boolean {
    Test.assertEqual(Format.kg(0), "0");
    Test.assertEqual(Format.kg(130), "32.5");
    Test.assertEqual(Format.kg(305), "76.25");
    Test.assertEqual(Format.kg(315), "78.75");
    Test.assertEqual(Format.kg(Plan.MAX_STEPS), "998.75");
    Test.assertEqual(Format.clock(75), "01:15");
    Test.assertEqual(Format.clock(3675), "1:01:15");
    return true;
}

(:test)
function vibrationMatchesTheChange(logger as Logger) as Boolean {
    var t = Fixture.T0;
    var nav = new Navigator(Fixture.clean());
    var keys = "+GG+GM+--GBMGM";
    var expected = [TICK, ACTION, ACTION, TICK, ACTION, NONE, NONE, TICK, TICK, NONE, NONE, NONE, ACTION, NONE] as Array<Feedback>;
    for (var i = 0; i < expected.size(); i++) {
        Buttons.press(nav, keys.substring(i, i + 1) as String, t + i * 5);
        Test.assertEqualMessage(nav.feedback as Number, expected[i] as Number, "key " + i);
    }
    nav = new Navigator(Fixture.clean());
    Buttons.press(nav, "GG", t);
    Buttons.press(nav, "-", t + 5);                // already 0 reps
    Test.assertEqual(nav.feedback as Number, NONE as Number);
    Buttons.press(nav, "+GMG-GG+G", t + 10);       // saved edit
    Test.assertEqual(nav.feedback as Number, ACTION as Number);
    return true;
}

(:test)
function fineStepIsTemporary(logger as Logger) as Boolean {
    var t = Fixture.T0;
    var nav = new Navigator(Fixture.clean());
    Buttons.press(nav, "+F+", t);                  // 80 + 1 + 0.25
    Test.assertEqual(Format.kg(nav.workout.active.weights[0]), "81.25");
    Buttons.press(nav, "F+", t + 5);               // the fraction stays
    Test.assertEqual(Format.kg(nav.workout.active.weights[0]), "82.25");
    Buttons.press(nav, "FG", t + 10);
    Test.assert(!nav.fine);
    Buttons.press(nav, "FGF+", t + 20);            // no fine step during a set or for reps
    Test.assert(!nav.fine);
    Test.assertEqual((nav.workout.active.draft as WorkSet).reps, 1);
    Buttons.press(nav, "GMG--GFGF-", t + 30);      // edit: weight only
    Test.assertEqual(Format.kg((nav.overlay as Overlay).steps), "82");
    Buttons.press(nav, "G", t + 50);
    Test.assert(!nav.fine);
    return true;
}
