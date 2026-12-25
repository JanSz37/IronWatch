import Toybox.Lang;
import Toybox.Math;
import Toybox.System;

//! A tappable area in pixels. A row target selects the row before pressing START.
class Target {
    var x as Number;
    var y as Number;
    var width as Number;
    var height as Number;
    var key as Key;
    var row as Number?;

    function initialize(x_ as Number, y_ as Number, width_ as Number, height_ as Number, key_ as Key, row_ as Number?) {
        x = x_;
        y = y_;
        width = width_;
        height = height_;
        key = key_;
        row = row_;
    }
}

//! Turns finger movement into value steps. Distances use the 260-unit grid of the screen.
class Touch {
    const RING_RADIUS = 102;                // a drag starting further out turns the ring
    const DEAD_RADIUS = 65;                 // angles are unreliable near the center
    const STEP_ANGLE = Math.PI / 15;        // 12 degrees per step, tune on the watch
    const STEP_ROW = 38.0;

    //! Filled by the view while drawing, so taps always match what is visible.
    var targets as Array<Target> = [] as Array<Target>;
    //! True when the current drag changed something. A swipe that follows it is ignored.
    var moved as Boolean = false;

    private var _nav as Navigator;
    private var _dragging as Boolean = false;
    private var _stoppedAt as Number? = null;
    private var _ring as Boolean = false;
    private var _angle as Double = 0.0d;
    private var _y as Double = 0.0d;
    private var _rest as Double = 0.0d;

    function initialize(nav as Navigator) {
        _nav = nav;
    }

    function find(x as Number, y as Number) as Target? {
        for (var i = 0; i < targets.size(); i++) {
            var t = targets[i];
            if (x >= t.x && x < t.x + t.width && y >= t.y && y < t.y + t.height) { return t; }
        }
        return null;
    }

    //! Forgets the finger and the visible targets, because the screen has just changed.
    function reset() as Void {
        _dragging = false;
        targets = [] as Array<Target>;
    }

    function start(x as Number, y as Number, screen as Number) as Void {
        var dx = units(x, screen);
        var dy = units(y, screen);
        _dragging = true;
        _ring = Math.sqrt(dx * dx + dy * dy) > RING_RADIUS;
        _angle = Math.atan2(dy, dx).toDouble();
        _y = dy;
        _rest = 0.0d;
        moved = false;
    }

    //! Returns true when the value or the selection was changed.
    function move(x as Number, y as Number, screen as Number) as Boolean {
        if (!_dragging) { return false; }
        var dx = units(x, screen);
        var dy = units(y, screen);
        if (_ring) {
            var angle = Math.atan2(dy, dx).toDouble();
            var delta = angle - _angle;
            _angle = angle;
            if (Math.sqrt(dx * dx + dy * dy) < DEAD_RADIUS) { return false; }
            if (delta > Math.PI) { delta -= 2 * Math.PI; }
            if (delta < -Math.PI) { delta += 2 * Math.PI; }
            _rest += delta / STEP_ANGLE;
        } else {
            var o = _nav.overlay;
            if (o == null || o.level == EDIT) { return false; }
            _rest += (_y - dy) / STEP_ROW;
            _y = dy;
        }
        var steps = _rest.toNumber();
        if (steps == 0) { return false; }
        _rest -= steps;
        moved = true;
        return _nav.turn(steps);
    }

    function stop() as Void {
        _dragging = false;
        _stoppedAt = System.getTimer();
    }

    //! True while a finger is dragging and just after, when the system may still report a gesture.
    function isRecent() as Boolean {
        var stoppedAt = _stoppedAt;
        return _dragging || (stoppedAt != null && System.getTimer() - stoppedAt < 150);
    }

    private function units(pixels as Number, screen as Number) as Double {
        return (pixels - screen / 2.0d) * 260 / screen;
    }
}
