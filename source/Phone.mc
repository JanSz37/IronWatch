import Toybox.Authentication;
import Toybox.Communications;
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
    private var _useGarminConnect as Boolean = false;

    function initialize(nav as Navigator) {
        _nav = nav;
        Authentication.registerForOAuthMessages(method(:onResult));
        Communications.registerForOAuthMessages(method(:onConnectResult));
    }

    //! Asks the phone to show the page and returns the message for the screen: which app to look at.
    //! On iPhones the request often gets lost, so every other try goes through the Garmin Connect app instead.
    function open() as String {
        var connected = System.getDeviceSettings().phoneConnected;
        var app = _useGarminConnect ? "Garmin Connect" : "Connect IQ";
        _nav.workout.journal.add(Lang.format("PHONE;ask;$1$", [connected ? app : "no phone"]));
        _nav.motion.writeLog();
        if (!connected) { return "No phone"; }
        var list = Custom.toPhone(_nav.workout.filePlans, Custom.load());
        if (_useGarminConnect) {
            Communications.makeOAuthRequest(PAGE_URL, list as Dictionary, RESULT_URL, Communications.OAUTH_RESULT_TYPE_URL, { "c" => "c" });
        } else {
            Authentication.makeOAuthRequest(PAGE_URL, list, RESULT_URL, Authentication.OAUTH_RESULT_TYPE_URL, { "c" => "c" });
        }
        _useGarminConnect = !_useGarminConnect;
        return app;
    }

    function onConnectResult(message as Communications.OAuthMessage) as Void {
        receive(message.data as Dictionary?, message.responseCode);
    }

    function onResult(message as Authentication.OAuthMessage) as Void {
        receive(message.data as Dictionary?, message.responseCode);
    }

    private function receive(data as Dictionary?, code as Number?) as Void {
        var text = data == null ? null : data["c"] as Object?;
        var isList = text instanceof String;
        _nav.workout.journal.add(Lang.format("PHONE;$1$;$2$", [code, isList ? "list" : "nothing"]));
        if (isList) { _nav.receiveExercises(text as String); }
        else { _nav.message = "Nothing received"; } // the page was closed
        _nav.motion.writeLog();
        WatchUi.requestUpdate();
    }
}
