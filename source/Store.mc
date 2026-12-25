import Toybox.Application;
import Toybox.Lang;

//! Each session has its own key, because one stored value is limited to 32 KB.
module Store {
    //! Session ids, newest first. The first one is the active session.
    function ids() as Array<Number> {
        var ids = Application.Storage.getValue("ids") as Array<Number>?;
        return ids == null ? [] as Array<Number> : ids;
    }

    function load(id as Number) as Session? {
        var packed = Application.Storage.getValue("s" + id) as Dictionary?;
        return packed == null ? null : Session.unpack(packed);
    }

    //! Returns false when the watch has no space left.
    function save(session as Session, now as Number) as Boolean {
        session.savedAt = now;
        return put("s" + session.id, session.pack());
    }

    function saveIds(ids as Array<Number>) as Boolean {
        return put("ids", ids as Application.Storage.ValueType);
    }

    function remove(id as Number) as Void {
        Application.Storage.deleteValue("s" + id);
    }

    function put(key as String, value as Application.Storage.ValueType) as Boolean {
        try {
            Application.Storage.setValue(key, value);
            return true;
        } catch (e instanceof Lang.StorageFullException) {
            return false;
        }
    }
}
