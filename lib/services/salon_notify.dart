import 'package:flutter/material.dart';

/// Notification maison affichée sur le mural (veille / accueil).
class SalonNotification {
  SalonNotification({
    required this.id,
    required this.title,
    required this.body,
    this.iconKey,
    this.priority = 3,
    this.displaySeconds = 10,
    this.sticky = false,
    this.actionId,
    this.actionLabel,
    DateTime? at,
  }) : at = at ?? DateTime.now();

  final String id;
  final String title;
  final String body;
  final String? iconKey;
  final int priority;
  final int displaySeconds;
  /// Si true : reste à l’écran jusqu’à croix / bouton d’action (pas d’auto-dismiss).
  final bool sticky;
  /// Ex. `nala_morning` / `nala_evening` — bouton d’action sur la carte.
  final String? actionId;
  final String? actionLabel;
  final DateTime at;

  bool get hasAction =>
      (actionId ?? '').trim().isNotEmpty &&
      (actionLabel ?? '').trim().isNotEmpty;

  factory SalonNotification.create({
    required String title,
    String body = '',
    String? iconKey,
    int priority = 3,
    int displaySeconds = 10,
    bool sticky = false,
    String? id,
    String? actionId,
    String? actionLabel,
  }) {
    final now = DateTime.now();
    final secs = sticky ? 0 : displaySeconds.clamp(4, 600);
    return SalonNotification(
      id: (id == null || id.trim().isEmpty)
          ? '${now.microsecondsSinceEpoch}'
          : id.trim(),
      title: title.trim().isEmpty ? 'Notification' : title.trim(),
      body: body.trim(),
      iconKey: iconKey?.trim(),
      priority: priority.clamp(1, 5),
      displaySeconds: secs,
      sticky: sticky,
      actionId: actionId?.trim(),
      actionLabel: actionLabel?.trim(),
      at: now,
    );
  }

  factory SalonNotification.fromJson(Map<String, dynamic> json) {
    final title = '${json['title'] ?? ''}'.trim();
    final body =
        '${json['body'] ?? json['message'] ?? json['msg'] ?? ''}'.trim();
    final tags = json['tags'];
    String? icon;
    if (json['icon'] != null) {
      icon = '${json['icon']}'.trim();
    } else if (tags is List && tags.isNotEmpty) {
      icon = '${tags.first}'.trim();
    } else if (tags is String && tags.trim().isNotEmpty) {
      icon = tags.split(',').first.trim();
    }
    final p = (json['priority'] as num?)?.toInt() ?? 3;
    final secs = (json['seconds'] as num?)?.toInt() ??
        (json['displaySeconds'] as num?)?.toInt() ??
        10;
    final id = '${json['id'] ?? ''}'.trim();
    return SalonNotification.create(
      id: id.isEmpty ? null : id,
      title: title.isEmpty ? 'Maison' : title,
      body: body,
      iconKey: icon,
      priority: p,
      displaySeconds: secs,
    );
  }

  IconData get icon => iconFor(iconKey, title: title, body: body);

  static IconData iconFor(
    String? key, {
    String title = '',
    String body = '',
  }) {
    final k = (key ?? '').trim().toLowerCase();
    final blob = '$k $title $body'.toLowerCase();
    if (_has(blob, const [
          'vacuum',
          'aspir',
          'roborock',
          'roomba',
          'dreame',
          'ménage',
          'menage',
        ]) ||
        k == 'cleaning_services') {
      return Icons.cleaning_services_rounded;
    }
    if (_has(blob, const ['bac', 'bin', 'poubelle', 'vider'])) {
      return Icons.delete_outline_rounded;
    }
    if (_has(blob, const ['batterie', 'battery', 'charge'])) {
      return Icons.battery_alert_rounded;
    }
    if (_has(blob, const [
          'bloque',
          'bloqué',
          'error',
          'erreur',
          'alert',
          'alarme',
          'alarm',
          'intrusion',
          'sécurité',
          'securite',
        ]) ||
        k == 'alert') {
      return Icons.warning_amber_rounded;
    }
    if (_has(blob, const ['porte', 'door', 'lock', 'serrure'])) {
      return Icons.door_front_door_rounded;
    }
    if (_has(blob, const [
      'lave',
      'machine',
      'linge',
      'washer',
      'dishwasher',
    ])) {
      return Icons.local_laundry_service_rounded;
    }
    if (_has(blob, const ['four', 'oven', 'cuisine', 'cook'])) {
      return Icons.countertops_rounded;
    }
    if (_has(blob, const [
      'temp',
      'chaud',
      'froid',
      'thermostat',
      'chauffage',
    ])) {
      return Icons.thermostat_rounded;
    }
    if (_has(blob, const ['livraison', 'colis', 'package', 'amazon', 'dhl'])) {
      return Icons.local_shipping_rounded;
    }
    if (_has(blob, const ['nala', 'chat', 'pâtée', 'patee', 'croquette', 'eau'])) {
      return Icons.pets_rounded;
    }
    if (_has(blob, const ['musique', 'spotify', 'music'])) {
      return Icons.music_note_rounded;
    }
    if (_has(blob, const ['guest', 'invité', 'invite', 'visiteur'])) {
      return Icons.person_rounded;
    }
    if (k == 'check' || k == 'done' || k == 'ok') {
      return Icons.check_circle_rounded;
    }
    return Icons.notifications_active_rounded;
  }

  static bool _has(String blob, List<String> needles) {
    for (final n in needles) {
      if (blob.contains(n)) return true;
    }
    return false;
  }
}
