import Toybox.Communications;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

//! Opens pages on the phone, through the Garmin Connect app: the report, and the own exercises, which come back edited.
//! This is Garmin's sign-in feature: a page ends by opening the return address, and Garmin Connect passes its
//! parameters to the watch. The answer waits on the watch when the app was closed in the meantime.
//! The newer Toybox.Authentication does the same through the Connect IQ app, but nothing appeared on an iPhone.
class Phone {
    const PAGE_URL = "https://jansz37.github.io/IronWatch/";
    //! A real page: on an iPhone the list came back through it, but not through localhost or connectiq://oauth.
    const RETURN_URL = PAGE_URL + "sent.html";

    private var _nav as Navigator;
    private var _waitsForList as Boolean = false;

    function initialize(nav as Navigator) {
        _nav = nav;
        Communications.registerForOAuthMessages(method(:onResult));
    }

    function openExercises() as String {
        _waitsForList = true;
        return open("exercises.html", Custom.toPhone(_nav.workout.filePlans, Custom.load()), "c");
    }

    function openReport(session as Session) as String {
        _waitsForList = false;
        return open("report.html", Report.params(session, _nav.history), "r");
    }

    //! Asks the phone to show the page and returns the message for the screen.
    private function open(page as String, params as Dictionary<String, String>, answer as String) as String {
        var connected = System.getDeviceSettings().phoneConnected;
        _nav.workout.journal.add("PHONE;" + page + ";" + (connected ? "sent" : "no phone"));
        _nav.motion.writeLog();
        if (!connected) { return _nav.NO_PHONE; }
        Communications.makeOAuthRequest(PAGE_URL + page, params as Dictionary, RETURN_URL,
            Communications.OAUTH_RESULT_TYPE_URL, { answer => answer } as Dictionary<String, String>);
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
        else if (_waitsForList) { _nav.message = "Nothing received"; } // the page was closed
        _nav.motion.writeLog();
        WatchUi.requestUpdate();
    }
}
