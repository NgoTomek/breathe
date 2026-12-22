# Breathe

Breathe is a Garmin Connect IQ watch app that paces your breathing with an animated orb and a distinct vibration for each phase, so you can follow it with your eyes closed. It shows your heart rate live while you breathe, then sums up how far your heart settled.

![Breathe: guided breathing for calm, focus, sleep and reset](docs/hero.png)

**Get it on the Connect IQ store, where it is called Resonance:** <https://apps.garmin.com/apps/59eb4957-040b-4441-adb1-2056770e6150>

![Three watch screens: choosing a mode, a breathing session, and choosing a length](docs/screens.png)

*Choosing a mode, a session, and choosing a length. These were captured without a heart-rate signal, so the reading is blank.*

## Modes

| Mode | Pattern |
|---|---|
| Calm | Coherence breathing at your own pace (4.5 to 6.5 breaths a minute), with a longer exhale |
| Focus | Box breathing, 4-4-4-4 |
| Sleep | 4-7-8 |
| Reset | Cyclic sighing: a full inhale, a short top-up, then a long exhale |

Sessions last 1, 3 or 5 minutes.

## Heart-rate biofeedback

- **Live heart rate** is on screen for the whole session, unless you turn on eyes-closed mode, which shows only the orb.
- **Find my pace** guides you through four breathing rates, measures how much your heart rate swings at each, and saves the rate with the biggest swing as your Calm pace. If it measures no swing, it uses 5.5 breaths a minute.
- **Two honest summaries.** Beat-to-beat intervals from a wrist sensor are smoothed, so the app checks whether the intervals really vary. If they do (a chest strap), it reports heart-rate variability as RMSSD. If not, it shows a simpler "calm score" based on how far your heart rate dropped, labelled as a wrist estimate.

The app asks for one permission, `Sensor`. It makes no network requests.

## Tech stack

Monkey C and the Garmin Connect IQ SDK (minimum API 3.2.0). The main development target is the Forerunner 265. The store version supports the Forerunner 165, 255, 265, 955 and 965, Venu 2, 2S and 2 Plus, and Venu Sq 2; `manifest.xml` targets more watches than the store version.

| File | Role |
|---|---|
| `source/SessionView.mc` | The session: 20 fps timer, eased orb, cues, breath count, burn-in protection |
| `source/HeartMonitor.mc` | The only place that reads the sensor: live heart rate, R-R intervals, RMSSD, calm score |
| `source/CalibrationView.mc` | "Find my pace" |
| `source/Goals.mc` | The breathing patterns |
| `source/Cues.mc` | Vibration patterns for each phase |
| `source/MenuFlow.mc`, `OnboardingView.mc`, `SummaryView.mc`, `GlanceView.mc` | Menus, first run, results and the glance |

## Build and run

1. Install the [Connect IQ SDK](https://developer.garmin.com/connect-iq/sdk/) and, in its SDK Manager, the Forerunner 265 device files.
2. Create your own developer key (the Monkey C extension for VS Code can generate one). Keep it out of the repo.
3. Build and start it in the simulator:

```sh
monkeyc -o bin/Breathe.prg -f monkey.jungle -y /path/to/developer_key.der -d fr265
connectiq
monkeydo bin/Breathe.prg fr265
```

In the simulator, set a heart rate under Simulation > Sensors to see the live reading and the summary react.

## Note

For general wellness only. This is not a medical device, and it does not diagnose or treat any condition. Garmin, Connect IQ and Forerunner are trademarks of Garmin Ltd. or its subsidiaries; this project is independent and not endorsed by Garmin.

## Licence

[MIT](LICENSE), for this project's own code and images. The Connect IQ SDK and device files are not included.
