import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../services/grades_service.dart';
import '../theme.dart';

Future<void> showGradesPreview(
  BuildContext context, {
  required Future<GradesSnapshot> Function() loader,
}) {
  return showDialog<void>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.55),
    builder: (context) => _GradesDialog(loader: loader),
  );
}

class _GradesDialog extends StatefulWidget {
  const _GradesDialog({required this.loader});

  final Future<GradesSnapshot> Function() loader;

  @override
  State<_GradesDialog> createState() => _GradesDialogState();
}

class _GradesDialogState extends State<_GradesDialog> {
  late Future<GradesSnapshot> _future;

  @override
  void initState() {
    super.initState();
    _future = widget.loader();
  }

  void _reload() {
    setState(() => _future = widget.loader());
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final maxW = (size.width * 0.88).clamp(420.0, 640.0);
    final maxH = (size.height * 0.88).clamp(360.0, 720.0);

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxW, maxHeight: maxH),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28),
            color: const Color(0xFF151310),
            border: Border.all(
              color: SalonTheme.sand.withValues(alpha: 0.22),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.45),
                blurRadius: 40,
                offset: const Offset(0, 18),
              ),
            ],
          ),
          child: FutureBuilder<GradesSnapshot>(
            future: _future,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) {
                return const SizedBox(
                  height: 220,
                  child: Center(
                    child: CircularProgressIndicator(
                      color: SalonTheme.sand,
                      strokeWidth: 2.4,
                    ),
                  ),
                );
              }
              if (snap.hasError || !snap.hasData) {
                return _ErrorBody(
                  message: snap.error?.toString() ?? 'Impossible de charger les notes.',
                  onRetry: _reload,
                  onClose: () => Navigator.of(context).pop(),
                );
              }
              return _GradesBody(
                data: snap.data!,
                onRefresh: _reload,
                onClose: () => Navigator.of(context).pop(),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _ErrorBody extends StatelessWidget {
  const _ErrorBody({
    required this.message,
    required this.onRetry,
    required this.onClose,
  });

  final String message;
  final VoidCallback onRetry;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 22, 24, 18),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Notes OPEI',
            style: TextStyle(
              fontFamily: SalonTheme.displayFont,
              fontSize: 26,
              fontWeight: FontWeight.w300,
              color: SalonTheme.text,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            message,
            style: const TextStyle(color: SalonTheme.danger, fontSize: 14),
          ),
          const SizedBox(height: 18),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: onClose,
                child: const Text('Fermer'),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: onRetry,
                style: FilledButton.styleFrom(
                  backgroundColor: SalonTheme.sand.withValues(alpha: 0.2),
                  foregroundColor: SalonTheme.sand,
                ),
                child: const Text('Réessayer'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _GradesBody extends StatelessWidget {
  const _GradesBody({
    required this.data,
    required this.onRefresh,
    required this.onClose,
  });

  final GradesSnapshot data;
  final VoidCallback onRefresh;
  final VoidCallback onClose;

  Color _statusColor(GradesStatus s) {
    switch (s) {
      case GradesStatus.ok:
        return SalonTheme.on;
      case GradesStatus.warn:
        return SalonTheme.amberGlow;
      case GradesStatus.bad:
        return SalonTheme.danger;
      case GradesStatus.neutral:
        return SalonTheme.sandDim;
    }
  }

  @override
  Widget build(BuildContext context) {
    final annual = data.annual;
    final verdict = data.verdict;
    final accent = _statusColor(verdict.status);
    final recent = data.recentGrades.take(8).toList();
    final goalsDone = data.goals.where((g) => g.done).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 20, 16, 0),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      data.profile.name.isEmpty
                          ? 'Notes OPEI'
                          : 'Salut ${data.profile.name}',
                      style: const TextStyle(
                        fontFamily: SalonTheme.displayFont,
                        fontSize: 26,
                        fontWeight: FontWeight.w300,
                        color: SalonTheme.text,
                        height: 1.1,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      data.profile.metaLine,
                      style: const TextStyle(
                        fontFamily: SalonTheme.uiFont,
                        fontSize: 12,
                        letterSpacing: 0.4,
                        color: SalonTheme.sandDim,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: onRefresh,
                tooltip: 'Actualiser',
                icon: const Icon(Icons.refresh, color: SalonTheme.muted),
              ),
              IconButton(
                onPressed: onClose,
                tooltip: 'Fermer',
                icon: const Icon(Icons.close, color: SalonTheme.muted),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: SalonTheme.radiusMd,
              border: Border.all(color: accent.withValues(alpha: 0.35)),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  accent.withValues(alpha: 0.14),
                  SalonTheme.bg.withValues(alpha: 0.4),
                ],
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(999),
                            color: accent.withValues(alpha: 0.18),
                          ),
                          child: Text(
                            verdict.title,
                            style: TextStyle(
                              fontFamily: SalonTheme.uiFont,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: accent,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          verdict.message,
                          style: const TextStyle(
                            color: SalonTheme.muted,
                            fontSize: 13,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                  Column(
                    children: [
                      Text(
                        GradesService.formatNote(annual.globale),
                        style: TextStyle(
                          fontFamily: SalonTheme.displayFont,
                          fontSize: 42,
                          fontWeight: FontWeight.w200,
                          color: accent,
                          height: 1,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'NOTE FINALE',
                        style: TextStyle(
                          fontFamily: SalonTheme.uiFont,
                          fontSize: 10,
                          letterSpacing: 1.6,
                          color: SalonTheme.sandDim,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Row(
            children: [
              _StatPill(
                label: 'Info',
                value: GradesService.formatNote(annual.competencesInfo),
              ),
              const SizedBox(width: 8),
              _StatPill(
                label: 'ECG',
                value: GradesService.formatNote(annual.ecgCbe),
              ),
              const SizedBox(width: 8),
              _StatPill(
                label: 'Notes',
                value: '${data.grades.length}',
              ),
              const SizedBox(width: 8),
              _StatPill(
                label: 'Objectifs',
                value: '$goalsDone/${data.goals.length}',
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 24),
          child: Text(
            'DERNIÈRES NOTES',
            style: TextStyle(
              fontFamily: SalonTheme.uiFont,
              fontSize: 11,
              fontWeight: FontWeight.w600,
              letterSpacing: 1.8,
              color: SalonTheme.sandDim,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: recent.isEmpty
              ? const Padding(
                  padding: EdgeInsets.fromLTRB(24, 8, 24, 8),
                  child: Text(
                    'Aucune note saisie pour l’instant.',
                    style: TextStyle(color: SalonTheme.muted, fontSize: 14),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
                  itemCount: recent.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 6),
                  itemBuilder: (context, i) => _GradeRow(entry: recent[i]),
                ),
        ),
        if (data.savedAt != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 6),
            child: Text(
              'Sync NAS · ${DateFormat('d MMM HH:mm', 'fr_FR').format(data.savedAt!.toLocal())}',
              style: const TextStyle(
                color: SalonTheme.sandDeep,
                fontSize: 11,
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
          child: Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: onClose,
              child: const Text('Fermer'),
            ),
          ),
        ),
      ],
    );
  }
}

class _StatPill extends StatelessWidget {
  const _StatPill({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          color: SalonTheme.bg.withValues(alpha: 0.45),
          border: Border.all(
            color: SalonTheme.line.withValues(alpha: 0.55),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
          child: Column(
            children: [
              Text(
                value,
                style: const TextStyle(
                  fontFamily: SalonTheme.displayFont,
                  fontSize: 18,
                  fontWeight: FontWeight.w300,
                  color: SalonTheme.text,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                style: const TextStyle(
                  fontFamily: SalonTheme.uiFont,
                  fontSize: 10,
                  letterSpacing: 0.8,
                  color: SalonTheme.sandDim,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GradeRow extends StatelessWidget {
  const _GradeRow({required this.entry});

  final GradeEntry entry;

  Color get _noteColor {
    if (entry.note >= 4.5) return SalonTheme.on;
    if (entry.note >= 4.0) return SalonTheme.amberGlow;
    return SalonTheme.danger;
  }

  @override
  Widget build(BuildContext context) {
    final dateLabel = entry.date == null || entry.date!.isEmpty
        ? ''
        : DateFormat('d MMM', 'fr_FR').format(
            DateTime.tryParse(entry.date!) ?? DateTime.now(),
          );

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        color: SalonTheme.bgSoft.withValues(alpha: 0.35),
        border: Border.all(
          color: SalonTheme.line.withValues(alpha: 0.4),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    entry.subject,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: SalonTheme.text,
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    [
                      if (dateLabel.isNotEmpty) dateLabel,
                      'A${entry.year} · S${entry.semester}',
                      if (entry.comment.trim().isNotEmpty) entry.comment.trim(),
                    ].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: SalonTheme.muted,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Text(
              GradesService.formatNote(entry.note),
              style: TextStyle(
                fontFamily: SalonTheme.displayFont,
                fontSize: 22,
                fontWeight: FontWeight.w300,
                color: _noteColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
