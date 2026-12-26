import Toybox.Application;
import Toybox.Lang;
import Toybox.Test;

(:test)
module WithExtras {
    function plan() as Dictionary {
        var plan = Fixture.plan();
        plan.put("extra", [{ "id" => "dips", "name" => "Dips" }, { "id" => "fly", "name" => "Fly", "startKg" => 12, "oneHanded" => true }]);
        return plan;
    }

    function clean() as Navigator {
        Application.Storage.clearValues();
        var w = new Workout(plan(), Fixture.T0);
        w.isOpen = true;
        return new Navigator(w);
    }

    function titles(nav as Navigator) as String {
        var o = nav.overlay as Overlay;
        var text = "";
        for (var i = 0; i < nav.rowCount(o); i++) {
            var row = nav.row(o, i);
            text += (i == 0 ? "" : ",") + (i == o.pos ? ">" : "") + row.title + row.detail;
        }
        return text;
    }
}

(:test)
function nextListLeavesOutDoneExercises(logger as Logger) as Boolean {
    var t = Fixture.T0;
    var nav = WithExtras.clean();
    Buttons.press(nav, "GG++B", t);
    Test.assertEqual(WithExtras.titles(nav), "+ Add on phone,Done,Finish workout,>Incline dumbbells,OHP,Dips+,Fly+");
    Buttons.press(nav, "--G", t + 10);             // an extra exercise
    Test.assertEqual(nav.workout.active.current, 3);
    Buttons.press(nav, "GG+B", t + 20);            // after an extra: the first one left in the plan
    Test.assertEqual(WithExtras.titles(nav), "+ Add on phone,Done,Finish workout,>Incline dumbbells,OHP,Fly+");
    Buttons.press(nav, "GGG+B", t + 30);
    Test.assertEqual(WithExtras.titles(nav), "+ Add on phone,Done,Finish workout,>OHP,Fly+");
    Buttons.press(nav, "GGG+B", t + 40);           // the plan is done, extras stay available
    Test.assertEqual(WithExtras.titles(nav), "+ Add on phone,Done,>Finish workout,Fly+");
    Buttons.press(nav, "+G", t + 50);
    Test.assertEqual(WithExtras.titles(nav), ">Bench press1,Incline dumbbells1,OHP1,Dips1");
    Buttons.press(nav, "G", t + 55);               // one more bench set
    Test.assertEqual(nav.workout.active.current, 0);
    Buttons.press(nav, "GG+BG", t + 60);
    Test.assertEqual((nav.overlay as Overlay).level, SUMMARY);
    Test.assertEqual(nav.workout.active.sets.size(), 5);
    Test.assertEqual((new Workout(WithExtras.plan(), t + 90)).active.extraFrom, 3);
    return true;
}

(:test)
function closingNextListStaysOnExercise(logger as Logger) as Boolean {
    var t = Fixture.T0;
    var nav = WithExtras.clean();
    Buttons.press(nav, "GG++BB", t);               // pressed BACK by mistake
    Test.assert(nav.overlay == null);
    Test.assertEqual(nav.workout.active.current, 0);
    Test.assertEqual(nav.workout.active.sets.size(), 1);
    Test.assertEqual(nav.workout.mode(), READY);
    return true;
}

(:test)
function startWeightComesFromLastTime(logger as Logger) as Boolean {
    var t = Fixture.T0;
    var nav = WithExtras.clean();
    TwoPlans.add(nav, 340, 8, t);                  // bench 85, 75; OHP not done
    TwoPlans.add(nav, 300, 8, t + 100);
    nav.workout.choose(4, t + 200);                // one-handed fly 14
    nav.workout.active.weights[4] = 56;
    Buttons.press(nav, "GG+GG+G", t + 210);
    TwoPlans.finish(nav, t + 300);
    Test.assertEqual(nav.workout.active.weights.toString(), [340, 130, 0, 0, 56].toString());
    TwoPlans.add(nav, 320, 8, t + 400);            // next session: bench 80
    TwoPlans.finish(nav, t + 500);
    Test.assertEqual(nav.workout.active.weights.toString(), [320, 130, 0, 0, 56].toString());

    TwoPlans.pick(nav, "+ New session", t + 505);
    Buttons.press(nav, "G+", t + 510);             // the user's own change survives a restart
    nav.workout.save(t + 511);
    nav = new Navigator(new Workout(WithExtras.plan(), t + 520));
    nav.workout.isOpen = true;
    Test.assertEqual(nav.workout.active.weights[0], 324);

    OneHand.enable(nav, t + 530);                  // no one-handed bench yet: the weight stays
    Test.assertEqual(nav.workout.active.weights[0], 324);
    nav.workout.active.weights[0] = 100;
    Buttons.press(nav, "GG+GG+G", t + 540);
    OneHand.enable(nav, t + 560);                  // back to both hands
    Test.assertEqual(nav.workout.active.weights[0], 320);
    OneHand.enable(nav, t + 570);
    Test.assertEqual(nav.workout.active.weights[0], 100);
    return true;
}

