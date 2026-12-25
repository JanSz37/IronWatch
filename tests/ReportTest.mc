import Toybox.Lang;
import Toybox.Test;

(:test)
function reportHasSetsAndTheLastTime(logger as Logger) as Boolean {
    var t = Fixture.T0;
    var nav = TwoPlans.clean();
    var w = nav.workout;
    TwoPlans.add(nav, 210, 10, t);
    TwoPlans.add(nav, 210, 8, t + 200);
    var first = Report.params(w.active, nav.history);
    Test.assertEqual(first["p"] as String, "Upper");
    Test.assertEqual(first["t"] as String, t.toString());
    Test.assertEqual(first["m"] as String, "4");
    Test.assertEqual(first["x"] as String, "Bench~210x10,210x8~~");
    Test.assert(!first.hasKey("v"));               // nothing to compare with

    w.newSession(t + TwoPlans.DAY, 0);
    nav.history.reset();
    var later = t + TwoPlans.DAY;
    TwoPlans.add(nav, 211, 9, later);
    w.choose(1, later + 100);
    OneHand.enable(nav, later + 110);
    w.active.weights[1] = 40;
    Buttons.press(nav, "GG++++++++GG++++++++++G", later + 200); // right 8, left 10
    w.active.exerciseNames[1] = "Łydki | 1";
    var second = Report.params(w.active, nav.history);
    Test.assertEqual(second["x"] as String, "Bench~211x9~" + t + "~210x10,210x8|^0141ydki ^007c 1~40x8/10~~");
    Test.assertEqual(second["v"] as String, "945");
    Test.assertEqual(second["w"] as String, t.toString());
    return true;
}
