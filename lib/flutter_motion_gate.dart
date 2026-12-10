/// One place that tells every animation whether it may run.
///
/// Put a [MotionGate] above your app, then ask `MotionGate.of(context)` or
/// mix [MotionGateAwareState] into a `State`.
library;

export 'src/motion_gate.dart';
export 'src/motion_gate_aware_state.dart';
export 'src/motion_gate_policy.dart';
export 'src/motion_gate_reason.dart';
export 'src/motion_gate_state.dart';
