# Romantic Project - Flutter Motion Gate

One place that tells every animation whether it may run. It combines the app lifecycle, the system reduce-motion setting and a manual switch, and can mute the tickers below it.

## Demo

![demo](https://raw.githubusercontent.com/minhhung2556/romantic_project_flutter_motion_gate/main/demo.gif)

## Features

- One `MotionGate` widget answers a single question: may animations run now?
- Three reasons close the gate: the app is in the background, the system asks for reduced motion, or you switch it off yourself.
- Read the answer anywhere below it: `MotionGate.of(context)` for a `bool`, `MotionGate.stateOf(context)` for the reasons.
- Optional ticker muting: with `muteTickers: true`, every `AnimationController` below the gate stops and resumes with no change to its widget.
- `MotionGateAwareState` mixin for work that is not a ticker: a `Stopwatch`, a `Timer`, a stream, a shader clock. Its callback runs at once, even while the app is in the background and no frame is drawn.
- Gates nest: an inner gate also closes for the reasons of the gates above it.
- Each reason can be turned off with `MotionGatePolicy`.
- No dependency other than Flutter.

## Comparison

Checked on 2026-12-11 against the published packages.

| Package | Reacts to app lifecycle | Reacts to reduce motion | Reusable for any animation | Public API for other widgets |
| --- | --- | --- | --- | --- |
| `flutter_motion_gate` 1.0.0 | Yes | Yes | Yes | Yes |
| `still` 0.1.9 | No | Yes | Yes | Yes |
| `flutter_animated_media` 0.1.0 | Yes | Yes | No | No |
| `fl_page_lifecycle` 0.0.5 | Yes | No | Yes | Yes |

## Platform setup

No setup is needed. The package works on Android, iOS, web and desktop.

## Usage samples

Put one gate near the top of the tree and read it where you need it:

```dart
MaterialApp(
  builder: (context, child) => MotionGate(child: child!),
  home: const HomePage(),
);

// Anywhere below the gate:
if (MotionGate.of(context)) {
  // animations may run
}
```

Mute the tickers of a decorative subtree. Muting a whole app would also freeze route transitions and ink splashes, so keep it local:

```dart
const MotionGate(
  muteTickers: true,
  child: MyLoopingBackground(),
);
```

Stop work that is not a ticker. The callback also runs in the background:

```dart
class _ClockState extends State<Clock> with MotionGateAwareState<Clock> {
  final _stopwatch = Stopwatch()..start();

  @override
  void onMotionGateChanged(MotionGateState previous, MotionGateState current) {
    current.active ? _stopwatch.start() : _stopwatch.stop();
  }

  // ...
}
```

Flutter already stops drawing frames while the app is in the background, so tickers stop by themselves there. The lifecycle part matters for `Stopwatch`, `Timer`, streams and anything else that keeps running without frames.

## Customization

### MotionGate

| Parameter | Type | Default | Description |
| --- | --- | --- | --- |
| `child` | `Widget` | required | The subtree the gate applies to. |
| `policy` | `MotionGatePolicy` | `MotionGatePolicy()` | Which reasons are allowed to close the gate. |
| `enabled` | `bool` | `true` | The manual switch. `false` closes the gate with the `manual` reason. |
| `muteTickers` | `bool` | `false` | Mutes every ticker below the gate while it is closed. |

### MotionGatePolicy

| Parameter | Type | Default | Description |
| --- | --- | --- | --- |
| `pauseOnBackground` | `bool` | `true` | Close the gate when the app is hidden, paused or detached. |
| `pauseOnReduceMotion` | `bool` | `true` | Close the gate when the system asks for reduced motion. |
| `pauseWhenInactive` | `bool` | `false` | Also close the gate in the `inactive` state, for example while a system dialog is shown. |

### Reading the state

| Member | Description |
| --- | --- |
| `MotionGate.of(context)` | `true` when animations may run. Rebuilds the caller only when the answer changes. `true` when there is no gate above. |
| `MotionGate.stateOf(context)` | A `MotionGateState` with `active`, `reasons` and `isPausedBy(reason)`. |
| `MotionGate.maybeStateOf(context)` | Same as `stateOf`, or `null` when there is no gate above. |
| `MotionGate.listenableOf(context)` | A `ValueListenable<MotionGateState>` that changes at once, without a rebuild. |
| `MotionGateReason` | `background`, `reduceMotion` or `manual`. |

### MotionGateAwareState

| Member | Description |
| --- | --- |
| `motionGateState` | The latest state of the surrounding gate. |
| `isMotionActive` | Whether animations may run right now. |
| `onMotionGateChanged(previous, current)` | Called when the gate changes. Do not call `setState` from it. |

## Development environment

- Flutter >=3.47.0 and Dart ^3.13.0.
- The example uses `material_ui`.
- Run `flutter analyze` and `flutter test` in the package folder.
