import 'package:flutter/foundation.dart';

/// Chooses which sources close a [MotionGate].
@immutable
class MotionGatePolicy {
  /// Creates a policy. Every source is on, except [pauseWhenInactive].
  const MotionGatePolicy({
    this.pauseOnBackground = true,
    this.pauseOnReduceMotion = true,
    this.pauseWhenInactive = false,
  });

  /// Close the gate when the app is hidden, paused or detached.
  final bool pauseOnBackground;

  /// Close the gate when the system asks for reduced motion or removed
  /// animations.
  final bool pauseOnReduceMotion;

  /// Also close the gate while the app is inactive, for example while the
  /// notification shade is pulled down or a system dialog covers the app.
  /// Only has an effect when [pauseOnBackground] is true.
  final bool pauseWhenInactive;

  @override
  bool operator ==(Object other) =>
      other is MotionGatePolicy &&
      other.pauseOnBackground == pauseOnBackground &&
      other.pauseOnReduceMotion == pauseOnReduceMotion &&
      other.pauseWhenInactive == pauseWhenInactive;

  @override
  int get hashCode =>
      Object.hash(pauseOnBackground, pauseOnReduceMotion, pauseWhenInactive);
}
