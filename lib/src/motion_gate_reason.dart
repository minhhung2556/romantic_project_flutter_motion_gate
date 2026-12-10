/// Why a [MotionGate] is closed.
enum MotionGateReason {
  /// The app is not in the foreground.
  background,

  /// The operating system asks for reduced motion or removed animations.
  reduceMotion,

  /// A [MotionGate] was switched off with `enabled: false`.
  manual,
}
