import Toybox.Lang;
import Toybox.Math;
import Toybox.Test;

(:test)
module Finger {
    const SCREEN = 280;

    //! Moves along the ring in 5 degree pieces. Zero is 3 o'clock, positive is clockwise.
    function turn(touch as Touch, from as Number, to as Number) as Void {
        var at = point(from);
        touch.start(at[0], at[1], SCREEN);
        var step = to > from ? 5 : -5;
        for (var a = from; a != to; a += step) {
            at = point(a + step);
            touch.move(at[0], at[1], SCREEN);
        }
        touch.stop();
    }

    function point(degrees as Number) as Array<Number> {
        var a = Math.toRadians(degrees);
        return [Math.round(140 + 130 * Math.cos(a)).toNumber(), Math.round(140 + 130 * Math.sin(a)).toNumber()] as Array<Number>;
    }

    function line(touch as Touch, x1 as Number, y1 as Number, x2 as Number, y2 as Number) as Void {
        touch.start(x1, y1, SCREEN);
        for (var i = 1; i <= 10; i++) { touch.move(x1 + (x2 - x1) * i / 10, y1 + (y2 - y1) * i / 10, SCREEN); }
        touch.stop();
    }
}

(:test)
function ringChangesWeight(logger as Logger) as Boolean {
    var nav = new Navigator(Fixture.clean());
    var touch = new Touch(nav);
    Finger.turn(touch, 0, 125);                    // clockwise, 10 steps
    Test.assertEqual(nav.workout.active.weights[0], 360);
    Finger.turn(touch, 125, 0);
    Test.assertEqual(nav.workout.active.weights[0], 320);
    Finger.turn(touch, 100, 290);                  // across the 180 degree seam, 15 steps
    Test.assertEqual(nav.workout.active.weights[0], 380);
    Finger.turn(touch, 0, 5);                      // too small to count
    Test.assert(!touch.moved);
    return true;
}

(:test)
function ringNeedsTheEdge(logger as Logger) as Boolean {
    var nav = new Navigator(Fixture.clean());
    var touch = new Touch(nav);
    Finger.line(touch, 140, 200, 140, 80);         // center drag on the weight screen
    Finger.line(touch, 5, 140, 275, 140);          // swipe through the center
    Finger.line(touch, 5, 150, 275, 135);
    Test.assertEqual(nav.workout.active.weights[0], 320);
    Test.assert(!touch.moved);
    return true;
}

(:test)
function ringFollowsTheMode(logger as Logger) as Boolean {
    var t = Fixture.T0;
    var nav = new Navigator(Fixture.clean());
    var touch = new Touch(nav);
    Buttons.press(nav, "G", t);
    Finger.turn(touch, 0, 125);                    // ignored during a set
    var d = nav.workout.active.draft as WorkSet;
    Test.assertEqual(d.steps, 320);
    Test.assertEqual(nav.workout.active.weights[0], 320);
    Buttons.press(nav, "G", t + 5);
    Finger.turn(touch, 0, 100);
    Test.assertEqual(d.reps, 8);
    Test.assertEqual(nav.workout.active.sets.size(), 0); // turning never saves
    Buttons.press(nav, "GMG-G", t + 10);           // edit the saved set
    Finger.turn(touch, 0, -40);
    Test.assertEqual((nav.overlay as Overlay).reps, 5);
    return true;
}

(:test)
function listsScrollByFinger(logger as Logger) as Boolean {
    var nav = new Navigator(Fixture.clean());
    var touch = new Touch(nav);
    Buttons.press(nav, "M", Fixture.T0);
    Finger.line(touch, 140, 190, 140, 145);        // finger up, one row down
    Test.assertEqual((nav.overlay as Overlay).pos, 1);
    Finger.line(touch, 140, 100, 140, 200);
    Test.assertEqual((nav.overlay as Overlay).pos, 0);
    Finger.turn(touch, 0, 30);
    Test.assertEqual((nav.overlay as Overlay).pos, 2);
    return true;
}

(:test)
function buttonCancelsDrag(logger as Logger) as Boolean {
    var nav = new Navigator(Fixture.clean());
    var touch = new Touch(nav);
    touch.targets.add(new Target(10, 20, 30, 40, KEY_GO, 2));
    Test.assertEqual((touch.find(39, 59) as Target).row as Number, 2);
    Test.assert(touch.find(40, 59) == null);
    touch.start(270, 140, 280);
    touch.reset();
    Test.assert(!touch.move(140, 270, 280));
    Test.assert(touch.find(39, 59) == null);
    Test.assertEqual(nav.workout.active.weights[0], 320);
    return true;
}
