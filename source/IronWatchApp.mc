import Toybox.Application;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Time;
import Toybox.WatchUi;

class IronWatchApp extends Application.AppBase {
    private var _nav as Navigator?;

    function initialize() { AppBase.initialize(); }

    function getInitialView() as [WatchUi.Views] or [WatchUi.Views, WatchUi.InputDelegates] {
        var plan = Application.loadResource(Rez.JsonData.Plan) as Dictionary;
        var problem = Plan.problem(plan);
        if (problem != null) { return [new PlanErrorView(problem)]; }
        var workout = new Workout(plan, Time.now().value());
        var nav = new Navigator(workout);
        nav.openHome();
        nav.recording = new Recording(workout);
        nav.phone = new Phone(nav);
        nav.importer = new Import(Application.loadResource(Rez.JsonData.History) as Dictionary, workout);
        _nav = nav;
        var touch = new Touch(nav);
        return [new MainView(nav, touch), new MainDelegate(nav, touch)];
    }

    function onStop(state as Dictionary?) as Void {
        var nav = _nav;
        if (nav == null) { return; }
        nav.motion.stop();
        var now = Time.now().value();
        nav.workout.save(now); // training data first, it matters more than the activity
        var recording = nav.recording;
        if (recording != null) { recording.finish(now); }
        nav.motion.writeLog();
    }
}

//! Shown when plan.json is invalid.
class PlanErrorView extends WatchUi.View {
    private var _text as String;

    function initialize(text as String) {
        View.initialize();
        _text = text;
    }

    function onUpdate(dc as Graphics.Dc) as Void {
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.clear();
        var size = dc.getWidth() * 7 / 10;
        var area = new WatchUi.TextArea({
            :text => "plan.json\n" + _text, :color => Graphics.COLOR_WHITE,
            :font => [Graphics.FONT_SMALL, Graphics.FONT_TINY, Graphics.FONT_XTINY],
            :justification => Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER,
            :locX => WatchUi.LAYOUT_HALIGN_CENTER, :locY => WatchUi.LAYOUT_VALIGN_CENTER, :width => size, :height => size
        });
        area.draw(dc);
    }
}
