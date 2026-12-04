import 'package:flutter/material.dart';

import '../models.dart';
import '../theme.dart';
import 'chrome.dart';

/// Page mural : annonces préenregistrées → ntfy.
class AnnouncePage extends StatefulWidget {
  const AnnouncePage({
    super.key,
    required this.announcements,
    required this.configured,
    required this.onSend,
  });

  final List<AnnouncementPreset> announcements;
  final bool configured;
  final Future<void> Function(AnnouncementPreset preset) onSend;

  @override
  State<AnnouncePage> createState() => _AnnouncePageState();
}

class _AnnouncePageState extends State<AnnouncePage> {
  String? _selectedId;
  bool _sending = false;
  String? _feedback;
  bool _feedbackError = false;

  AnnouncementPreset? get _selected {
    final id = _selectedId;
    if (id == null) return null;
    for (final a in widget.announcements) {
      if (a.id == id) return a;
    }
    return null;
  }

  Future<void> _send() async {
    final preset = _selected;
    if (preset == null || _sending) return;
    setState(() {
      _sending = true;
      _feedback = null;
    });
    try {
      await widget.onSend(preset);
      if (!mounted) return;
      setState(() {
        _feedback = 'Envoyé : ${preset.title}';
        _feedbackError = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _feedback = '$e'.replaceFirst('Bad state: ', '');
        _feedbackError = true;
      });
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  IconData _iconFor(String key) {
    return switch (key) {
      'restaurant' => Icons.restaurant_rounded,
      'directions_run' => Icons.directions_run_rounded,
      'school' => Icons.school_rounded,
      'stairs' => Icons.stairs_rounded,
      'bedtime' => Icons.bedtime_rounded,
      'campaign' => Icons.campaign_rounded,
      _ => Icons.campaign_rounded,
    };
  }

  @override
  Widget build(BuildContext context) {
    final items = widget.announcements;
    return GlassCard(
      glow: true,
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Annonces',
                  style: TextStyle(
                    fontFamily: SalonTheme.displayFont,
                    fontSize: 26,
                    fontWeight: FontWeight.w300,
                    color: Colors.white,
                  ),
                ),
              ),
              if (!widget.configured)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: SalonTheme.danger.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Text(
                    'Configure le topic ntfy dans le portail',
                    style: TextStyle(
                      color: SalonTheme.danger,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Choisis une annonce, puis Envoyer — notification sur tous les téléphones abonnés.',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.55),
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 14),
          Expanded(
            child: items.isEmpty
                ? const Center(
                    child: Text(
                      'Aucune annonce configurée',
                      style: TextStyle(color: SalonTheme.muted),
                    ),
                  )
                : GridView.builder(
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      mainAxisSpacing: 12,
                      crossAxisSpacing: 12,
                      childAspectRatio: 1.55,
                    ),
                    itemCount: items.length,
                    itemBuilder: (context, i) {
                      final a = items[i];
                      final selected = a.id == _selectedId;
                      return Material(
                        color: selected
                            ? SalonTheme.accent.withValues(alpha: 0.22)
                            : Colors.white.withValues(alpha: 0.06),
                        borderRadius: BorderRadius.circular(18),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(18),
                          onTap: () => setState(() {
                            _selectedId = a.id;
                            _feedback = null;
                          }),
                          child: Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: selected
                                    ? SalonTheme.accent.withValues(alpha: 0.65)
                                    : Colors.white.withValues(alpha: 0.08),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  _iconFor(a.icon),
                                  color: selected
                                      ? SalonTheme.sand
                                      : Colors.white.withValues(alpha: 0.75),
                                  size: 26,
                                ),
                                const Spacer(),
                                Text(
                                  a.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w600,
                                    fontSize: selected ? 16 : 14,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  a.body,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.45),
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
          if (_feedback != null) ...[
            const SizedBox(height: 8),
            Text(
              _feedback!,
              style: TextStyle(
                color: _feedbackError ? SalonTheme.danger : SalonTheme.on,
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
          ],
          const SizedBox(height: 10),
          SizedBox(
            height: 52,
            child: FilledButton.icon(
              onPressed: (!widget.configured ||
                      _selected == null ||
                      _sending)
                  ? null
                  : () => _send(),
              style: FilledButton.styleFrom(
                backgroundColor: SalonTheme.accent,
                foregroundColor: Colors.white,
                disabledBackgroundColor: Colors.white.withValues(alpha: 0.08),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              icon: _sending
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.send_rounded),
              label: Text(
                _sending
                    ? 'Envoi…'
                    : (_selected == null
                        ? 'Choisir une annonce'
                        : 'Envoyer « ${_selected!.title} »'),
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
