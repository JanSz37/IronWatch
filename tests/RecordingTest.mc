import Toybox.Lang;
import Toybox.System;
import Toybox.Test;

(:test)
module Recorded {
    function clean() as Navigator {
        var nav = TwoPlans.clean();
        nav.recording = new Recording(nav.workout);
        return nav;
    }

    //! The simulator needs a moment after the previous recording ends.
    function start(r as Recording, now as Number) as Void {
        var limit = System.getTimer() + 3000;
        while (!r.isRunning() && System.getTimer() < limit) { r.sync(now); }
        Test.assert(r.isRunning());
    }

    function running(nav as Navigator) as Boolean {
        return (nav.recording as Recording).isRunning();
    }
}

(:test)
function activityCoversTheWholeWorkout(logger as Logger) as Boolean {
    var t = Fixture.T0;
    var nav = Recorded.clean();
    Buttons.press(nav, "+MM", t);
    Test.assert(!Recorded.running(nav));           // looking around records nothing
    Buttons.press(nav, "G", t + 10);
    Test.assert(Recorded.running(nav));
    Buttons.press(nav, "G+++++G", t + 60);
    Test.assert(Recorded.running(nav));            // rest between sets belongs to the workout
    Buttons.press(nav, "GG+++++GBB", t + 80);
    Test.assert(Recorded.running(nav));            // so does looking at the lists
    TwoPlans.pick(nav, "Finish workout", t + 100);
    Test.assert(Recorded.running(nav));            // the summary is only a preview
    Buttons.press(nav, "G", t + 110);
    Test.assert(!Recorded.running(nav));
    return true;
}

(:test)
function activityIsSavedOrDropped(logger as Logger) as Boolean {
    var t = Fixture.T0;
    var nav = Recorded.clean();
    var w = nav.workout;
    var r = new Recording(w);                      // synced by hand, so that the log lines stay readable
    w.startSet(t);
    Recorded.start(r, t);
    w.finishSet(t + 30);
    w.saveSet(t + 40);
    w.journal = [] as Array<String>;
    r.finish(t + 60);
    logger.debug(w.journal[0]);
    Test.assert(w.journal[0].find("ACTIVITY;" + w.active.id + ";" + t + ";60;") == 0);
    Test.assert(w.journal[0].find(";discarded") != null);
    r.finish(t + 61);                              // closing twice does nothing
    Test.assertEqual(w.journal.size(), 1);

    var first = w.active.id;
    w.startSet(t + 100);
    r.withMotion = true;
    Recorded.start(r, t + 100);
    w.finishSet(t + 130);
    w.newSession(t + 400, 1);                      // replaced without "Finish workout"
    w.journal = [] as Array<String>;
    r.sync(t + 400);
    logger.debug(w.journal[0]);
    Test.assert(w.journal[0].find("ACTIVITY;" + first + ";" + (t + 100) + ";300;") == 0);
    Test.assert(w.journal[0].find(";saved") != null);
    Test.assert(!r.isRunning());
    return true;
}

(:test)
function longNamesFitTheActivityField(logger as Logger) as Boolean {
    Test.assertEqual(Format.fitText("Bench press", 40), "Bench press");
    Test.assertEqual(Format.fitText("Bench press", 6), "Bench");
    Test.assertEqual(Format.fitText("Ławka", 5), "Ław"); // four bytes and the end mark
    return true;
}
