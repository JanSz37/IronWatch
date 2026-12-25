import Toybox.Application;
import Toybox.Lang;
import Toybox.Test;

(:test)
module OwnExercises {
    const TWO = "my-a~0~0~42.5~0~Hammer press|my-b~1~-1~0~1~Hip thrust";

    //! A session with bench done is open.
    function open() as Navigator {
        var nav = TwoPlans.clean();
        TwoPlans.add(nav, 320, 8, Fixture.T0);
        return nav;
    }
}

(:test)
function exercisesFromPhoneJoinTheWorkout(logger as Logger) as Boolean {
    var nav = OwnExercises.open();
    nav.receiveExercises(OwnExercises.TWO);
    Test.assertEqual(nav.message as String, "Exercises: 2");
    var s = nav.workout.active;
    Test.assertEqual(s.exerciseNames.toString(), ["Bench", "OHP", "Hammer press"].toString());
    Test.assertEqual(s.weights[2], 170);
    Test.assert(s.isCovered(2));                   // replaces bench, which is done
    Test.assertEqual(s.sets.size(), 1);
    nav.workout.choose(2, Fixture.T0 + 100);
    TwoPlans.add(nav, 180, 9, Fixture.T0 + 110);

    var w = new Workout(TwoPlans.plans(), Fixture.T0 + 300); // restart
    Test.assertEqual(w.active.sets.size(), 2);
    Test.assertEqual(w.active.exerciseNames[2], "Hammer press");
    w.newSession(Fixture.T0 + 400, 1);
    Test.assertEqual(w.active.exerciseNames.toString(), ["Squat", "OHP", "Hip thrust"].toString());
    Test.assert(w.active.oneHanded[2]);
    Test.assertEqual(w.active.slots[2], 2);        // replaces nothing
    nav = new Navigator(w);
    w.newSession(Fixture.T0 + 500, 0);
    nav.history.reset();
    nav.history.suggestWeights();
    Test.assertEqual(w.active.weights[2], 180);    // history works for own exercises
    return true;
}

(:test)
function phoneListRoundTrip(logger as Logger) as Boolean {
    var nav = OwnExercises.open();
    var plans = nav.workout.filePlans;
    nav.receiveExercises(OwnExercises.TWO);
    var params = Custom.toPhone(plans, Custom.load());
    Test.assertEqual(params["c"] as String, OwnExercises.TWO);
    Test.assertEqual(params["p"] as String, "Upper|Lower");
    Test.assertEqual(params["e0"] as String, "Bench|OHP");
    nav.receiveExercises("my-a~0~-1~50~0~Hammer press 2"); // edited, and the other one deleted
    Test.assertEqual(Custom.load().size(), 1);
    Test.assertEqual(nav.workout.active.exerciseNames[2], "Hammer press"); // the open session keeps its copy
    nav.receiveExercises("-");
    Test.assertEqual(Custom.load().size(), 0);
    Test.assertEqual((nav.workout.plans[0]["extra"] as Array).size(), 0);
    Test.assertEqual(Custom.encode("Łydki | ~ ^ 5"), "^0141ydki ^007c ^007e ^005e 5");
    Test.assertEqual(Custom.decode("^0141ydki ^007c ^007e ^005e 5") as String, "Łydki | ~ ^ 5");
    Test.assert(Custom.decode("a^01") == null && Custom.decode("a^zzzz") == null);
    nav.receiveExercises("my-c~0~-1~5~0~^0141ydki");
    Test.assertEqual(nav.workout.active.exerciseNames[3], "Łydki");
    return true;
}

(:test)
function brokenPhoneListChangesNothing(logger as Logger) as Boolean {
    var nav = OwnExercises.open();
    nav.receiveExercises(OwnExercises.TWO);
    var bad = ["", "x", "my-c~0~0~10~0", "my-c~2~0~10~0~Plan 2", "my-c~0~9~10~0~Slot", "my-c~0~-1~10.1~0~Weight", "my-c~0~-1~x~0~Weight",
        "my-c~0~-1~10~0~  ", "my-c~0~-1~10~0~A^99", "bench~0~-1~10~0~Id of the plan", "my-c~0~-1~10~0~A|my-c~0~-1~10~0~B",
        "my-c~0~-1~10~0~A name that is much longer than forty letters"] as Array<String>;
    for (var i = 0; i < bad.size(); i++) {
        nav.receiveExercises(bad[i]);
        Test.assertEqualMessage(nav.message as String, "Bad list", "accepted: " + bad[i]);
    }
    Test.assertEqual(Custom.load().size(), 2);
    return true;
}

(:test)
function ownExercisesOfARemovedPlanAreKept(logger as Logger) as Boolean {
    var nav = OwnExercises.open();
    nav.receiveExercises(OwnExercises.TWO);
    var w = new Workout(Fixture.plan(), Fixture.T0 + 100); // plan.json without Upper and Lower
    Test.assertEqual((w.plans[0]["extra"] as Array).size(), 0);
    var items = Custom.fromPhone("-", w.filePlans, Custom.load()) as Array<Array>;
    Test.assertEqual(items.size(), 2);
    Test.assertEqual(Custom.toPhone(w.filePlans, items)["c"] as String, "");
    return true;
}

(:test)
function phoneRowIsOnBothLists(logger as Logger) as Boolean {
    var nav = OwnExercises.open();
    nav.receiveExercises(OwnExercises.TWO);
    TwoPlans.pick(nav, "My exercises", Fixture.T0 + 100);
    Test.assertEqual(nav.message as String, "No phone"); // tests have none
    nav.overlay = null;
    Buttons.press(nav, "GG+B", Fixture.T0 + 200);
    Test.assertEqual(WithExtras.titles(nav), "+ Add on phone,Done,Finish workout,>OHP");
    return true;
}
