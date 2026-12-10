import 'dart:ui' show AppLifecycleState, PlatformDispatcher;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'motion_gate_policy.dart';
import 'motion_gate_reason.dart';
import 'motion_gate_state.dart';

enum _GateAspect { active, state }

final ValueNotifier<MotionGateState> _alwaysRunning =
    ValueNotifier<MotionGateState>(MotionGateState.running);

/// Decides whether animations below it may run.
///
/// The gate closes when the app leaves the foreground, when the system asks
/// for reduced motion, or when [enabled] is false.
///
/// With `muteTickers: true` it also mutes every ticker below it with a
/// [TickerMode], so an `AnimationController` stops and resumes without any
/// change to its widget. This is off by default: a muted ticker never
/// finishes, so muting a whole app would freeze route transitions, ink
/// splashes and switches. Mute only the decorative subtrees.
///
/// Gates can be nested. A nested gate is closed whenever any gate above it is
/// closed, and it can add its own reasons.
///
/// Flutter stops drawing frames while the app is hidden or paused, so widgets
/// are not rebuilt at that moment. Use [listenableOf] or the
/// `MotionGateAwareState` mixin to react at once, for example to stop a
/// `Stopwatch`, a `Timer` or a stream.
class MotionGate extends StatefulWidget {
  /// Creates a gate above [child].
  const MotionGate({
    super.key,
    required this.child,
    this.policy = const MotionGatePolicy(),
    this.enabled = true,
    this.muteTickers = false,
  });

  /// The subtree the gate applies to.
  final Widget child;

  /// Which sources close the gate.
  final MotionGatePolicy policy;

  /// A manual switch. When false the gate is closed with
  /// [MotionGateReason.manual].
  final bool enabled;

  /// Whether to wrap [child] in a [TickerMode] that follows the gate. A nested
  /// gate with this set mutes its own subtree, and also closes with the
  /// reasons of the gates above it.
  final bool muteTickers;

  /// Whether animations may run here. Rebuilds the caller only when this
  /// answer changes. Returns true when there is no [MotionGate] above.
  static bool of(BuildContext context) {
    final model = InheritedModel.inheritFrom<_MotionGateModel>(
      context,
      aspect: _GateAspect.active,
    );
    return model?.state.active ?? true;
  }

  /// The full state, including the reasons. Rebuilds the caller whenever the
  /// state changes. Returns [MotionGateState.running] when there is no
  /// [MotionGate] above.
  static MotionGateState stateOf(BuildContext context) =>
      maybeStateOf(context) ?? MotionGateState.running;

  /// Like [stateOf], but returns null when there is no [MotionGate] above.
  static MotionGateState? maybeStateOf(BuildContext context) {
    final model = InheritedModel.inheritFrom<_MotionGateModel>(
      context,
      aspect: _GateAspect.state,
    );
    return model?.state;
  }

  /// A listenable that changes the moment the gate changes, without waiting
  /// for a frame. Does not rebuild the caller. Always open when there is no
  /// [MotionGate] above.
  static ValueListenable<MotionGateState> listenableOf(BuildContext context) =>
      maybeListenableOf(context) ?? _alwaysRunning;

  /// Like [listenableOf], but returns null when there is no [MotionGate]
  /// above.
  static ValueListenable<MotionGateState>? maybeListenableOf(
    BuildContext context,
  ) => context.getInheritedWidgetOfExactType<_MotionGateModel>()?.notifier;

  @override
  State<MotionGate> createState() => _MotionGateState();
}

class _MotionGateState extends State<MotionGate> with WidgetsBindingObserver {
  final ValueNotifier<MotionGateState> _notifier =
      ValueNotifier<MotionGateState>(MotionGateState.running);
  AppLifecycleState? _lifecycle;
  ValueListenable<MotionGateState>? _parent;

  @override
  void initState() {
    super.initState();
    _lifecycle = WidgetsBinding.instance.lifecycleState;
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final parent = context
        .dependOnInheritedWidgetOfExactType<_MotionGateModel>()
        ?.notifier;
    if (parent != _parent) {
      _parent?.removeListener(_recompute);
      _parent = parent;
      _parent?.addListener(_recompute);
    }
    _recompute();
  }

  @override
  void didUpdateWidget(MotionGate oldWidget) {
    super.didUpdateWidget(oldWidget);
    _recompute();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _parent?.removeListener(_recompute);
    _notifier.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_lifecycle == state) return;
    _lifecycle = state;
    _recompute();
    setState(() {});
  }

  @override
  void didChangeAccessibilityFeatures() {
    _recompute();
    setState(() {});
  }

  bool _inBackground() {
    switch (_lifecycle) {
      case null:
      case AppLifecycleState.resumed:
        return false;
      case AppLifecycleState.inactive:
        return widget.policy.pauseWhenInactive;
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
        return true;
    }
  }

  bool _reduceMotion() {
    final fromMedia = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final dispatcher =
        View.maybeOf(context)?.platformDispatcher ??
        PlatformDispatcher.instance;
    final features = dispatcher.accessibilityFeatures;
    return fromMedia || features.disableAnimations || features.reduceMotion;
  }

  void _recompute() {
    if (!mounted) return;
    final reasons = <MotionGateReason>{...?_parent?.value.reasons};
    if (!widget.enabled) reasons.add(MotionGateReason.manual);
    if (widget.policy.pauseOnBackground && _inBackground()) {
      reasons.add(MotionGateReason.background);
    }
    if (widget.policy.pauseOnReduceMotion && _reduceMotion()) {
      reasons.add(MotionGateReason.reduceMotion);
    }
    _notifier.value = reasons.isEmpty
        ? MotionGateState.running
        : MotionGateState(reasons);
  }

  @override
  Widget build(BuildContext context) {
    final state = _notifier.value;
    Widget child = widget.child;
    if (widget.muteTickers) {
      child = TickerMode(enabled: state.active, child: child);
    }
    return _MotionGateModel(state: state, notifier: _notifier, child: child);
  }
}

class _MotionGateModel extends InheritedModel<_GateAspect> {
  const _MotionGateModel({
    required this.state,
    required this.notifier,
    required super.child,
  });

  final MotionGateState state;
  final ValueNotifier<MotionGateState> notifier;

  @override
  bool updateShouldNotify(_MotionGateModel oldWidget) =>
      state != oldWidget.state;

  @override
  bool updateShouldNotifyDependent(
    _MotionGateModel oldWidget,
    Set<_GateAspect> dependencies,
  ) {
    if (dependencies.contains(_GateAspect.state) && state != oldWidget.state) {
      return true;
    }
    return dependencies.contains(_GateAspect.active) &&
        state.active != oldWidget.state.active;
  }
}
