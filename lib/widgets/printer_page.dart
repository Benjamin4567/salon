import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';

import '../services/ha_3d_printer.dart';
import '../theme.dart';
import 'chrome.dart';
import 'printer_3d_icon.dart';

/// Page mural dédiée à l'imprimante 3D Prusa MK4 (Home Assistant).
class PrinterPage extends StatefulWidget {
  const PrinterPage({super.key});

  @override
  State<PrinterPage> createState() => _PrinterPageState();
}

class _PrinterPageState extends State<PrinterPage> {
  final _svc = Ha3dPrinterService();
  Ha3dPrinterSnapshot _snap = const Ha3dPrinterSnapshot();
  bool _loading = true;
  bool _busy = false;
  Timer? _poll;
  String? _actionError;

  @override
  void initState() {
    super.initState();
    unawaited(_refresh());
    _poll = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!mounted || _busy) return;
      unawaited(_refresh(silent: true));
    });
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  Future<void> _refresh({bool silent = false}) async {
    if (!silent && mounted) setState(() => _loading = true);
    final snap = await _svc.fetch();
    if (!mounted) return;
    setState(() {
      _snap = snap;
      _loading = false;
      if (snap.error == null) _actionError = null;
    });
  }

  Future<void> _press(Ha3dPrinterButton button) async {
    if (_busy || !button.available) return;
    final ok = await _confirmPrinterAction(button);
    if (ok != true || !mounted) return;
    setState(() {
      _busy = true;
      _actionError = null;
    });
    final snap = await _svc.press(button.id);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _snap = snap.hasData ? snap : _snap;
      _actionError = snap.error;
    });
  }

  Future<bool> _confirmPrinterAction(Ha3dPrinterButton button) async {
    final copy = _confirmCopy(button);
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => AlertDialog(
        backgroundColor: SalonTheme.bgElevated,
        title: Text(
          copy.title,
          style: const TextStyle(
            color: SalonTheme.text,
            fontFamily: SalonTheme.uiFont,
          ),
        ),
        content: Text(
          copy.body,
          style: const TextStyle(
            color: SalonTheme.muted,
            fontFamily: SalonTheme.uiFont,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Non'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
              backgroundColor: copy.danger ? SalonTheme.danger : SalonTheme.accent,
              foregroundColor: Colors.white,
            ),
            child: Text(copy.confirm),
          ),
        ],
      ),
    );
    return result == true;
  }

  ({String title, String body, String confirm, bool danger}) _confirmCopy(
    Ha3dPrinterButton button,
  ) {
    final id = button.id.toLowerCase();
    if (id.contains('annuler')) {
      return (
        title: 'Annuler l’impression ?',
        body: 'La tâche en cours sur la Prusa MK4 sera arrêtée.',
        confirm: 'Oui, annuler',
        danger: true,
      );
    }
    if (id.contains('pause')) {
      return (
        title: 'Mettre en pause ?',
        body: 'L’impression en cours sur la Prusa MK4 sera mise en pause.',
        confirm: 'Oui, pause',
        danger: false,
      );
    }
    if (id.endsWith('_2') || id.contains('continue')) {
      return (
        title: 'Continuer l’impression ?',
        body: 'La Prusa MK4 reprendra la tâche après l’attente en cours.',
        confirm: 'Oui, continuer',
        danger: false,
      );
    }
    if (id.contains('reprendre')) {
      return (
        title: 'Reprendre l’impression ?',
        body: 'La Prusa MK4 reprendra l’impression en pause.',
        confirm: 'Oui, reprendre',
        danger: false,
      );
    }
    return (
      title: '${button.name} ?',
      body: 'Cette action sera envoyée directement à la Prusa MK4.',
      confirm: 'Oui, confirmer',
      danger: false,
    );
  }

  Color get _accent {
    return switch (_snap.state) {
      'printing' => SalonTheme.on,
      'paused' || 'attention' => const Color(0xFFE8B86D),
      'error' || 'stopped' => SalonTheme.danger,
      'finished' => SalonTheme.accent,
      _ => SalonTheme.accent,
    };
  }

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      glow: true,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Header(
            snap: _snap,
            accent: _accent,
            loading: _loading || _busy,
            onRefresh: () => unawaited(_refresh()),
          ),
          if (_snap.error != null || _actionError != null) ...[
            const SizedBox(height: 8),
            Text(
              _actionError ?? _snap.error ?? '',
              style: const TextStyle(
                color: SalonTheme.danger,
                fontFamily: SalonTheme.uiFont,
                fontSize: 13,
              ),
            ),
          ],
          const SizedBox(height: 12),
          Expanded(
            child: _loading && !_snap.hasData
                ? const Center(
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(flex: 5, child: _JobColumn(snap: _snap, accent: _accent, onPress: _press)),
                      const SizedBox(width: 12),
                      Expanded(flex: 6, child: _SensorsColumn(snap: _snap)),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.snap,
    required this.accent,
    required this.loading,
    required this.onRefresh,
  });

  final Ha3dPrinterSnapshot snap;
  final Color accent;
  final bool loading;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Printer3dIcon(color: accent, size: 28),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                snap.name,
                style: const TextStyle(
                  fontFamily: SalonTheme.displayFont,
                  fontSize: 24,
                  fontWeight: FontWeight.w300,
                  color: Colors.white,
                ),
              ),
              Text(
                'Home Assistant · PrusaLink · ${snap.entities.length} entités',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.55),
                  fontFamily: SalonTheme.uiFont,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: accent.withValues(alpha: 0.18),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: accent.withValues(alpha: 0.45)),
          ),
          child: Text(
            snap.stateLabel.toUpperCase(),
            style: TextStyle(
              color: accent,
              fontFamily: SalonTheme.uiFont,
              fontWeight: FontWeight.w700,
              fontSize: 12,
              letterSpacing: 0.4,
            ),
          ),
        ),
        const SizedBox(width: 6),
        IconButton(
          onPressed: loading ? null : onRefresh,
          icon: loading
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.refresh_rounded),
          color: SalonTheme.muted,
        ),
      ],
    );
  }
}

