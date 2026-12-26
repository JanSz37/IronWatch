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

//! Remembers the answers, because the log line is written out at once.
(:test)
class AnswerSpy extends Recording {
    var answers as Array<Boolean> = [] as Array<Boolean>;

    function initialize(workout as Workout) { Recording.initialize(workout); }

    function answer(save as Boolean) as Void {
        answers.add(save);
        Recording.answer(save);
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
    Test.assert(r.isShort() && !r.isRunning());
    Test.assertEqual(w.journal.size(), 0);         // waits for the answer
    r.answer(false);
    logger.debug(w.journal[0]);
    Test.assert(w.journal[0].find("ACTIVITY;" + w.active.id + ";" + t + ";60;") == 0);
    Test.assert(w.journal[0].find(";discarded") != null);
    r.close(t + 61);                               // closing twice does nothing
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
function exerciseCodesMatchTheScript(logger as Logger) as Boolean {
    Test.assertEqual(Recording.code("incline-smith"), 14167060); // from code() in tools/garmin.py
    Test.assertEqual(Recording.code("łydki"), 14077608);
    return true;
}

(:test)
function shortActivityIsAskedAbout(logger as Logger) as Boolean {
    var t = Fixture.T0;
    var nav = Recorded.clean();
    var spy = new AnswerSpy(nav.workout);
    nav.recording = spy;
    Buttons.press(nav, "G", t);
    Recorded.start(spy, t);
    Buttons.press(nav, "G+++++G", t + 1);          // one quick set
    TwoPlans.pick(nav, "Finish workout", t + 20);
    Buttons.press(nav, "G", t + 40);
    Test.assertEqual(Buttons.selected(nav), "SHORT ACTIVITY|Save to Garmin|");
    Test.assert(nav.message == null);
    Buttons.press(nav, "BM-", t + 41);             // no way around the question
    Test.assertEqual(Buttons.selected(nav), "SHORT ACTIVITY|Do not save|");
    Test.assert(spy.isShort());
    Buttons.press(nav, "G", t + 45);
    Test.assert(!spy.isShort() && spy.answers.size() == 1 && !spy.answers[0]);
    Test.assert((nav.overlay as Overlay).justFinished); // back on the summary
    Test.assertEqual(nav.message as String, nav.SAVED);
    Test.assertEqual(Store.ids().size(), 2);       // the sets are kept either way
    return true;
}

(:test)
function shortActivityIsAskedAboutBeforeExit(logger as Logger) as Boolean {
    var t = Fixture.T0;
    var nav = Recorded.clean();
    var spy = new AnswerSpy(nav.workout);
    nav.recording = spy;
    Buttons.press(nav, "G", t);
    Recorded.start(spy, t);
    Buttons.press(nav, "G+++++G", t + 1);
    TwoPlans.pick(nav, "Exit", t + 20);
    Test.assertEqual(Buttons.selected(nav), "SHORT ACTIVITY|Save to Garmin|");
    Test.assert(!nav.exitRequested);
    Buttons.press(nav, "G", t + 60);
    Test.assert(!spy.isShort() && spy.answers.size() == 1 && spy.answers[0]);
    Test.assert(nav.exitRequested);
    return true;
}
