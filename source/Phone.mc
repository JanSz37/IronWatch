import Toybox.Authentication;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

//! Opens a page on the phone, through the Connect IQ app, and gets the edited list of exercises back.
//! This is Garmin's sign-in feature: the page ends by opening RESULT_URL, and the Connect IQ app passes its
//! parameters to the watch. The answer waits on the watch when the app was closed in the meantime.
class Phone {
    const PAGE_URL = "https://jansz37.github.io/IronWatch/exercises.html";
    const RESULT_URL = "connectiq://oauth";

    private var _nav as Navigator;

    function initialize(nav as Navigator) {
        _nav = nav;
        Authentication.registerForOAuthMessages(method(:onResult));
    }

    function open() as Boolean {
        if (!System.getDeviceSettings().phoneConnected) { return false; }
        var workout = _nav.workout;
        Authentication.makeOAuthRequest(PAGE_URL, Custom.toPhone(workout.filePlans, Custom.load()), RESULT_URL,
            Authentication.OAUTH_RESULT_TYPE_URL, { "c" => "c" });
        return true;
    }

    function onResult(message as Authentication.OAuthMessage) as Void {
        var data = message.data as Dictionary?;
        var text = data == null ? null : data["c"] as Object?;
        var isList = text instanceof String;
        _nav.workout.journal.add(Lang.format("PHONE;$1$;$2$", [message.responseCode, isList ? "list" : "nothing"]));
        if (isList) { _nav.receiveExercises(text as String); }
        else { _nav.message = "Nothing received"; } // the page was closed
        _nav.motion.writeLog();
        WatchUi.requestUpdate();
    }
}