(:test)
function oldSessionCanBeDeleted(logger as Logger) as Boolean {
    var t = Fixture.T0;
    var nav = WithExtras.clean();
    TwoPlans.add(nav, 340, 8, t);
    var first = nav.workout.active.id;
    TwoPlans.finish(nav, t + 100);
    TwoPlans.add(nav, 320, 8, t + 200);
    TwoPlans.add(nav, 320, 8, t + 270);
    TwoPlans.finish(nav, t + 350);
    TwoPlans.openOld(nav, 1, t + 400);             // the oldest session
    Buttons.press(nav, "--G", t + 400);
    Test.assertEqual(Buttons.selected(nav), "DELETE " + Format.day(t).toUpper() + "?|Back|");
    Buttons.press(nav, "G", t + 410);
    Test.assertEqual(Buttons.selected(nav), "EXERCISES|Summary|");
    Test.assertEqual(Store.ids().size(), 3);
    Buttons.press(nav, "--G-G", t + 420);
    Test.assertEqual((nav.overlay as Overlay).level, SESSIONS);
    Test.assertEqual(Store.ids().size(), 2);
    Test.assert(Store.load(first) == null);
    Test.assertEqual(nav.previousResults().size(), 1);
    Test.assert(!nav.workout.deleteSession(nav.workout.active.id));
    Test.assertEqual((new Workout(WithExtras.plan(), t + 440)).active.id, nav.workout.active.id);
    return true;
}

(:test)
function extraExercisesAreValidated(logger as Logger) as Boolean {
    Test.assert(Plan.problem(WithExtras.plan()) == null);
    var plan = WithExtras.plan();
    plan.put("extra", [{ "id" => "bench", "name" => "Bench press" }]);
    Test.assert(Plan.problem(plan) != null);       // already in the plan
    plan.put("extra", "dips");
    Test.assert(Plan.problem(plan) != null);
    return true;
}

(:test)
function replacementCoversTheUsualExercise(logger as Logger) as Boolean {
    var t = Fixture.T0;
    var plan = Fixture.plan();
    plan.put("extra", [{ "id" => "smith", "name" => "Smith", "insteadOf" => "incline" }, { "id" => "dips", "name" => "Dips", "insteadOf" => "incline" }]);
    Test.assert(Plan.problem(plan) == null);
    Application.Storage.clearValues();
    var nav = new Navigator(new Workout(plan, t));
    Buttons.press(nav, "GG+B", t);
    Test.assertEqual(WithExtras.titles(nav), "+ Add on phone,Done,Finish workout,>Incline dumbbells,OHP,Smith+,Dips+");
    Buttons.press(nav, "--GGG+B", t + 10);         // Smith instead of dumbbells: continue after them
    Test.assertEqual(WithExtras.titles(nav), "+ Add on phone,Done,Finish workout,>OHP");
    Buttons.press(nav, "BB", t + 20);              // the full list still has everything
    Test.assertEqual(WithExtras.titles(nav), "Bench press1,Incline dumbbells0,OHP0,>Smith1,Dips0");
    nav = new Navigator(new Workout(plan, t + 40));
    Test.assert(nav.workout.active.isCovered(1));
    Test.assert(!nav.workout.active.isCovered(2));

    plan.put("extra", [{ "id" => "smith", "name" => "Smith", "insteadOf" => "none" }]);
    Test.assert(Plan.problem(plan) != null);
    plan = Fixture.plan();
    (plan["exercises"] as Array<Dictionary>)[0].put("insteadOf", "incline"); // only extras can replace
    Test.assert(Plan.problem(plan) != null);
    return true;
}
