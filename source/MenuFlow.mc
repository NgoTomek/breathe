using Toybox.WatchUi;
using Toybox.Lang;

//
// MenuFlow — builds the Menu2 screens and the delegates that wire them
// together: goal -> length -> session, and the "My pace" personalization.
//

module MenuFlow {

    function rootMenu() {
        var m = new WatchUi.Menu2({ :title => "Resonance" });
        m.addItem(new WatchUi.MenuItem("Calm",    "Ease stress, slow down", :calm,  null));
        m.addItem(new WatchUi.MenuItem("Focus",   "Steady your mind",       :focus, null));
        m.addItem(new WatchUi.MenuItem("Sleep",   "Wind down for rest",     :sleep, null));
        m.addItem(new WatchUi.MenuItem("Reset",   "Quick calm in a minute", :reset, null));
        m.addItem(new WatchUi.MenuItem("My pace", "Tune it to you",         :pace,  null));
        return m;
    }

    function durationMenu() {
        var m = new WatchUi.Menu2({ :title => "Length" });
        m.addItem(new WatchUi.MenuItem("1 min", "A quick breather", :d1, null));
        m.addItem(new WatchUi.MenuItem("3 min", "A solid reset",    :d3, null));
        m.addItem(new WatchUi.MenuItem("5 min", "A full settle",    :d5, null));
        return m;
    }

    function paceMenu() {
        var m = new WatchUi.Menu2({ :title => "My pace" });
        m.addItem(new WatchUi.MenuItem("Find my pace", "Let the watch measure", :auto, null));
        m.addItem(new WatchUi.MenuItem("4.5 / min",    "Slowest",               :p45,  null));
        m.addItem(new WatchUi.MenuItem("5.0 / min",    "Slower",                :p50,  null));
        m.addItem(new WatchUi.MenuItem("5.5 / min",    "Recommended",           :p55,  null));
        m.addItem(new WatchUi.MenuItem("6.0 / min",    "Gentle",                :p60,  null));
        return m;
    }
}

// Root menu: pick a goal, or open personalization.
class GoalMenuDelegate extends WatchUi.Menu2InputDelegate {
    function initialize() {
        Menu2InputDelegate.initialize();
    }

    function onSelect(item) {
        var id = item.getId();
        if (id == :pace) {
            WatchUi.pushView(MenuFlow.paceMenu(), new PaceMenuDelegate(), WatchUi.SLIDE_LEFT);
        } else {
            WatchUi.pushView(MenuFlow.durationMenu(), new DurationMenuDelegate(id), WatchUi.SLIDE_LEFT);
        }
    }
}

// Length menu: start a session of the chosen goal + duration.
class DurationMenuDelegate extends WatchUi.Menu2InputDelegate {
    var mGoal;

    function initialize(goalId) {
        Menu2InputDelegate.initialize();
        mGoal = goalId;
    }

    function onSelect(item) {
        var id = item.getId();
        var secs = 180;
        if (id == :d1) { secs = 60; }
        else if (id == :d3) { secs = 180; }
        else if (id == :d5) { secs = 300; }

        var protocol = Goals.forId(mGoal);
        if (protocol == null) {
            // unknown goal id — don't construct a session around null
            WatchUi.popView(WatchUi.SLIDE_RIGHT);
            return;
        }
        var view = new SessionView(protocol, secs);
        WatchUi.pushView(view, new SessionDelegate(view), WatchUi.SLIDE_LEFT);
    }
}

// Pace menu: set the Calm pace manually, or launch auto-detect calibration.
class PaceMenuDelegate extends WatchUi.Menu2InputDelegate {
    function initialize() {
        Menu2InputDelegate.initialize();
    }

    function onSelect(item) {
        var id = item.getId();
        if (id == :auto) {
            var view = new CalibrationView();
            WatchUi.pushView(view, new CalibrationDelegate(), WatchUi.SLIDE_LEFT);
            return;
        }

        var bpm = 5.5;
        if (id == :p45) { bpm = 4.5; }
        else if (id == :p50) { bpm = 5.0; }
        else if (id == :p55) { bpm = 5.5; }
        else if (id == :p60) { bpm = 6.0; }

        // breaths/min -> seconds per half-breath (inhale == exhale)
        Settings.setPaceSeconds(30.0 / bpm);
        WatchUi.popView(WatchUi.SLIDE_RIGHT);
    }
}
