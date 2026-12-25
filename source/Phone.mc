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
    //! Every try uses the next address, until a test on the phone shows which one Garmin Connect recognizes.
    private const RETURNS = ["https://localhost", PAGE_URL + "sent.html", "http://localhost"] as Array<String>;

    private var _nav as Navigator;
    private var _try as Number = 0;

    function initialize(nav as Navigator) {
        _nav = nav;
        Communications.registerForOAuthMessages(method(:onResult));
    }

    //! Asks the phone to show the page and returns the message for the screen.
    function open() as String {
        var connected = System.getDeviceSettings().phoneConnected;
        var back = RETURNS[_try % RETURNS.size()];
        _nav.workout.journal.add("PHONE;ask;" + (connected ? back : "no phone"));
        _nav.motion.writeLog();
        if (!connected) { return "No phone"; }
        _try++;
        var params = Custom.toPhone(_nav.workout.filePlans, Custom.load());
        params.put("r", back);
        Communications.makeOAuthRequest(PAGE_URL + "exercises.html", params as Dictionary, back,
            Communications.OAUTH_RESULT_TYPE_URL, { "c" => "c" });
        return "Garmin Connect " + _try;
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
