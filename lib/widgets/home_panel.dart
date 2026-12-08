import 'dart:async';

import 'package:flutter/material.dart';

import '../models.dart';
import '../services/home_service.dart';
import '../theme.dart';
import 'chrome.dart';

/// Panneau lumières (désactivé par défaut — mode salon familial).
class HomePanel extends StatelessWidget {
  const HomePanel({
    super.key,
    required this.home,
    required this.busyId,
    required this.errorMessage,
    required this.onToggle,
    required this.onDismissError,
    required this.onAdjustLight,
    this.compact = false,
  });

  final HomeService home;
  final String? busyId;
  final String? errorMessage;
  final ValueChanged<String> onToggle;
  final VoidCallback onDismissError;
  final ValueChanged<String> onAdjustLight;
  /// Tuiles plus basses (colonne droite partagée avec les cartes sport).
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final devices = home.controllableDevices;

    return GlassCard(
      glow: true,
      padding: compact
          ? const EdgeInsets.fromLTRB(14, 12, 14, 10)
          : const EdgeInsets.fromLTRB(16, 16, 16, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionLabel('Lumières'),
          if (errorMessage != null) ...[
            const SizedBox(height: 8),
            Material(
              color: SalonTheme.surfaceDanger,
              borderRadius: BorderRadius.circular(14),
              child: InkWell(
                onTap: onDismissError,
                borderRadius: BorderRadius.circular(14),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      const Icon(Icons.error_outline,
                          color: SalonTheme.danger, size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          errorMessage!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: SalonTheme.danger,
                            fontSize: 12,
                            height: 1.25,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
          SizedBox(height: compact ? 8 : 12),
          LayoutBuilder(
            builder: (context, constraints) {
              // Tuiles à hauteur fixe : la carte reste courte (1–2 lumières).
              final spacing = compact ? 6.0 : 8.0;
              final cols = devices.length <= 1 ? 1 : 2;
              final tileH = compact ? 56.0 : 72.0;
              final tileW =
                  (constraints.maxWidth - spacing * (cols - 1)) / cols;
              final ratio = tileW / tileH;
              final grid = GridView.count(
                crossAxisCount: cols,
                mainAxisSpacing: spacing,
                crossAxisSpacing: spacing,
                childAspectRatio: ratio.isFinite && ratio > 0.5 ? ratio : 1.4,
                padding: EdgeInsets.zero,
                shrinkWrap: true,
                primary: false,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  for (final device in devices)
                    _DeviceTile(
                      device: device,
                      state: home.lightState(device.id),
                      busy: busyId == device.id,
                      onTap: busyId != null ? null : () => onToggle(device.id),
                      onLongPress: busyId != null || !device.isLight
                          ? null
                          : () => onAdjustLight(device.id),
                    ),
                ],
              );
              // Hors Expanded (accueil) : pas de Flexible → hauteur = contenu.
              if (compact) return grid;
              return Flexible(child: grid);
            },
          ),
        ],
      ),
    );
  }
}

class _DeviceTile extends StatelessWidget {
  const _DeviceTile({
    required this.device,
    required this.state,
    required this.busy,
    required this.onTap,
    required this.onLongPress,
  });

  final DeviceConfig device;
  final DeviceLightState state;
  final bool busy;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final on = state.on;
    final offline =
        !state.online || (state.error != null && state.error!.isNotEmpty);
    final accent = offline
        ? SalonTheme.danger
        : (on
            ? HSVColor.fromAHSV(
                    1, state.hue, state.saturation.clamp(0.2, 1), 0.85)
                .toColor()
            : SalonTheme.muted);

