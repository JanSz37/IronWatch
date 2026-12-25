import Toybox.Communications;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

//! Opens a page on the phone, through the Garmin Connect app, and gets the edited list of exercises back.
//! This is Garmin's sign-in feature: the page ends by opening the return address, and Garmin Connect passes its
//! parameters to the watch. The answer waits on the watch when the app was closed in the meantime.
//! The newer Toybox.Authentication does the same through the Connect IQ app, but nothing appeared on an iPhone.
class Phone {
    const PAGE_URL = "https://jansz37.github.io/IronWatch/";
    //! A real page: on an iPhone the list came back through it, but not through localhost or connectiq://oauth.
    const RETURN_URL = PAGE_URL + "sent.html";

    private var _nav as Navigator;

    function initialize(nav as Navigator) {
        _nav = nav;
        Communications.registerForOAuthMessages(method(:onResult));
    }

    //! Asks the phone to show the page and returns the message for the screen.
    function open() as String {
        var connected = System.getDeviceSettings().phoneConnected;
        _nav.workout.journal.add("PHONE;ask;" + (connected ? "sent" : "no phone"));
        _nav.motion.writeLog();
        if (!connected) { return "No phone"; }
        var params = Custom.toPhone(_nav.workout.filePlans, Custom.load());
        Communications.makeOAuthRequest(PAGE_URL + "exercises.html", params as Dictionary, RETURN_URL,
            Communications.OAUTH_RESULT_TYPE_URL, { "c" => "c" });
        return "Garmin Connect";
    }

    function onResult(message as Communications.OAuthMessage) as Void {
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
