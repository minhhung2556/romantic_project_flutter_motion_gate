import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'motion_gate.dart';
import 'motion_gate_state.dart';

/// Mix into a `State` to be told, at once, when the surrounding [MotionGate]
/// opens or closes.
///
/// A [MotionGate] already mutes the tickers below it. Use this mixin for work
/// that a ticker mute does not reach: a `Stopwatch`, a `Timer`, a shader
/// clock, a stream or a video.
///
/// [onMotionGateChanged] runs the moment the gate changes, even while the app
/// is in the background and no frame is drawn. When the widget is first built
/// under a closed gate, it also runs once, right after `initState`, with a
/// running `previous` state.
mixin MotionGateAwareState<T extends StatefulWidget> on State<T> {
  ValueListenable<MotionGateState>? _listenable;
  MotionGateState _gate = MotionGateState.running;

  /// The latest state of the surrounding gate.
  MotionGateState get motionGateState => _gate;

  /// Whether animations may run right now.
  bool get isMotionActive => _gate.active;

  /// Called when the gate changes. It can run while the tree is building, so
  /// do not call `setState` from here.
  @protected
  void onMotionGateChanged(MotionGateState previous, MotionGateState current) {}

  void _attach() {
    final next = MotionGate.maybeListenableOf(context);
    if (next != _listenable) {
      _listenable?.removeListener(_sync);
      _listenable = next;
      next?.addListener(_sync);
    }
    _sync();
  }

  void _sync() {
    final previous = _gate;
    final current = _listenable?.value ?? MotionGateState.running;
    _gate = current;
    if (previous != current) onMotionGateChanged(previous, current);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _attach();
  }

  @override
  void activate() {
    super.activate();
    _attach();
  }

  @override
  void dispose() {
    _listenable?.removeListener(_sync);
    super.dispose();
  }
}
