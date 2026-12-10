import 'package:flutter/foundation.dart';

import 'motion_gate_reason.dart';

/// The answer a [MotionGate] gives: open, or closed for one or more reasons.
@immutable
class MotionGateState {
  /// Creates a closed state for [reasons]. An empty set means open.
  MotionGateState(Set<MotionGateReason> reasons)
      : reasons = Set.unmodifiable(reasons);

  const MotionGateState._(this.reasons);

  /// The open state: animations may run.
  static const MotionGateState running = MotionGateState._(<MotionGateReason>{});

  /// Every reason that currently closes the gate.
  final Set<MotionGateReason> reasons;

  /// Whether animations may run.
  bool get active => reasons.isEmpty;

  /// Whether [reason] currently closes the gate.
  bool isPausedBy(MotionGateReason reason) => reasons.contains(reason);

  @override
  bool operator ==(Object other) =>
      other is MotionGateState && setEquals(other.reasons, reasons);

  @override
  int get hashCode => Object.hashAllUnordered(reasons);

  @override
  String toString() =>
      active ? 'MotionGateState(running)' : 'MotionGateState(paused: $reasons)';
}
