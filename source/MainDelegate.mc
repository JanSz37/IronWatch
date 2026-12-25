import Toybox.Attention;
import Toybox.Lang;
import Toybox.System;
import Toybox.Time;
import Toybox.Timer;
import Toybox.WatchUi;

//! Maps physical buttons and touch to navigator actions.
class MainDelegate extends WatchUi.BehaviorDelegate {
    //! Ignores an accidental double press right after a set starts, ends or is saved.
    const GUARD_MS = 400;
    const HOLD_MS = 600;

    private var _nav as Navigator;
    private var _touch as Touch;
    private var _screen as Number = System.getDeviceSettings().screenWidth;
    private var _changedAt as Number? = null;
    private var _upPressedAt as Number? = null;
    private var _holdDone as Boolean = false;
    private var _pressesReported as Boolean = false;
    private var _backPressed as Boolean = false;
    private var _downPressedAt as Number? = null;
    private var _downIsHeld as Boolean = false;
    private var _downWaits as Boolean = false;
    private var _releasesReported as Boolean = false;
    private var _holdTimer as Timer.Timer = new Timer.Timer();

    function initialize(nav as Navigator, touch as Touch) {
        BehaviorDelegate.initialize();
        _nav = nav;
        _touch = touch;
    }

    //! Holding UP, when the system reports it. The simulator does not, so onKey also measures the hold.
    function onMenu() as Boolean {
        _holdDone = _upPressedAt != null;
        return send(KEY_OVERVIEW);
    }

    function onKeyPressed(event as WatchUi.KeyEvent) as Boolean {
        _pressesReported = true;
        _backPressed = event.getKey() == WatchUi.KEY_ESC;
        if (event.getKey() == WatchUi.KEY_UP) {
            _upPressedAt = System.getTimer();
            _holdDone = false;
        }
        if (event.getKey() == WatchUi.KEY_DOWN) {
            _downPressedAt = System.getTimer();
            _downIsHeld = true;
        }
        return false;
    }

    function onKeyReleased(event as WatchUi.KeyEvent) as Boolean {
        _releasesReported = true;
        if (event.getKey() == WatchUi.KEY_DOWN) {
            _downIsHeld = false;
            if (_downWaits) { return send(KEY_MINUS); }
        }
        return false;
    }

    //! On weight screens a held DOWN switches the step, so a short press waits for the release.
    private function down() as Boolean {
        var pressedAt = _downPressedAt;
        if (!_nav.isWeight() || !_releasesReported || pressedAt == null) { return send(KEY_MINUS); }
        var held = System.getTimer() - pressedAt;
        if (held >= HOLD_MS) { return send(KEY_FINE); }
        if (!_downIsHeld) { return send(KEY_MINUS); }
        _downWaits = true;
        _holdTimer.start(method(:onDownHeld), HOLD_MS - held < 50 ? 50 : HOLD_MS - held, false);
        return true;
    }

    function onDownHeld() as Void {
        if (_downWaits) { send(KEY_FINE); }
    }

    function onKey(event as WatchUi.KeyEvent) as Boolean {
        var key = event.getKey();
        if (key == WatchUi.KEY_ENTER) { return send(KEY_GO); }
        if (key == WatchUi.KEY_ESC) {
            // The system turns a right swipe into this key, but without a preceding press.
            var isSwipe = _touch.isRecent() || (_pressesReported && !_backPressed);
            _backPressed = false;
            return isSwipe ? swipeBack() : send(KEY_BACK);
        }
        if (key == WatchUi.KEY_UP) {
            var pressedAt = _upPressedAt;
            if (_holdDone) { return true; } // the release after onMenu
            return send(pressedAt != null && System.getTimer() - pressedAt >= HOLD_MS ? KEY_OVERVIEW : KEY_PLUS);
        }
        if (key == WatchUi.KEY_DOWN) { return down(); }
        return false;
    }

    //! A swipe never saves a set. Swiping right only goes back in lists and editing.
    function onSwipe(event as WatchUi.SwipeEvent) as Boolean {
        return event.getDirection() == WatchUi.SWIPE_RIGHT ? swipeBack() : true;
    }

    private function swipeBack() as Boolean {
        return _nav.overlay != null && !_touch.moved ? send(KEY_BACK) : true;
    }

    //! Tapping does nothing during a set, so a sleeve or a bar cannot stop it.
    function onTap(event as WatchUi.ClickEvent) as Boolean {
        var at = event.getCoordinates();
        var target = _touch.find(at[0], at[1]);
        var o = _nav.overlay;
        if (target == null || (o == null && _nav.workout.mode() == LIVE)) { return true; }
        var row = target.row;
        if (o != null && row != null) { o.pos = row; }
        return send(target.key);
    }

    function onDrag(event as WatchUi.DragEvent) as Boolean {
        var at = event.getCoordinates();
        var type = event.getType();
        if (type == WatchUi.DRAG_TYPE_START) {
            _touch.start(at[0], at[1], _screen);
        } else {
            if (_touch.move(at[0], at[1], _screen)) {
                vibrate();
                WatchUi.requestUpdate();
            }
            if (type == WatchUi.DRAG_TYPE_STOP) { _touch.stop(); }
        }
        return true;
    }

    //! Strength in percent and time in ms, tune on the watch.
    private function vibrate() as Void {
        if (_nav.feedback == TICK) { Attention.vibrate([new Attention.VibeProfile(40, 30)]); }
        else if (_nav.feedback == ACTION) { Attention.vibrate([new Attention.VibeProfile(100, 120)]); }
    }

    private function send(key as Key) as Boolean {
        var changedAt = _changedAt;
        if (changedAt != null && (key == KEY_GO || key == KEY_BACK) && System.getTimer() - changedAt < GUARD_MS) {
            return true;
        }
        _downWaits = false;
        _holdTimer.stop();
        var before = _nav.workout.mode();
        _nav.press(key, Time.now().value());
        _touch.reset();
        vibrate();
        _changedAt = _nav.workout.mode() == before ? null : System.getTimer();
        if (_nav.exitRequested) { System.exit(); }
        WatchUi.requestUpdate();
        return true;
    }
}
