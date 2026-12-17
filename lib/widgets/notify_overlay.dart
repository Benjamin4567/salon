import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';

import '../services/salon_notify.dart';
import '../theme.dart';

/// Bandeau notification maison — lisible en veille, auto-dismiss.
class NotifyOverlay extends StatefulWidget {
  const NotifyOverlay({
    super.key,
    required this.notification,
    this.onDone,
    this.onAction,
  });

  final SalonNotification notification;
  final VoidCallback? onDone;
  final Future<void> Function(String actionId)? onAction;

  @override
  State<NotifyOverlay> createState() => _NotifyOverlayState();
}

class _NotifyOverlayState extends State<NotifyOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctl;
  Timer? _auto;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _ctl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    )..forward();
    // Sticky (Nala, etc.) : uniquement croix ou bouton d’action.
    if (!widget.notification.sticky &&
        widget.notification.displaySeconds > 0) {
      _auto = Timer(
        Duration(seconds: widget.notification.displaySeconds),
        _dismiss,
      );
    }
  }

  @override
  void dispose() {
    _auto?.cancel();
    _ctl.dispose();
    super.dispose();
  }

  Future<void> _dismiss() async {
    if (!mounted) return;
    _auto?.cancel();
    await _ctl.reverse();
    if (!mounted) return;
    widget.onDone?.call();
  }

  Future<void> _runAction() async {
    final id = widget.notification.actionId?.trim() ?? '';
    if (id.isEmpty || _busy) return;
    setState(() => _busy = true);
    try {
      await widget.onAction?.call(id);
    } finally {
      if (mounted) await _dismiss();
    }
  }

  @override
  Widget build(BuildContext context) {
    final n = widget.notification;
    final slide = CurvedAnimation(parent: _ctl, curve: Curves.easeOutCubic);
    final fade = CurvedAnimation(parent: _ctl, curve: Curves.easeOut);

    return Material(
      color: Colors.transparent,
      child: Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTap: n.hasAction ? null : _dismiss,
              child: FadeTransition(
                opacity: fade.drive(Tween(begin: 0, end: 0.28)),
                child: const ColoredBox(color: Colors.black),
              ),
            ),
          ),
          SafeArea(
            child: Align(
              alignment: const Alignment(0, -0.72),
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, -0.35),
                  end: Offset.zero,
                ).animate(slide),
                child: FadeTransition(
                  opacity: fade,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 28),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 560),
                      child: _NotifyCard(
                        notification: n,
                        busy: _busy,
                        onClose: _dismiss,
                        onAction: n.hasAction ? _runAction : null,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NotifyCard extends StatelessWidget {
  const _NotifyCard({
    required this.notification,
    required this.onClose,
    this.onAction,
    this.busy = false,
  });

  final SalonNotification notification;
  final VoidCallback onClose;
  final VoidCallback? onAction;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final n = notification;
    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            color: const Color(0xD6121A28),
            border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
            boxShadow: [
              BoxShadow(
                color: SalonTheme.accent.withValues(alpha: 0.22),
                blurRadius: 28,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 14, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 54,
                        height: 54,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: RadialGradient(
                            colors: [
                              const Color(0xFFFF8FAB).withValues(alpha: 0.5),
                              SalonTheme.accent.withValues(alpha: 0.08),
                            ],
                          ),
                        ),
                        child: Icon(n.icon, color: Colors.white, size: 28),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              n.actionId?.startsWith('nala') == true
                                  ? 'NALA'
                                  : 'MAISON',
                              style: TextStyle(
                                fontFamily: SalonTheme.uiFont,
                                color: n.actionId?.startsWith('nala') == true
                                    ? const Color(0xFFFF8FAB)
                                    : SalonTheme.accent.withValues(alpha: 0.9),
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.6,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              n.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontFamily: SalonTheme.displayFont,
                                fontFamilyFallback: SalonTheme.fontFallbacks,
                                color: Colors.white,
                                fontSize: 26,
                                fontWeight: FontWeight.w400,
                                height: 1.15,
                              ),
                            ),
                            if (n.body.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Text(
                                n.body,
                                maxLines: 4,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontFamily: SalonTheme.uiFont,
                                  color: Colors.white.withValues(alpha: 0.78),
                                  fontSize: 15,
                                  height: 1.3,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: onClose,
                        icon: Icon(
                          Icons.close_rounded,
                          color: Colors.white.withValues(alpha: 0.55),
                        ),
                      ),
                    ],
                  ),
                  if (onAction != null) ...[
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: busy ? null : onAction,
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFFFF8FAB),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: busy
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.4,
                                  color: Colors.white,
                                ),
                              )
                            : Text(
                                n.actionLabel ?? 'Fait',
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.4,
                                ),
                              ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