class _JobColumn extends StatelessWidget {
  const _JobColumn({
    required this.snap,
    required this.accent,
    required this.onPress,
  });

  final Ha3dPrinterSnapshot snap;
  final Color accent;
  final Future<void> Function(Ha3dPrinterButton button) onPress;

  @override
  Widget build(BuildContext context) {
    final progress = snap.progress;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: ColoredBox(
              color: Colors.black.withValues(alpha: 0.28),
              child: snap.previewOk && snap.previewPath != null
                  ? Image.file(
                      File(snap.previewPath!),
                      fit: BoxFit.contain,
                      gaplessPlayback: true,
                      errorBuilder: (_, __, ___) => const _PreviewEmpty(),
                    )
                  : const _PreviewEmpty(),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          snap.filename == '—' ? 'Aucun fichier en cours' : snap.filename,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Colors.white,
            fontFamily: SalonTheme.uiFont,
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  value: progress == null ? 0 : (progress.clamp(0, 100) / 100),
                  minHeight: 10,
                  backgroundColor: Colors.white.withValues(alpha: 0.08),
                  color: accent,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Text(
              progress == null ? '—' : '${progress.round()} %',
              style: const TextStyle(
                color: Colors.white,
                fontFamily: SalonTheme.uiFont,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          'Début ${snap.started}  ·  Fin ${snap.finished}',
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.62),
            fontFamily: SalonTheme.uiFont,
            fontSize: 12,
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final b in snap.buttons)
              _ActionChip(
                button: b,
                onTap: () => unawaited(onPress(b)),
              ),
          ],
        ),
      ],
    );
  }
}

class _PreviewEmpty extends StatelessWidget {
  const _PreviewEmpty();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.view_in_ar_rounded,
            size: 42,
            color: Colors.white.withValues(alpha: 0.28),
          ),
          const SizedBox(height: 8),
          Text(
            'Aperçu indisponible',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.45),
              fontFamily: SalonTheme.uiFont,
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionChip extends StatelessWidget {
  const _ActionChip({required this.button, required this.onTap});

  final Ha3dPrinterButton button;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cancel = button.id.contains('annuler');
    final color = cancel ? SalonTheme.danger : SalonTheme.accent;
    return Opacity(
      opacity: button.available ? 1 : 0.38,
      child: Material(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: button.available ? onTap : null,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Text(
              button.name,
              style: TextStyle(
                color: color,
                fontFamily: SalonTheme.uiFont,
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SensorsColumn extends StatelessWidget {
  const _SensorsColumn({required this.snap});

  final Ha3dPrinterSnapshot snap;

  @override
  Widget build(BuildContext context) {
    final tiles = <(String, String, IconData)>[
      ('Buse', _pair(snap.nozzle, snap.nozzleTarget), Icons.whatshot_rounded),
      ('Plateau', _pair(snap.bed, snap.bedTarget), Icons.crop_square_rounded),
      ('Matériau', snap.material, Icons.science_outlined),
      ('Vitesse', snap.speed, Icons.speed_rounded),
      ('Débit', snap.flow, Icons.water_rounded),
      ('Ventilo buse', snap.fanHotend, Icons.air_rounded),
      ('Ventilo print', snap.fanPrint, Icons.toys_rounded),
      ('Position', 'X ${snap.x} · Y ${snap.y} · Z ${snap.z}', Icons.open_with_rounded),
      ('Buse Ø', snap.nozzleDiameter, Icons.radio_button_unchecked),
      ('Extrusion min.', snap.minExtrusion, Icons.thermostat_rounded),
      ('MMU', snap.mmu, Icons.account_tree_outlined),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final t in tiles)
              SizedBox(
                width: 168,
                child: _MetricTile(label: t.$1, value: t.$2, icon: t.$3),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          'Toutes les entités Home Assistant',
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.7),
            fontFamily: SalonTheme.uiFont,
            fontWeight: FontWeight.w700,
            fontSize: 12,
          ),
        ),
        const SizedBox(height: 6),
        Expanded(
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(14),
            ),
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              itemCount: snap.entities.length,
              separatorBuilder: (_, __) => Divider(
                height: 10,
                color: Colors.white.withValues(alpha: 0.06),
              ),
              itemBuilder: (context, i) {
                final e = snap.entities[i];
                return Row(
                  children: [
                    Expanded(
                      child: Text(
                        e.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontFamily: SalonTheme.uiFont,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      e.display,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.78),
                        fontFamily: SalonTheme.uiFont,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ],
    );
  }

  String _pair(String current, String target) {
    if (current == '—' && target == '—') return '—';
    if (target == '—') return current;
    return '$current → $target';
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 16, color: SalonTheme.accent),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.5),
                    fontFamily: SalonTheme.uiFont,
                    fontSize: 10,
                  ),
                ),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontFamily: SalonTheme.uiFont,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
