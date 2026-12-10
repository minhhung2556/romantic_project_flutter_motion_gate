## [1.0.0] - 11/12/2026

* Initial release.
* `MotionGate`: tells the widgets below it whether animations may run, from the app lifecycle, the system reduce-motion setting and a manual switch.
* `MotionGate.of`, `stateOf` and `listenableOf` to read the answer, the reasons or a synchronous listenable that also fires while the app is in the background.
* `muteTickers` option to mute the tickers below the gate with a `TickerMode`.
* `MotionGatePolicy` to choose which reasons close the gate, including the `inactive` state.
* `MotionGateAwareState` mixin to stop and start work that is not a ticker, such as a `Stopwatch` or a `Timer`.
* Nested gates inherit the reasons of the gates above them.
* Example: status, spinner and stopwatch demos for Android, iOS and web.
