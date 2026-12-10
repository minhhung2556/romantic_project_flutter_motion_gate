import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_motion_gate/flutter_motion_gate.dart';
import 'package:flutter_test/flutter_test.dart';

/// Records the state each time it is built, through [MotionGate.stateOf].
class _StateProbe extends StatelessWidget {
  const _StateProbe({required this.onBuild});

  final void Function(MotionGateState state) onBuild;

  @override
  Widget build(BuildContext context) {
    onBuild(MotionGate.stateOf(context));
    return const SizedBox.shrink();
  }
}

/// Records each build through [MotionGate.of], which only watches `active`.
class _ActiveProbe extends StatelessWidget {
  const _ActiveProbe({required this.onBuild});

  final void Function(bool active) onBuild;

  @override
  Widget build(BuildContext context) {
    onBuild(MotionGate.of(context));
    return const SizedBox.shrink();
  }
}

/// Keeps the gate listenable without depending on it.
class _ListenableProbe extends StatelessWidget {
  const _ListenableProbe({required this.onBuild});

  final void Function(ValueListenable<MotionGateState> listenable) onBuild;

  @override
  Widget build(BuildContext context) {
    onBuild(MotionGate.listenableOf(context));
    return const SizedBox.shrink();
  }
}

class _Spinner extends StatefulWidget {
  const _Spinner();

  @override
  State<_Spinner> createState() => _SpinnerState();
}

class _SpinnerState extends State<_Spinner>
    with SingleTickerProviderStateMixin {
  late final AnimationController controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 1),
  )..repeat();

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

class _Aware extends StatefulWidget {
  const _Aware({required this.log});

  final List<String> log;

  @override
  State<_Aware> createState() => _AwareState();
}

