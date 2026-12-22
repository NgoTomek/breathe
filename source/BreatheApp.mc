using Toybox.Application;
using Toybox.WatchUi;
using Toybox.Lang;

// Application entry point. Opens on the goal menu.
class BreatheApp extends Application.AppBase {

    function initialize() {
        AppBase.initialize();
    }

    function onStart(state) {
    }

    function onStop(state) {
    }

    // Called when the user edits App Settings in Garmin Connect Mobile. All
    // settings are read live, so just request a redraw (guarded no-op-safe).
    function onSettingsChanged() {
        try {
            WatchUi.requestUpdate();
        } catch (e) {
        }
    }

    function getInitialView() {
        // First launch: show onboarding + non-medical disclaimer. The delegate
        // sets KEY_SEEN_INTRO and switches to the goal menu on dismiss, so every
        // later launch takes the unchanged path below.
        if (!Settings.getSeenIntro()) {
            return [ new OnboardingView(), new OnboardingDelegate() ];
        }
        return [ MenuFlow.rootMenu(), new GoalMenuDelegate() ];
    }

    // Preview shown in the glance carousel. No delegate — a tap opens the app.
    function getGlanceView() {
        return [ new GlanceView() ];
    }
}
