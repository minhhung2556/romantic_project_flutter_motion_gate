import 'package:flutter/scheduler.dart';
import 'package:flutter_motion_gate/flutter_motion_gate.dart';
import 'package:material_ui/material_ui.dart';

void main() => runApp(const ExampleApp());

class ExampleApp extends StatefulWidget {
  const ExampleApp({super.key});

  @override
  State<ExampleApp> createState() => _ExampleAppState();
}

class _ExampleAppState extends State<ExampleApp> {
  bool _manual = true;
  bool _reduceMotion = false;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'flutter_motion_gate',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: Colors.indigo, useMaterial3: true),
      // The gate sits above every page. The MediaQuery override only
      // simulates the system "reduce motion" switch for this demo.
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: _reduceMotion),
        child: MotionGate(enabled: _manual, child: child!),
      ),
      home: DemoPage(
        manual: _manual,
        reduceMotion: _reduceMotion,
        onManual: (value) => setState(() => _manual = value),
        onReduceMotion: (value) => setState(() => _reduceMotion = value),
      ),
    );
  }
}

class DemoPage extends StatelessWidget {
  const DemoPage({
    super.key,
    required this.manual,
    required this.reduceMotion,
    required this.onManual,
    required this.onReduceMotion,
  });

  final bool manual;
  final bool reduceMotion;
  final ValueChanged<bool> onManual;
  final ValueChanged<bool> onReduceMotion;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('flutter_motion_gate')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const StatusCard(),
          const SizedBox(height: 12),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text('Animations allowed'),
                  subtitle: const Text('The manual switch: enabled'),
                  value: manual,
                  onChanged: onManual,
                ),
                SwitchListTile(
                  title: const Text('Simulate reduce motion'),
                  subtitle: const Text('Same as the system setting'),
                  value: reduceMotion,
                  onChanged: onReduceMotion,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          // Only this decorative card has its tickers muted. The switches above
          // keep animating while the gate is closed.
          const MotionGate(muteTickers: true, child: SpinnerCard()),
          const SizedBox(height: 12),
          const ClocksCard(),
          const SizedBox(height: 12),
          Text(
            'Press Home, wait a few seconds, then come back.',
            style: Theme.of(context).textTheme.bodySmall,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

/// Shows the state and every reason through [MotionGate.stateOf].
class StatusCard extends StatelessWidget {
  const StatusCard({super.key});

  @override
  Widget build(BuildContext context) {
    final state = MotionGate.stateOf(context);
    final scheme = Theme.of(context).colorScheme;
    return Card(
      color: state.active
          ? scheme.primaryContainer
          : scheme.surfaceContainerHighest,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(state.active ? Icons.play_circle : Icons.pause_circle),
                const SizedBox(width: 8),
                Text(
                  state.active ? 'Running' : 'Paused',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: [
                for (final reason in MotionGateReason.values)
                  FilterChip(
                    label: Text(reason.name),
                    selected: state.isPausedBy(reason),
                    onSelected: null,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// A repeating controller. A nested `MotionGate(muteTickers: true)` mutes its
/// ticker, so nothing changes in this widget while the gate is closed.
class SpinnerCard extends StatefulWidget {
  const SpinnerCard({super.key});

  @override
  State<SpinnerCard> createState() => _SpinnerCardState();
}

class _SpinnerCardState extends State<SpinnerCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 2),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        leading: RotationTransition(
          turns: _controller,
          child: const Icon(Icons.sync, size: 36),
        ),
        title: const Text('AnimationController'),
        subtitle: const Text('Muted by a nested gate'),
      ),
    );
  }
}

/// Two stopwatches. The plain one keeps counting while the app is away. The
/// other one stops in [onMotionGateChanged].
class ClocksCard extends StatefulWidget {
  const ClocksCard({super.key});

  @override
  State<ClocksCard> createState() => _ClocksCardState();
}

class _ClocksCardState extends State<ClocksCard>
    with SingleTickerProviderStateMixin, MotionGateAwareState<ClocksCard> {
  final Stopwatch _plain = Stopwatch()..start();
  final Stopwatch _gated = Stopwatch()..start();
  late final Ticker _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((_) => setState(() {}))..start();
  }

  @override
  void onMotionGateChanged(MotionGateState previous, MotionGateState current) {
    if (current.active) {
      _gated.start();
    } else {
      _gated.stop();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  String _format(Stopwatch watch) =>
      '${(watch.elapsedMilliseconds / 1000).toStringAsFixed(1)} s';

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.headlineSmall;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Expanded(
              child: Column(
                children: [
                  Text(_format(_plain), style: style),
                  const Text('Plain Stopwatch'),
                ],
              ),
            ),
            Expanded(
              child: Column(
                children: [
                  Text(_format(_gated), style: style),
                  const Text('Stopped by the gate'),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
