import Toybox.Lang;
import Toybox.Math;
import Toybox.Test;

//! Artificial movement for tests only. The app itself has no simulated reps.
(:test)
module Wave {
    //! Tilts gravity by the given amount once per rep, with small sensor noise.
    function feed(motion as Motion, reps as Number, secondsPerRep as Float, tilt as Number) as Void {
        var total = (reps * secondsPerRep * RepDetector.RATE).toNumber();
        var x = [] as Array<Number>;
        var y = [] as Array<Number>;
        var z = [] as Array<Number>;
        for (var i = 0; i < total; i++) {
            var phase = 2 * Math.PI * i / RepDetector.RATE / secondsPerRep;
            var noise = i * 7919 % 13 - 6;
            x.add((tilt * (1 - Math.cos(phase)) / 2).toNumber() + noise);
            y.add(-noise);
            z.add(980 + noise);
            if (x.size() == RepDetector.RATE || i == total - 1) {
                motion.feed(x, y, z);
                x = [] as Array<Number>;
                y = [] as Array<Number>;
                z = [] as Array<Number>;
            }
        }
    }

    function detected(reps as Number, secondsPerRep as Float, tilt as Number) as Number? {
        var w = Fixture.clean();
        w.startSet(Fixture.T0);
        feed(new Motion(w), reps, secondsPerRep, tilt);
        return (w.active.draft as WorkSet).detected;
    }
}

(:test)
function countsRegularReps(logger as Logger) as Boolean {
    Test.assertEqual(Wave.detected(8, 2.0, 600) as Number, 8);
    Test.assertEqual(Wave.detected(5, 4.0, 600) as Number, 5);
    Test.assertEqual(Wave.detected(12, 1.5, 200) as Number, 12);
    return true;
}

(:test)
function stillWristGivesNull(logger as Logger) as Boolean {
    Test.assert(Wave.detected(20, 2.0, 0) == null);  // 40 seconds without movement
    Test.assert(Wave.detected(20, 2.0, 30) == null);
    return true;
}

(:test)
function logLineHasReadingAndResult(logger as Logger) as Boolean {
    var t = Fixture.T0;
    var nav = new Navigator(Fixture.clean());
    Test.assertEqual(nav.workout.journal.size(), 0); // OPEN is already in the log
    nav.workout.startSet(t);
    Wave.feed(nav.motion, 6, 2.0, 600);
    nav.workout.finishSet(t + 12);
    nav.workout.adjust(1);
    nav.workout.saveSet(t + 15);
    nav.workout.editSet(nav.workout.active.id, 1, 325, 8, 0, t + 20);
    Test.assertEqual(nav.workout.journal.size(), 2);
    Test.assertEqual(nav.workout.journal[0], "SET;" + t + ";1;bench;80.00;6;7;" + t + ";" + (t + 12));
    Test.assertEqual(nav.workout.journal[1], "EDIT;" + t + ";1;81.25;8");
    Test.assert(nav.motion.strength() > 100);
    nav.motion.sync();
    Test.assertEqual(nav.workout.journal.size(), 0);
    return true;
}

(:test)
function diagnosticsListComparesSets(logger as Logger) as Boolean {
    var t = Fixture.T0;
    var nav = new Navigator(Fixture.clean());
    Buttons.press(nav, "GG+++G", t);               // no reading, 3 reps
    Buttons.press(nav, "G", t + 10);
    nav.workout.setDetected(5);
    Buttons.press(nav, "GG", t + 20);
    TwoPlans.pick(nav, "Diagnostics", t + 25);
    Test.assertEqual(Buttons.selected(nav), "READING / RESULT|Motion log|OFF");
    Buttons.press(nav, "G-", t + 30);
    Test.assert(nav.motion.diagnostics);
    Test.assertEqual(Buttons.selected(nav), "READING / RESULT|Exact|1 of 2");
    Buttons.press(nav, "-", t + 32);
    Test.assertEqual(Buttons.selected(nav), "READING / RESULT|Bench press|5 / 5");
    Buttons.press(nav, "-", t + 33);
    Test.assertEqual(Buttons.selected(nav), "READING / RESULT|Bench press|-- / 3");
    Test.assert(new Motion(nav.workout).diagnostics); // remembered
    nav.motion.stop();
    return true;
}