    return Material(
      color: offline
          ? SalonTheme.surfaceDanger
          : (on ? SalonTheme.surfaceOn : const Color(0xFF1A2433)),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: offline
                  ? SalonTheme.danger.withValues(alpha: 0.35)
                  : Colors.white.withValues(alpha: 0.08),
            ),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  if (busy)
                    const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: SalonTheme.sand,
                      ),
                    )
                  else
                    Icon(
                      offline
                          ? Icons.cloud_off_outlined
                          : (on ? Icons.lightbulb : Icons.lightbulb_outline),
                      color: accent,
                      size: 18,
                    ),
                  const Spacer(),
                  Text(
                    offline ? '!' : (on ? 'ON' : 'OFF'),
                    style: TextStyle(
                      color: offline
                          ? SalonTheme.danger
                          : (on ? SalonTheme.on : SalonTheme.muted),
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.8,
                    ),
                  ),
                ],
              ),
              const Spacer(),
              Text(
                device.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: SalonTheme.text,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  height: 1.15,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> showLightAdjustDialog(
  BuildContext context, {
  required DeviceConfig device,
  required DeviceLightState initial,
  required Future<void> Function({
    required double hue,
    required double saturation,
    required double brightness,
  }) onApply,
  required Future<void> Function() onResetWhite,
}) {
  return showDialog<void>(
    context: context,
    builder: (context) => _LightAdjustDialog(
      device: device,
      initial: initial,
      onApply: onApply,
      onResetWhite: onResetWhite,
    ),
  );
}

class _LightAdjustDialog extends StatefulWidget {
  const _LightAdjustDialog({
    required this.device,
    required this.initial,
    required this.onApply,
    required this.onResetWhite,
  });

  final DeviceConfig device;
  final DeviceLightState initial;
  final Future<void> Function({
    required double hue,
    required double saturation,
    required double brightness,
  }) onApply;
  final Future<void> Function() onResetWhite;

  @override
  State<_LightAdjustDialog> createState() => _LightAdjustDialogState();
}

class _LightAdjustDialogState extends State<_LightAdjustDialog> {
  late double _hue;
  late double _sat;
  late double _bri;
  bool _busy = false;
  String? _error;
  Timer? _debounce;

  static const _presets = <(String, double, double)>[
    ('Chaud', 35, 0.45),
    ('Rouge', 0, 0.95),
    ('Orange', 28, 0.95),
    ('Vert', 120, 0.9),
    ('Cyan', 180, 0.85),
    ('Bleu', 220, 0.95),
    ('Violet', 280, 0.9),
  ];

  @override
  void initState() {
    super.initState();
    _hue = widget.initial.hue;
    _sat = widget.initial.saturation.clamp(0.0, 1.0);
    _bri = widget.initial.brightness.clamp(0.05, 1.0);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  Color get _preview =>
      HSVColor.fromAHSV(1, _hue, _sat.clamp(0.0, 1.0), 0.95).toColor();

  void _scheduleApply() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 280), () {
      unawaited(_push());
    });
  }

  Future<void> _push() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.onApply(hue: _hue, saturation: _sat, brightness: _bri);
      if (mounted) setState(() => _busy = false);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = '$e'.replaceFirst('Bad state: ', '');
        });
      }
    }
  }

  Future<void> _white() async {
    _debounce?.cancel();
    setState(() {
      _busy = true;
      _error = null;
      _hue = 40;
      _sat = 0.08;
      _bri = 1;
    });
    try {
      await widget.onResetWhite();
      if (mounted) setState(() => _busy = false);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = '$e'.replaceFirst('Bad state: ', '');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: const Color(0xFF151922),
      title: Text(
        widget.device.name,
        style: const TextStyle(color: SalonTheme.text),
      ),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: _preview,
                    shape: BoxShape.circle,
                    border: Border.all(color: SalonTheme.line),
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'Changements appliqués tout de suite',
                    style: TextStyle(color: SalonTheme.muted, fontSize: 13),
                  ),
                ),
                if (_busy)
                  const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: SalonTheme.sand,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _busy ? null : _white,
                icon: const Icon(Icons.wb_sunny_outlined, size: 18),
                label: const Text('Blanc · intensité max'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: SalonTheme.sand,
                  side: const BorderSide(color: SalonTheme.sandDim),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final p in _presets)
                  GestureDetector(
                    onTap: () {
                      setState(() {
                        _hue = p.$2;
                        _sat = p.$3;
                      });
                      _scheduleApply();
                    },
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: HSVColor.fromAHSV(1, p.$2, p.$3, 0.95)
                            .toColor(),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: (_hue - p.$2).abs() < 8
                              ? SalonTheme.sand
                              : SalonTheme.line,
                          width: (_hue - p.$2).abs() < 8 ? 2 : 1,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 18),
            const Text('Teinte', style: TextStyle(color: SalonTheme.sand)),
            SliderTheme(
              data: SliderTheme.of(context).copyWith(
                activeTrackColor: SalonTheme.sand,
                inactiveTrackColor: SalonTheme.line,
                thumbColor: _preview,
              ),
              child: Slider(
                value: _hue,
                min: 0,
                max: 360,
                onChanged: (v) {
                  setState(() {
                    _hue = v;
                    if (_sat < 0.15) _sat = 0.85;
                  });
                  _scheduleApply();
                },
              ),
            ),
            const Text(
              'Intensité',
              style: TextStyle(color: SalonTheme.sand),
            ),
            SliderTheme(
              data: SliderTheme.of(context).copyWith(
                activeTrackColor: SalonTheme.on,
                inactiveTrackColor: SalonTheme.line,
                thumbColor: SalonTheme.on,
              ),
              child: Slider(
                value: _bri,
                min: 0.05,
                max: 1,
                label: '${(_bri * 100).round()}%',
                onChanged: (v) {
                  setState(() => _bri = v);
                  _scheduleApply();
                },
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: const TextStyle(color: SalonTheme.danger, fontSize: 12),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Fermer'),
        ),
      ],
    );
  }
}
