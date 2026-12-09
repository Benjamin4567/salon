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
  });

  final SalonNotification notification;
  final VoidCallback? onDone;

  @override
  State<NotifyOverlay> createState() => _NotifyOverlayState();
}

class _NotifyOverlayState extends State<NotifyOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctl;
  Timer? _auto;

  @override
  void initState() {
    super.initState();
    _ctl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    )..forward();
    _auto = Timer(
      Duration(seconds: widget.notification.displaySeconds),
      _dismiss,
    );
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

  @override
  Widget build(BuildContext context) {
    final n = widget.notification;
    final slide = CurvedAnimation(parent: _ctl, curve: Curves.easeOutCubic);
    final fade = CurvedAnimation(parent: _ctl, curve: Curves.easeOut);

    return Material(
      color: Colors.transparent,
      child: Stack(
        children: [
          // Tap hors carte = dismiss (n’empêche pas le fond veille).
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTap: _dismiss,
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
                        onClose: _dismiss,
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
  });

  final SalonNotification notification;
  final VoidCallback onClose;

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
            child: InkWell(
              onTap: onClose,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 16, 14, 16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 54,
                      height: 54,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: [
                            SalonTheme.accent.withValues(alpha: 0.45),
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
                            'MAISON',
                            style: TextStyle(
                              fontFamily: SalonTheme.uiFont,
                              color: SalonTheme.accent.withValues(alpha: 0.9),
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
                              maxLines: 3,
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
              ),
            ),
          ),
        ),
      ),
    );
  }
}
