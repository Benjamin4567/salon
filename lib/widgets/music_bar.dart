import 'package:flutter/material.dart';

import '../services/nest_music_service.dart';
import '../theme.dart';

/// Barre musique Nest — fine, intégrée, style hotel.
class MusicBar extends StatelessWidget {
  const MusicBar({
    super.key,
    required this.playback,
    required this.busy,
    required this.onPlayPause,
    required this.onPrevious,
    required this.onNext,
    required this.onStop,
    required this.onStart,
    this.onVolumeDown,
    this.onVolumeUp,
  });

  final NestPlayback? playback;
  final bool busy;
  final VoidCallback? onPlayPause;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;
  final VoidCallback? onStop;
  final VoidCallback? onStart;
  final VoidCallback? onVolumeDown;
  final VoidCallback? onVolumeUp;

  @override
  Widget build(BuildContext context) {
    final p = playback;
    final hasSession = p != null && (p.playing || p.hasTrack);
    final playing = p?.playing == true;
    final volPct = p?.volume == null ? null : (p!.volume! * 100).round();

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: SalonTheme.radiusMd,
        border: Border.all(
          color: hasSession
              ? SalonTheme.sand.withValues(alpha: 0.28)
              : SalonTheme.line.withValues(alpha: 0.65),
          width: 1,
        ),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            SalonTheme.bgSoft.withValues(alpha: hasSession ? 0.55 : 0.35),
            SalonTheme.bg.withValues(alpha: 0.45),
          ],
        ),
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(12, hasSession ? 8 : 10, 10, hasSession ? 6 : 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Icon(
                  Icons.graphic_eq_rounded,
                  color: hasSession ? SalonTheme.sand : SalonTheme.sandDim,
                  size: 18,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    hasSession
                        ? p.displayTitle
                        : (p?.error ?? 'Musique'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: SalonTheme.uiFont,
                      fontFamilyFallback: SalonTheme.fontFallbacks,
                      color: p?.error != null && !hasSession
                          ? SalonTheme.danger
                          : SalonTheme.text,
                      fontWeight: FontWeight.w500,
                      fontSize: 13,
                      letterSpacing: 0.15,
                    ),
                  ),
                ),
                if (busy)
                  const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                      strokeWidth: 1.5,
                      color: SalonTheme.sand,
                    ),
                  ),
              ],
            ),
            SizedBox(height: hasSession ? 4 : 8),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!hasSession)
                    _Ctrl(
                      icon: Icons.play_arrow_rounded,
                      label: 'Nest',
                      onTap: onStart,
                    )
                  else ...[
                    _Ctrl(
                      icon: Icons.volume_down_rounded,
                      onTap: onVolumeDown,
                      dense: true,
                    ),
                    _Ctrl(
                      icon: Icons.skip_previous_rounded,
                      onTap: onPrevious,
                      dense: true,
                    ),
                    _Ctrl(
                      icon: playing
                          ? Icons.pause_rounded
                          : Icons.play_arrow_rounded,
                      onTap: onPlayPause,
                      emphasize: true,
                      dense: true,
                    ),
                    _Ctrl(
                      icon: Icons.skip_next_rounded,
                      onTap: onNext,
                      dense: true,
                    ),
                    _Ctrl(
                      icon: Icons.volume_up_rounded,
                      onTap: onVolumeUp,
                      dense: true,
                    ),
                    _Ctrl(
                      icon: Icons.stop_rounded,
                      onTap: onStop,
                      dense: true,
                    ),
                  ],
                ],
              ),
            ),
            if (hasSession) ...[
              Builder(
                builder: (_) {
                  final device = (p!.deviceName ?? '').trim();
                  final parts = <String>[
                    if (device.isNotEmpty && device.toLowerCase() != 'spotify')
                      device,
                    if (volPct != null) 'Volume $volPct %',
                  ];
                  if (parts.isEmpty) return const SizedBox.shrink();
                  return Text(
                    parts.join(' · '),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: SalonTheme.uiFont,
                      fontFamilyFallback: SalonTheme.fontFallbacks,
                      color: SalonTheme.muted,
                      fontSize: 10,
                      letterSpacing: 0.3,
                      height: 1.2,
                    ),
                  );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Ctrl extends StatelessWidget {
  const _Ctrl({
    required this.icon,
    this.onTap,
    this.label,
    this.emphasize = false,
    this.dense = false,
  });

  final IconData icon;
  final VoidCallback? onTap;
  final String? label;
  final bool emphasize;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final iconSize = dense
        ? (emphasize ? 24.0 : 20.0)
        : (emphasize ? 28.0 : 22.0);
    final child = label == null
        ? Icon(
            icon,
            size: iconSize,
            color: emphasize ? SalonTheme.sand : SalonTheme.text,
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 22, color: SalonTheme.sand),
              const SizedBox(width: 6),
              Text(
                label!,
                style: const TextStyle(
                  fontFamily: SalonTheme.uiFont,
                  fontFamilyFallback: SalonTheme.fontFallbacks,
                  color: SalonTheme.sand,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                  letterSpacing: 0.4,
                ),
              ),
            ],
          );

    return Material(
      color: emphasize
          ? SalonTheme.sand.withValues(alpha: 0.12)
          : Colors.transparent,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: label != null ? 12 : (dense ? 4 : 6),
            vertical: dense ? 4 : 6,
          ),
          child: child,
        ),
      ),
    );
  }
}
