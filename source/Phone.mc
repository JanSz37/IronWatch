import Toybox.Communications;
import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

//! Opens pages on the phone. The request goes through the Garmin Connect app, which shows a notification.
//! The own exercises come back edited. That is Garmin's sign-in feature: the page ends by opening the return address,
//! and Garmin Connect passes its parameters to the watch. The answer waits when the app was closed in the meantime.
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

    //! Both functions return the message for the screen.
    function openExercises() as String {
        if (!isConnected("exercises.html")) { return _nav.NO_PHONE; }
        var params = Custom.toPhone(_nav.workout.filePlans, Custom.load());
        Communications.makeOAuthRequest(PAGE_URL + "exercises.html", params as Dictionary, RETURN_URL,
            Communications.OAUTH_RESULT_TYPE_URL, { "c" => "c" });
        return "Garmin Connect";
    }

    //! Opens in the default browser, where the report can be saved or shared. Nothing comes back.
    function openReport(session as Session) as String {
        if (!isConnected("report.html")) { return _nav.NO_PHONE; }
        Communications.openWebPage(PAGE_URL + "report.html", Report.params(session, _nav.history) as Dictionary, null);
        return "Garmin Connect";
    }

    private function isConnected(page as String) as Boolean {
        var result = System.getDeviceSettings().phoneConnected;
        _nav.workout.journal.add("PHONE;" + page + ";" + (result ? "sent" : "no phone"));
        _nav.motion.writeLog();
        return result;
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
