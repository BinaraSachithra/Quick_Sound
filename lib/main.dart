import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  runApp(QuickVolumeApp(prefs: prefs));
}

class QuickVolumeApp extends StatefulWidget {
  const QuickVolumeApp({super.key, required this.prefs});
  final SharedPreferences prefs;

  @override
  State<QuickVolumeApp> createState() => _QuickVolumeAppState();
}

class _QuickVolumeAppState extends State<QuickVolumeApp> {
  late bool _dark = widget.prefs.getBool('dark') ?? true;

  void _toggleTheme() {
    setState(() => _dark = !_dark);
    widget.prefs.setBool('dark', _dark);
  }

  ThemeData _theme(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final background = dark ? Colors.black : const Color(0xFFF4F4FA);
    return ThemeData(
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFF6C5CE7),
        brightness: brightness,
      ),
      scaffoldBackgroundColor: background,
      appBarTheme: AppBarTheme(
        backgroundColor: background,
        scrolledUnderElevation: 0,
      ),
      cardColor: dark ? const Color(0xFF121216) : Colors.white,
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Quick Volume',
      debugShowCheckedModeBanner: false,
      theme: _theme(Brightness.light),
      darkTheme: _theme(Brightness.dark),
      themeMode: _dark ? ThemeMode.dark : ThemeMode.light,
      home: VolumeScreen(dark: _dark, onToggleTheme: _toggleTheme),
    );
  }
}

/// One Android audio stream shown on screen.
class StreamInfo {
  const StreamInfo(this.key, this.label, this.icon, this.color);
  final String key;
  final String label;
  final IconData icon;
  final Color color;
}

const streams = [
  StreamInfo('call', 'Call', Icons.call_rounded, Color(0xFF00A86B)),
  StreamInfo('media', 'Media', Icons.music_note_rounded, Color(0xFF6C5CE7)),
  StreamInfo('ring', 'Ringtone', Icons.ring_volume_rounded, Color(0xFFE17055)),
  StreamInfo(
    'notification',
    'Notification',
    Icons.notifications_rounded,
    Color(0xFF0984E3),
  ),
  StreamInfo('alarm', 'Alarm', Icons.alarm_rounded, Color(0xFFD63384)),
];

class VolumeScreen extends StatefulWidget {
  const VolumeScreen({
    super.key,
    required this.dark,
    required this.onToggleTheme,
  });

  final bool dark;
  final VoidCallback onToggleTheme;

  @override
  State<VolumeScreen> createState() => _VolumeScreenState();
}

class _VolumeScreenState extends State<VolumeScreen>
    with WidgetsBindingObserver {
  static const _channel = MethodChannel('quick_volume/audio');
  Map<String, Map<String, int>> _levels = {};
  // Percentage the user chose in the app, always a multiple of 5.
  final Map<String, int> _chosen = {};

  // Nearest hardware step for a percentage.
  int _stepFor(String key, int percent) {
    final level = _levels[key]!;
    var step = (percent * level['max']! / 100).round();
    if (percent > 0 && step == 0) step = 1;
    return step.clamp(level['min']!, level['max']!);
  }

  // Keep the chosen value unless the volume was changed somewhere else.
  int _percentFor(String key) {
    final level = _levels[key]!;
    final chosen = _chosen[key];
    if (chosen != null && _stepFor(key, chosen) == level['current']) {
      return chosen;
    }
    if (level['max'] == 0) return 0;
    return (level['current']! * 20 / level['max']!).round() * 5;
  }

  void _setPercent(String key, int percent) {
    // Call volume cannot be muted, so do not show less than its lowest level.
    final level = _levels[key]!;
    final floor = level['max'] == 0
        ? 0
        : (level['min']! * 20 / level['max']!).round() * 5;
    final next = percent.clamp(floor, 100);
    if (next == _percentFor(key)) return;
    HapticFeedback.selectionClick();
    setState(() => _chosen[key] = next);
    _set(key, _stepFor(key, next));
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Android pushes new levels here when the physical buttons are pressed.
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'changed') {
        _apply(Map<String, dynamic>.from(call.arguments as Map));
      }
    });
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _channel.setMethodCallHandler(null);
    super.dispose();
  }

  // Volume may have changed while the app was in the background.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _load();
  }

  Future<void> _load() async {
    final data = await _channel.invokeMapMethod<String, dynamic>('getAll');
    _apply(data);
  }

  void _apply(Map<String, dynamic>? data) {
    if (data == null || !mounted) return;
    setState(() {
      _levels = data.map(
        (key, value) => MapEntry(key, Map<String, int>.from(value as Map)),
      );
    });
  }

  Future<void> _set(String key, int value) async {
    final level = _levels[key]!;
    final next = value.clamp(level['min']!, level['max']!);
    if (next == level['current']) return;

    setState(() => level['current'] = next);
    try {
      _apply(
        await _channel.invokeMapMethod<String, dynamic>('set', {
          'stream': key,
          'value': next,
        }),
      );
    } on PlatformException {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Phone blocked this change (Do Not Disturb is on?)'),
          ),
        );
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Quick Volume',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton.filledTonal(
            tooltip: widget.dark ? 'Light theme' : 'Black theme',
            onPressed: widget.onToggleTheme,
            icon: Icon(
              widget.dark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
            ),
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: _levels.isEmpty
          ? const SizedBox.shrink()
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                for (final s in streams)
                  VolumeCard(
                    info: s,
                    percent: _percentFor(s.key),
                    onChanged: (v) => _setPercent(s.key, v),
                  ),
              ],
            ),
    );
  }
}

class VolumeCard extends StatelessWidget {
  const VolumeCard({
    super.key,
    required this.info,
    required this.percent,
    required this.onChanged,
  });

  final StreamInfo info;
  final int percent;
  final ValueChanged<int> onChanged;

  Widget _button(IconData icon, String tooltip, VoidCallback? onPressed) {
    return IconButton(
      tooltip: tooltip,
      iconSize: 28,
      style: IconButton.styleFrom(
        fixedSize: const Size(52, 52),
        foregroundColor: info.color,
        backgroundColor: info.color.withValues(alpha: 0.14),
      ),
      onPressed: onPressed,
      icon: Icon(icon),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: info.color.withValues(alpha: 0.22)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              CircleAvatar(
                backgroundColor: info.color,
                foregroundColor: Colors.white,
                child: Icon(info.icon),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(info.label, style: theme.textTheme.titleMedium),
              ),
              Text(
                '$percent%',
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _button(
                Icons.remove_rounded,
                'Lower ${info.label}',
                percent > 0 ? () => onChanged(percent - 5) : null,
              ),
              Expanded(
                child: SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    trackHeight: 14,
                    activeTrackColor: info.color,
                    inactiveTrackColor: info.color.withValues(alpha: 0.18),
                    thumbColor: info.color,
                    activeTickMarkColor: Colors.transparent,
                    inactiveTickMarkColor: Colors.transparent,
                  ),
                  child: Slider(
                    value: percent.toDouble(),
                    max: 100,
                    divisions: 20,
                    onChanged: (v) => onChanged(v.round()),
                  ),
                ),
              ),
              _button(
                Icons.add_rounded,
                'Raise ${info.label}',
                percent < 100 ? () => onChanged(percent + 5) : null,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