class _AwareState extends State<_Aware> with MotionGateAwareState<_Aware> {
  @override
  void onMotionGateChanged(MotionGateState previous, MotionGateState current) {
    widget.log.add('${previous.active}->${current.active}');
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

Widget _app(Widget child) =>
    Directionality(textDirection: TextDirection.ltr, child: child);

void _lifecycle(WidgetTester tester, AppLifecycleState state) =>
    tester.binding.handleAppLifecycleStateChanged(state);

void main() {
  group('MotionGateState', () {
    test('running is active and has no reasons', () {
      expect(MotionGateState.running.active, isTrue);
      expect(MotionGateState.running.reasons, isEmpty);
    });

    test('compares by reasons', () {
      final a = MotionGateState({MotionGateReason.manual});
      final b = MotionGateState({MotionGateReason.manual});
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a.active, isFalse);
      expect(a.isPausedBy(MotionGateReason.manual), isTrue);
      expect(a.isPausedBy(MotionGateReason.background), isFalse);
      expect(a, isNot(MotionGateState.running));
    });

    test('reasons cannot be changed from outside', () {
      final source = {MotionGateReason.manual};
      final state = MotionGateState(source);
      source.add(MotionGateReason.background);
      expect(state.reasons, {MotionGateReason.manual});
      expect(
        () => state.reasons.add(MotionGateReason.background),
        throwsUnsupportedError,
      );
    });

    test('describes itself', () {
      expect(MotionGateState.running.toString(), contains('running'));
      expect(
        MotionGateState({MotionGateReason.manual}).toString(),
        contains('manual'),
      );
    });
  });

  group('MotionGatePolicy', () {
    test('defaults', () {
      const policy = MotionGatePolicy();
      expect(policy.pauseOnBackground, isTrue);
      expect(policy.pauseOnReduceMotion, isTrue);
      expect(policy.pauseWhenInactive, isFalse);
      expect(policy, const MotionGatePolicy());
      expect(policy.hashCode, const MotionGatePolicy().hashCode);
      expect(policy, isNot(const MotionGatePolicy(pauseWhenInactive: true)));
    });
  });

  group('MotionGate without a gate above', () {
    testWidgets('every lookup answers open', (tester) async {
      bool? active;
      MotionGateState? state;
      MotionGateState? maybe = MotionGateState({MotionGateReason.manual});
      ValueListenable<MotionGateState>? listenable;
      await tester.pumpWidget(
        _app(
          Builder(
            builder: (context) {
              active = MotionGate.of(context);
              state = MotionGate.stateOf(context);
              maybe = MotionGate.maybeStateOf(context);
              listenable = MotionGate.listenableOf(context);
              expect(MotionGate.maybeListenableOf(context), isNull);
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      expect(active, isTrue);
      expect(state, MotionGateState.running);
      expect(maybe, isNull);
      expect(listenable!.value, MotionGateState.running);
    });
  });

  group('MotionGate lifecycle', () {
    testWidgets('closes in the background and opens on resume', (tester) async {
      late ValueListenable<MotionGateState> gate;
      await tester.pumpWidget(
        _app(
          MotionGate(child: _ListenableProbe(onBuild: (l) => gate = l)),
        ),
      );
      expect(gate.value.active, isTrue);

      // No frames are drawn in the background, so read the listenable
      // directly: it changes without waiting for a pump.
      _lifecycle(tester, AppLifecycleState.hidden);
      expect(gate.value.reasons, {MotionGateReason.background});

      _lifecycle(tester, AppLifecycleState.paused);
      expect(gate.value.reasons, {MotionGateReason.background});

      _lifecycle(tester, AppLifecycleState.resumed);
      expect(gate.value.active, isTrue);
    });

    testWidgets('rebuilds dependents after the app resumes', (tester) async {
      MotionGateState? seen;
      await tester.pumpWidget(
        _app(MotionGate(child: _StateProbe(onBuild: (s) => seen = s))),
      );
      _lifecycle(tester, AppLifecycleState.paused);
      _lifecycle(tester, AppLifecycleState.resumed);
      await tester.pump();
      expect(seen!.active, isTrue);
    });

    testWidgets('stays open while inactive unless the policy asks',
        (tester) async {
      late ValueListenable<MotionGateState> gate;
      await tester.pumpWidget(
        _app(MotionGate(child: _ListenableProbe(onBuild: (l) => gate = l))),
      );
      _lifecycle(tester, AppLifecycleState.inactive);
      expect(gate.value.active, isTrue);

      await tester.pumpWidget(
        _app(
          MotionGate(
            policy: const MotionGatePolicy(pauseWhenInactive: true),
            child: _ListenableProbe(onBuild: (l) => gate = l),
          ),
        ),
      );
      expect(gate.value.reasons, {MotionGateReason.background});
      _lifecycle(tester, AppLifecycleState.resumed);
      expect(gate.value.active, isTrue);
    });

    testWidgets('ignores the background when the policy turns it off',
        (tester) async {
      late ValueListenable<MotionGateState> gate;
      await tester.pumpWidget(
        _app(
          MotionGate(
            policy: const MotionGatePolicy(pauseOnBackground: false),
            child: _ListenableProbe(onBuild: (l) => gate = l),
          ),
        ),
      );
      _lifecycle(tester, AppLifecycleState.paused);
      expect(gate.value.active, isTrue);
      _lifecycle(tester, AppLifecycleState.resumed);
    });

    testWidgets('notifies listeners once per change', (tester) async {
      late ValueListenable<MotionGateState> gate;
      await tester.pumpWidget(
        _app(MotionGate(child: _ListenableProbe(onBuild: (l) => gate = l))),
      );
      var calls = 0;
      gate.addListener(() => calls++);
      _lifecycle(tester, AppLifecycleState.hidden);
      _lifecycle(tester, AppLifecycleState.paused);
      expect(calls, 1);
      _lifecycle(tester, AppLifecycleState.resumed);
      expect(calls, 2);
    });
  });

  group('MotionGate reduce motion', () {
    testWidgets('closes when MediaQuery asks to disable animations',
        (tester) async {
      MotionGateState? seen;
      Widget build(bool disable) => _app(
            MediaQuery(
              data: MediaQueryData(disableAnimations: disable),
              child: MotionGate(child: _StateProbe(onBuild: (s) => seen = s)),
            ),
          );
      await tester.pumpWidget(build(false));
      expect(seen!.active, isTrue);
      await tester.pumpWidget(build(true));
      expect(seen!.reasons, {MotionGateReason.reduceMotion});
      await tester.pumpWidget(build(false));
      expect(seen!.active, isTrue);
    });

    testWidgets('closes when the platform asks for reduced motion',
        (tester) async {
      MotionGateState? seen;
      await tester.pumpWidget(
        _app(MotionGate(child: _StateProbe(onBuild: (s) => seen = s))),
      );
      expect(seen!.active, isTrue);

      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(reduceMotion: true);
      addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
      await tester.pump();
      expect(seen!.reasons, {MotionGateReason.reduceMotion});

      tester.platformDispatcher.clearAccessibilityFeaturesTestValue();
      await tester.pump();
      expect(seen!.active, isTrue);
    });

    testWidgets('closes when the platform removes animations', (tester) async {
      MotionGateState? seen;
      await tester.pumpWidget(
        _app(MotionGate(child: _StateProbe(onBuild: (s) => seen = s))),
      );
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
      await tester.pump();
      expect(seen!.reasons, {MotionGateReason.reduceMotion});
    });

    testWidgets('ignores reduced motion when the policy turns it off',
        (tester) async {
      MotionGateState? seen;
      await tester.pumpWidget(
        _app(
          MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: MotionGate(
              policy: const MotionGatePolicy(pauseOnReduceMotion: false),
              child: _StateProbe(onBuild: (s) => seen = s),
            ),
          ),
        ),
      );
      expect(seen!.active, isTrue);
    });
  });

  group('MotionGate manual switch', () {
    testWidgets('closes and opens the gate', (tester) async {
      MotionGateState? seen;
      Widget build(bool enabled) => _app(
            MotionGate(
              enabled: enabled,
              child: _StateProbe(onBuild: (s) => seen = s),
            ),
          );
      await tester.pumpWidget(build(false));
      expect(seen!.reasons, {MotionGateReason.manual});
      await tester.pumpWidget(build(true));
      expect(seen!.active, isTrue);
    });

    testWidgets('reports every reason at once', (tester) async {
      late ValueListenable<MotionGateState> gate;
      await tester.pumpWidget(
        _app(
          MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: MotionGate(
              enabled: false,
              child: _ListenableProbe(onBuild: (l) => gate = l),
            ),
          ),
        ),
      );
      _lifecycle(tester, AppLifecycleState.paused);
      expect(gate.value.reasons, {
        MotionGateReason.manual,
        MotionGateReason.reduceMotion,
        MotionGateReason.background,
      });
      _lifecycle(tester, AppLifecycleState.resumed);
      expect(gate.value.reasons, {
        MotionGateReason.manual,
        MotionGateReason.reduceMotion,
      });
    });
  });

  group('MotionGate rebuilds', () {
    testWidgets('of() rebuilds only when the answer changes', (tester) async {
      var builds = 0;
      final probe = _ActiveProbe(onBuild: (_) => builds++);
      Widget build({required bool disable, required bool enabled}) => _app(
            MediaQuery(
              data: MediaQueryData(disableAnimations: disable),
              child: MotionGate(enabled: enabled, child: probe),
            ),
          );

      await tester.pumpWidget(build(disable: false, enabled: true));
      expect(builds, 1);
      await tester.pumpWidget(build(disable: true, enabled: true));
      expect(builds, 2);
      // A second reason joins: the answer is still "closed".
      await tester.pumpWidget(build(disable: true, enabled: false));
      expect(builds, 2);
      await tester.pumpWidget(build(disable: false, enabled: true));
      expect(builds, 3);
    });

    testWidgets('stateOf() rebuilds when the reasons change', (tester) async {
      var builds = 0;
      final probe = _StateProbe(onBuild: (_) => builds++);
      Widget build({required bool disable, required bool enabled}) => _app(
            MediaQuery(
              data: MediaQueryData(disableAnimations: disable),
              child: MotionGate(enabled: enabled, child: probe),
            ),
          );

      await tester.pumpWidget(build(disable: true, enabled: true));
      expect(builds, 1);
      await tester.pumpWidget(build(disable: true, enabled: false));
      expect(builds, 2);
    });
  });

  group('MotionGate tickers', () {
    // A muted ticker stays "active" but receives no ticks, so the value of
    // the controller stops moving.
    Future<double> advance(WidgetTester tester, _SpinnerState spinner) async {
      final before = spinner.controller.value;
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 200));
      return spinner.controller.value - before;
    }

    testWidgets('mutes tickers below it and resumes them', (tester) async {
      await tester.pumpWidget(
        _app(
          const MotionGate(
            muteTickers: true,
            policy: MotionGatePolicy(pauseWhenInactive: true),
            child: _Spinner(),
          ),
        ),
      );
      final spinner = tester.state<_SpinnerState>(find.byType(_Spinner));
      await tester.pump();
      expect(await advance(tester, spinner), isNot(0));

      // Inactive still draws frames, so the mute is visible.
      _lifecycle(tester, AppLifecycleState.inactive);
      await tester.pump();
      expect(await advance(tester, spinner), 0);

      _lifecycle(tester, AppLifecycleState.resumed);
      await tester.pump();
      await tester.pump();
      expect(await advance(tester, spinner), isNot(0));
    });

    testWidgets('a manual switch mutes tickers', (tester) async {
      Widget build(bool enabled) =>
          _app(
            MotionGate(
              enabled: enabled,
              muteTickers: true,
              child: const _Spinner(),
            ),
          );
      await tester.pumpWidget(build(true));
      final spinner = tester.state<_SpinnerState>(find.byType(_Spinner));
      await tester.pump();
      expect(await advance(tester, spinner), isNot(0));
      await tester.pumpWidget(build(false));
      expect(await advance(tester, spinner), 0);
      await tester.pumpWidget(build(true));
      await tester.pump();
      expect(await advance(tester, spinner), isNot(0));
    });

    testWidgets('leaves tickers running by default', (tester) async {
      await tester.pumpWidget(
        _app(const MotionGate(enabled: false, child: _Spinner())),
      );
      final spinner = tester.state<_SpinnerState>(find.byType(_Spinner));
      await tester.pump();
      expect(await advance(tester, spinner), isNot(0));
    });
  });

  group('MotionGate nesting', () {
    testWidgets('a nested gate mutes only its own subtree', (tester) async {
      await tester.pumpWidget(
        _app(
          const MotionGate(
            enabled: false,
            child: Column(
              children: [
                _Spinner(),
                MotionGate(muteTickers: true, child: _Spinner()),
              ],
            ),
          ),
        ),
      );
      final spinners = tester
          .stateList<_SpinnerState>(find.byType(_Spinner))
          .toList();
      await tester.pump();
      final before = spinners.map((s) => s.controller.value).toList();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));
      expect(spinners[0].controller.value, isNot(before[0]));
      expect(spinners[1].controller.value, before[1]);
    });

    testWidgets('a nested gate inherits reasons from the gate above',
        (tester) async {
      MotionGateState? inner;
      Widget build({required bool outerEnabled, required bool innerEnabled}) =>
          _app(
            MotionGate(
              enabled: outerEnabled,
              child: MotionGate(
                enabled: innerEnabled,
                child: _StateProbe(onBuild: (s) => inner = s),
              ),
            ),
          );

      await tester.pumpWidget(build(outerEnabled: true, innerEnabled: true));
      expect(inner!.active, isTrue);

      await tester.pumpWidget(build(outerEnabled: true, innerEnabled: false));
      expect(inner!.reasons, {MotionGateReason.manual});

      await tester.pumpWidget(build(outerEnabled: false, innerEnabled: true));
      expect(inner!.reasons, {MotionGateReason.manual});
      expect(inner!.active, isFalse);
    });

    testWidgets('the outer gate closes the inner one for lifecycle too',
        (tester) async {
      late ValueListenable<MotionGateState> inner;
      await tester.pumpWidget(
        _app(
          MotionGate(
            child: MotionGate(
              policy: const MotionGatePolicy(pauseOnBackground: false),
              child: _ListenableProbe(onBuild: (l) => inner = l),
            ),
          ),
        ),
      );
      _lifecycle(tester, AppLifecycleState.paused);
      expect(inner.value.reasons, {MotionGateReason.background});
      _lifecycle(tester, AppLifecycleState.resumed);
      expect(inner.value.active, isTrue);
    });

    testWidgets('closing only the inner gate leaves siblings running',
        (tester) async {
      MotionGateState? outside;
      MotionGateState? inside;
      await tester.pumpWidget(
        _app(
          MotionGate(
            child: Column(
              children: [
                _StateProbe(onBuild: (s) => outside = s),
                MotionGate(
                  enabled: false,
                  child: _StateProbe(onBuild: (s) => inside = s),
                ),
              ],
            ),
          ),
        ),
      );
      expect(outside!.active, isTrue);
      expect(inside!.active, isFalse);
    });
  });

  group('MotionGate disposal', () {
    testWidgets('does not leave an observer behind', (tester) async {
      await tester.pumpWidget(_app(const MotionGate(child: SizedBox())));
      await tester.pumpWidget(_app(const SizedBox()));
      _lifecycle(tester, AppLifecycleState.paused);
      expect(tester.takeException(), isNull);
      _lifecycle(tester, AppLifecycleState.resumed);
    });
  });

  group('MotionGateAwareState', () {
    testWidgets('reports changes at once, even in the background',
        (tester) async {
      final log = <String>[];
      await tester.pumpWidget(_app(MotionGate(child: _Aware(log: log))));
      expect(log, isEmpty);

      _lifecycle(tester, AppLifecycleState.paused);
      expect(log, ['true->false']);
      _lifecycle(tester, AppLifecycleState.resumed);
      expect(log, ['true->false', 'false->true']);
    });

    testWidgets('reports once when first built under a closed gate',
        (tester) async {
      final log = <String>[];
      await tester.pumpWidget(
        _app(MotionGate(enabled: false, child: _Aware(log: log))),
      );
      expect(log, ['true->false']);
      final state = tester.state<_AwareState>(find.byType(_Aware));
      expect(state.isMotionActive, isFalse);
      expect(state.motionGateState.reasons, {MotionGateReason.manual});
    });

    testWidgets('is active without a gate above', (tester) async {
      final log = <String>[];
      await tester.pumpWidget(_app(_Aware(log: log)));
      final state = tester.state<_AwareState>(find.byType(_Aware));
      expect(state.isMotionActive, isTrue);
      expect(log, isEmpty);
    });

    testWidgets('stops listening after dispose', (tester) async {
      final log = <String>[];
      await tester.pumpWidget(_app(MotionGate(child: _Aware(log: log))));
      await tester.pumpWidget(_app(const MotionGate(child: SizedBox())));
      _lifecycle(tester, AppLifecycleState.paused);
      expect(log, isEmpty);
      _lifecycle(tester, AppLifecycleState.resumed);
    });
  });
}
