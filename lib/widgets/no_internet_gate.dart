import 'package:flutter/material.dart';

import '../theme.dart';

/// Plein écran bloquant tant qu’il n’y a pas Internet.
class NoInternetGate extends StatelessWidget {
  const NoInternetGate({
    super.key,
    required this.online,
    required this.child,
    this.onRetry,
  });

  final bool online;
  final Widget child;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        IgnorePointer(ignoring: !online, child: child),
        if (!online)
          Positioned.fill(
            child: Material(
              color: const Color(0xF0080C14),
              child: SafeArea(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 36),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.wifi_off_rounded,
                          size: 72,
                          color: SalonTheme.sand.withValues(alpha: 0.9),
                        ),
                        const SizedBox(height: 22),
                        const Text(
                          'Aucune connexion à Internet',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: SalonTheme.text,
                            fontSize: 28,
                            fontWeight: FontWeight.w600,
                            fontFamily: SalonTheme.displayFont,
                            height: 1.2,
                          ),
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'Le tableau mural est en pause.\n'
                          'Reconnecte le réseau (Ethernet ou Wi‑Fi),\n'
                          'puis attends quelques secondes.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: SalonTheme.muted,
                            fontSize: 16,
                            height: 1.45,
                            fontFamily: SalonTheme.uiFont,
                          ),
                        ),
                        if (onRetry != null) ...[
                          const SizedBox(height: 28),
                          FilledButton.icon(
                            onPressed: onRetry,
                            style: FilledButton.styleFrom(
                              backgroundColor: SalonTheme.sand,
                              foregroundColor: const Color(0xFF0A0E16),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 22,
                                vertical: 14,
                              ),
                            ),
                            icon: const Icon(Icons.refresh),
                            label: const Text('Réessayer'),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
