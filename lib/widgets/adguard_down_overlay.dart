import 'package:flutter/material.dart';

import '../services/adguard_health_service.dart';
import '../theme.dart';

/// Alerte plein écran AdGuard (down ou protection off).
class AdGuardDownOverlay extends StatelessWidget {
  const AdGuardDownOverlay({
    super.key,
    required this.kind,
    required this.host,
    this.detail,
    this.onRetry,
    this.onEnableProtection,
    this.awaitingRemoteApproval = false,
  });

  final AdGuardAlertKind kind;
  final String host;
  final String? detail;
  final VoidCallback? onRetry;
  final VoidCallback? onEnableProtection;
  final bool awaitingRemoteApproval;

  @override
  Widget build(BuildContext context) {
    final down = kind == AdGuardAlertKind.down;
    final accent = down ? SalonTheme.danger : const Color(0xFFFFB347);
    final title = down
        ? 'AdGuard Home hors ligne'
        : 'Protection AdGuard désactivée';
    final body = down
        ? 'Un DNS (primaire et/ou secondaire) ne répond plus.\n'
            'Internet peut être coupé sur tous les appareils.'
        : 'AdGuard tourne, mais le filtrage est coupé.\n'
            'Les pubs / trackers ne sont plus bloqués.';
    final icon = down ? Icons.dns_rounded : Icons.shield_outlined;

    return Positioned.fill(
      child: Material(
        color: down ? const Color(0xF0100508) : const Color(0xF0181008),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 36, vertical: 28),
            child: Column(
              children: [
                const Spacer(flex: 2),
                Container(
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: accent.withValues(alpha: 0.18),
                    border: Border.all(
                      color: accent.withValues(alpha: 0.7),
                      width: 2,
                    ),
                  ),
                  child: Icon(icon, size: 48, color: accent),
                ),
                const SizedBox(height: 28),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: SalonTheme.displayFont,
                    color: Colors.white,
                    fontSize: 34,
                    fontWeight: FontWeight.w300,
                    height: 1.15,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  body,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.72),
                    fontSize: 17,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 22),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.1),
                    ),
                  ),
                  child: Column(
                    children: [
                      Text(
                        host.isEmpty ? 'Hôte non configuré' : host,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: accent,
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                          letterSpacing: 0.4,
                        ),
                      ),
                      if ((detail ?? '').trim().isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          detail!.trim(),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.5),
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 28),
                if (awaitingRemoteApproval) ...[
                  Text(
                    'En attente de confirmation\nsur le téléphone (empreinte + PIN)…',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.7),
                      fontSize: 15,
                      height: 1.35,
                    ),
                  ),
                ] else ...[
                  if (!down && onEnableProtection != null)
                    FilledButton.icon(
                      onPressed: onEnableProtection,
                      style: FilledButton.styleFrom(
                        backgroundColor: accent,
                        foregroundColor: const Color(0xFF1A1208),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 22,
                          vertical: 14,
                        ),
                      ),
                      icon: const Icon(Icons.shield_rounded),
                      label: const Text(
                        'Réactiver la protection',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  if (onRetry != null) ...[
                    if (!down && onEnableProtection != null)
                      const SizedBox(height: 12),
                    TextButton.icon(
                      onPressed: onRetry,
                      icon: Icon(
                        Icons.refresh_rounded,
                        color: Colors.white.withValues(alpha: 0.75),
                      ),
                      label: Text(
                        'Réessayer',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.85),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ],
                const Spacer(flex: 3),
                Text(
                  down
                      ? 'Contrôle par IP (sans DNS) — primaire + secondaire Pi.'
                      : 'Réactivation : confirmation téléphone (empreinte + PIN 1234).',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.35),
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
