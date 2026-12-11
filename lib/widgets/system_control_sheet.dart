import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../services/app_version.dart';
import '../services/salon_notify.dart';
import '../theme.dart';

/// Panneau système (glisser depuis le haut).
class SystemControlSheet extends StatelessWidget {
  const SystemControlSheet({
    super.key,
    required this.onClose,
    required this.onPowerOff,
    required this.onReboot,
    required this.onRestartApp,
    this.onScreenOff,
    this.onRefresh,
    this.doNotDisturb = false,
    this.onToggleDoNotDisturb,
    this.healthWifi,
    this.healthAdmin,
    this.healthTime,
    this.brightness,
    this.onBrightness,
    this.backlightAvailable = false,
    this.lastNotification,
  });

  final VoidCallback onClose;
  final VoidCallback onPowerOff;
  final VoidCallback onReboot;
  final VoidCallback onRestartApp;
  /// Éteint seulement l’écran (réveil au tactile).
  final VoidCallback? onScreenOff;
  final VoidCallback? onRefresh;
  final bool doNotDisturb;
  final VoidCallback? onToggleDoNotDisturb;
  final String? healthWifi;
  final String? healthAdmin;
  final String? healthTime;
  final double? brightness;
  final ValueChanged<double>? onBrightness;
  final bool backlightAvailable;
  final SalonNotification? lastNotification;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: Column(
        children: [
          Container(
            width: double.infinity,
            decoration: const BoxDecoration(
              color: Color(0xFF151922),
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
              border: Border(
                bottom: BorderSide(color: SalonTheme.line),
                left: BorderSide(color: SalonTheme.line),
                right: BorderSide(color: SalonTheme.line),
              ),
            ),
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 48,
                        height: 5,
                        decoration: BoxDecoration(
                          color: SalonTheme.line,
                          borderRadius: BorderRadius.circular(99),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'Système',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: SalonTheme.text,
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'v${AppVersion.label}'
                      '${AppVersion.builtAt != null ? ' · ${AppVersion.builtAt}' : ''}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: SalonTheme.muted,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 14),
                    if (lastNotification != null) ...[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1B202B),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: SalonTheme.accent.withValues(alpha: 0.28),
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              lastNotification!.icon,
                              color: SalonTheme.accent,
                              size: 22,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Dernière notification',
                                    style: TextStyle(
                                      color: SalonTheme.sandDim,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      letterSpacing: 0.6,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    lastNotification!.title,
                                    style: const TextStyle(
                                      color: SalonTheme.text,
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  if (lastNotification!.body.isNotEmpty) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      lastNotification!.body,
                                      maxLines: 3,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: SalonTheme.muted,
                                        fontSize: 13,
                                        height: 1.3,
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: 6),
                                  Text(
                                    DateFormat('HH:mm · EEE d MMM', 'fr_FR')
                                        .format(lastNotification!.at),
                                    style: const TextStyle(
                                      color: SalonTheme.sandDim,
                                      fontSize: 11,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],
                    if (onBrightness != null && brightness != null) ...[
                      Row(
                        children: [
                          const Icon(
                            Icons.brightness_6_outlined,
                            color: SalonTheme.sand,
                            size: 22,
                          ),
                          const SizedBox(width: 10),
                          const Expanded(
                            child: Text(
                              'Luminosité écran',
                              style: TextStyle(
                                color: SalonTheme.text,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          Text(
                            '${(brightness! * 100).round()}%',
                            style: const TextStyle(
                              color: SalonTheme.sand,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      SliderTheme(
                        data: SliderTheme.of(context).copyWith(
                          activeTrackColor: SalonTheme.sand,
                          inactiveTrackColor: SalonTheme.line,
                          thumbColor: SalonTheme.sand,
                          overlayColor:
                              SalonTheme.sand.withValues(alpha: 0.15),
                        ),
                        child: Slider(
                          value: brightness!.clamp(0.05, 1.0),
                          min: 0.05,
                          max: 1.0,
                          onChanged: onBrightness,
                        ),
                      ),
                      if (!backlightAvailable)
                        const Padding(
                          padding: EdgeInsets.only(bottom: 8),
                          child: Text(
                            'Backlight non détecté — vérifie /sys/class/backlight',
                            style: TextStyle(
                              color: SalonTheme.danger,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      const SizedBox(height: 6),
                    ],
                    if (healthWifi != null || healthAdmin != null) ...[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1B202B),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (healthWifi != null)
                              Text(
                                healthWifi!,
                                style: const TextStyle(
                                  color: SalonTheme.muted,
                                  fontSize: 12,
                                ),
                              ),
                            if (healthAdmin != null) ...[
                              const SizedBox(height: 4),
                              Text(
                                'Admin $healthAdmin',
                                style: const TextStyle(
                                  color: SalonTheme.sand,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                            if (healthTime != null) ...[
                              const SizedBox(height: 4),
                              Text(
                                'Heure $healthTime',
                                style: const TextStyle(
                                  color: SalonTheme.sandDim,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      alignment: WrapAlignment.center,
                      children: [
                        if (onScreenOff != null)
                          _SysAction(
                            icon: Icons.tv_off_rounded,
                            label: 'Écran off',
                            color: SalonTheme.sand,
                            onTap: onScreenOff!,
                          ),
                        _SysAction(
                          icon: Icons.power_settings_new,
                          label: 'Éteindre',
                          color: SalonTheme.danger,
                          onTap: onPowerOff,
                        ),
                        _SysAction(
                          icon: Icons.restart_alt,
                          label: 'Redémarrer',
                          color: SalonTheme.sand,
                          onTap: onReboot,
                        ),
                        _SysAction(
                          icon: Icons.refresh,
                          label: 'Relancer app',
                          color: SalonTheme.on,
                          onTap: onRestartApp,
                        ),
                        if (onRefresh != null)
                          _SysAction(
                            icon: Icons.sync,
                            label: 'Actualiser',
                            color: SalonTheme.muted,
                            onTap: onRefresh!,
                          ),
                        if (onToggleDoNotDisturb != null)
                          _SysAction(
                            icon: doNotDisturb
                                ? Icons.nights_stay
                                : Icons.nights_stay_outlined,
                            label: doNotDisturb ? 'Nuit on' : 'Ne pas déranger',
                            color: doNotDisturb
                                ? SalonTheme.sand
                                : SalonTheme.muted,
                            onTap: onToggleDoNotDisturb!,
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    TextButton(
                      onPressed: onClose,
                      child: const Text(
                        'Fermer',
                        style: TextStyle(color: SalonTheme.muted),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onClose,
              onVerticalDragEnd: (details) {
                if ((details.primaryVelocity ?? 0) < -200) onClose();
              },
              child: Container(color: Colors.black54),
            ),
          ),
        ],
      ),
    );
  }
}

class _SysAction extends StatelessWidget {
  const _SysAction({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFF1B202B),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: SizedBox(
          width: 148,
          height: 96,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: color, size: 28),
              const SizedBox(height: 8),
              Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(color: color, fontSize: 13),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<bool> confirmSystemAction(
  BuildContext context, {
  required String title,
  required String message,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) {
      return AlertDialog(
        backgroundColor: const Color(0xFF151922),
        title: Text(title, style: const TextStyle(color: SalonTheme.text)),
        content: Text(message, style: const TextStyle(color: SalonTheme.muted)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(
              backgroundColor: SalonTheme.danger,
              foregroundColor: Colors.white,
            ),
            child: const Text('Confirmer'),
          ),
        ],
      );
    },
  );
  return result == true;
}
