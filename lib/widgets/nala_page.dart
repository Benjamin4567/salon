import 'dart:async';

import 'package:flutter/material.dart';

import '../services/nala_feed_store.dart';
import '../theme.dart';
import 'chrome.dart';

class _NalaTask {
  const _NalaTask({
    required this.id,
    required this.hour,
    required this.label,
    required this.detail,
    required this.icon,
    required this.tint,
  });

  final String id;
  final String hour;
  final String label;
  final String detail;
  final IconData icon;
  final Color tint;
}

/// Planning d'alimentation de Nala — cases cochables (semaine en cours).
class NalaPage extends StatefulWidget {
  const NalaPage({super.key});

  static const _days = [
    'Lun',
    'Mar',
    'Mer',
    'Jeu',
    'Ven',
    'Sam',
    'Dim',
  ];

  static const _tasks = [
    _NalaTask(
      id: 'eau8',
      hour: '8h',
      label: 'Changer l\'eau',
      detail: '1× / jour',
      icon: Icons.water_drop_rounded,
      tint: Color(0xFF7EB6FF),
    ),
    _NalaTask(
      id: 'croq8',
      hour: '8h',
      label: '60g de croquettes',
      detail: '½ gobelet orange · à disposition',
      icon: Icons.rice_bowl_rounded,
      tint: Color(0xFFFFB86B),
    ),
    _NalaTask(
      id: 'pate8',
      hour: '8h',
      label: '50g de pâtée',
      detail: '',
      icon: Icons.restaurant_rounded,
      tint: Color(0xFFFF8FAB),
    ),
    _NalaTask(
      id: 'pate12',
      hour: '12h',
      label: '50g de pâtée',
      detail: '',
      icon: Icons.restaurant_rounded,
      tint: Color(0xFFFFB86B),
    ),
    _NalaTask(
      id: 'pate18',
      hour: '18h',
      label: '50g de pâtée',
      detail: '',
      icon: Icons.restaurant_rounded,
      tint: Color(0xFF8FCF9A),
    ),
  ];

  @override
  State<NalaPage> createState() => _NalaPageState();
}

class _NalaPageState extends State<NalaPage> {
  Set<String> _checks = {};
  bool _loading = true;
  late DateTime _now;

  @override
  void initState() {
    super.initState();
    _now = DateTime.now();
    unawaited(_load());
  }

  Future<void> _load() async {
    final checks = await NalaFeedStore.loadChecks(_now);
    if (!mounted) return;
    setState(() {
      _checks = checks;
      _loading = false;
    });
  }

  Future<void> _toggle(String taskId, int day) async {
    final key = NalaFeedStore.checkKey(taskId, day);
    setState(() {
      if (_checks.contains(key)) {
        _checks = {..._checks}..remove(key);
      } else {
        _checks = {..._checks, key};
      }
    });
    await NalaFeedStore.saveChecks(_checks, _now);
  }

  Future<void> _resetWeek() async {
    setState(() => _checks = {});
    await NalaFeedStore.saveChecks(_checks, _now);
  }

  Color _rowBg(String hour) {
    return switch (hour) {
      '8h' => const Color(0xFF7EB6FF).withValues(alpha: 0.14),
      '12h' => const Color(0xFFFFB86B).withValues(alpha: 0.14),
      '18h' => const Color(0xFF8FCF9A).withValues(alpha: 0.14),
      _ => Colors.white.withValues(alpha: 0.05),
    };
  }

  @override
  Widget build(BuildContext context) {
    final todayMon0 = _now.weekday - 1;
    final age = NalaFeedStore.ageLabel(_now);
    final birth = NalaFeedStore.birthLabelFr();

    return GlassCard(
      glow: true,
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Header(
            birth: birth,
            age: age,
            onReset: _loading ? null : () => unawaited(_resetWeek()),
          ),
          const SizedBox(height: 12),
          const _QuantityReminder(),
          const SizedBox(height: 12),
          Expanded(
            child: _loading
                ? const Center(
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : _WeekGrid(
                    days: NalaPage._days,
                    tasks: NalaPage._tasks,
                    checks: _checks,
                    todayMon0: todayMon0,
                    rowBg: _rowBg,
                    onToggle: (taskId, day) => unawaited(_toggle(taskId, day)),
                  ),
          ),
          const SizedBox(height: 10),
          const _Footer(),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.birth,
    required this.age,
    this.onReset,
  });

  final String birth;
  final String age;
  final VoidCallback? onReset;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: Image.asset(
            'assets/nala/portrait.jpg',
            width: 72,
            height: 72,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => Container(
              width: 72,
              height: 72,
              color: const Color(0xFFFF8FAB).withValues(alpha: 0.25),
              child: const Icon(Icons.pets_rounded, color: Colors.white70),
            ),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Planning d\'alimentation de Nala',
                style: TextStyle(
                  fontFamily: SalonTheme.displayFont,
                  fontSize: 24,
                  fontWeight: FontWeight.w400,
                  color: Colors.white,
                  height: 1.1,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Date de naissance : $birth',
                style: TextStyle(
                  fontFamily: SalonTheme.uiFont,
                  fontSize: 13,
                  color: Colors.white.withValues(alpha: 0.65),
                ),
              ),
              Text(
                'Âge actuel : $age',
                style: TextStyle(
                  fontFamily: SalonTheme.uiFont,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFFFF8FAB),
                ),
              ),
            ],
          ),
        ),
        if (onReset != null)
          TextButton.icon(
            onPressed: onReset,
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('Nouvelle semaine'),
            style: TextButton.styleFrom(
              foregroundColor: Colors.white.withValues(alpha: 0.7),
            ),
          ),
      ],
    );
  }
}

class _QuantityReminder extends StatelessWidget {
  const _QuantityReminder();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Row(
        children: [
          Text(
            'Rappel',
            style: TextStyle(
              fontFamily: SalonTheme.uiFont,
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
              color: Colors.white.withValues(alpha: 0.45),
            ),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Wrap(
              spacing: 16,
              runSpacing: 6,
              children: [
                _QtyChip(
                  icon: Icons.water_drop_rounded,
                  color: Color(0xFF7EB6FF),
                  text: 'Eau · 1× / j · 8h',
                ),
                _QtyChip(
                  icon: Icons.rice_bowl_rounded,
                  color: Color(0xFFFFB86B),
                  text: '60g croquettes · journée',
                ),
                _QtyChip(
                  icon: Icons.restaurant_rounded,
                  color: Color(0xFFFF8FAB),
                  text: '50g pâtée · 8h · 12h · 18h',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _QtyChip extends StatelessWidget {
  const _QtyChip({
    required this.icon,
    required this.color,
    required this.text,
  });

  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 6),
        Text(
          text,
          style: TextStyle(
            fontFamily: SalonTheme.uiFont,
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: Colors.white.withValues(alpha: 0.8),
          ),
        ),
      ],
    );
  }
}

class _WeekGrid extends StatelessWidget {
  const _WeekGrid({
    required this.days,
    required this.tasks,
    required this.checks,
    required this.todayMon0,
    required this.rowBg,
    required this.onToggle,
  });

  final List<String> days;
  final List<_NalaTask> tasks;
  final Set<String> checks;
  final int todayMon0;
  final Color Function(String hour) rowBg;
  final void Function(String taskId, int day) onToggle;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            const SizedBox(
              width: 56,
              child: Text(
                'Heure',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFFFF8FAB),
                ),
              ),
            ),
            const SizedBox(
              width: 168,
              child: Text(
                'Tâche',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFFFF8FAB),
                ),
              ),
            ),
            for (var d = 0; d < 7; d++)
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  decoration: BoxDecoration(
                    color: d == todayMon0
                        ? const Color(0xFFFF8FAB).withValues(alpha: 0.18)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    days[d],
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: d == todayMon0
                          ? const Color(0xFFFF8FAB)
                          : Colors.white.withValues(alpha: 0.55),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 4),
        Expanded(
          child: ListView.separated(
            itemCount: tasks.length,
            separatorBuilder: (_, __) => const SizedBox(height: 6),
            itemBuilder: (context, i) {
              final task = tasks[i];
              final showHour = i == 0 || tasks[i - 1].hour != task.hour;
              return Container(
                decoration: BoxDecoration(
                  color: rowBg(task.hour),
                  borderRadius: BorderRadius.circular(14),
                ),
                padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
                child: Row(
                  children: [
                    SizedBox(
                      width: 56,
                      child: Text(
                        showHour ? task.hour : '',
                        style: TextStyle(
                          fontFamily: SalonTheme.displayFont,
                          fontSize: 20,
                          fontWeight: FontWeight.w500,
                          color: task.tint,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 168,
                      child: Row(
                        children: [
                          Icon(task.icon, size: 18, color: task.tint),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  task.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white,
                                  ),
                                ),
                                if (task.detail.isNotEmpty)
                                  Text(
                                    task.detail,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: Colors.white.withValues(alpha: 0.45),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    for (var d = 0; d < 7; d++)
                      Expanded(
                        child: Center(
                          child: _CheckBox(
                            checked: checks.contains(
                              NalaFeedStore.checkKey(task.id, d),
                            ),
                            emphasize: d == todayMon0,
                            color: task.tint,
                            onTap: () => onToggle(task.id, d),
                          ),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _CheckBox extends StatelessWidget {
  const _CheckBox({
    required this.checked,
    required this.emphasize,
    required this.color,
    required this.onTap,
  });

  final bool checked;
  final bool emphasize;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: checked
                ? color.withValues(alpha: 0.85)
                : Colors.white.withValues(alpha: emphasize ? 0.10 : 0.05),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: checked
                  ? color
                  : Colors.white.withValues(alpha: emphasize ? 0.35 : 0.18),
              width: 1.5,
            ),
          ),
          child: checked
              ? const Icon(Icons.check_rounded, size: 20, color: Colors.white)
              : null,
        ),
      ),
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: Image.asset(
            'assets/nala/sleep.jpg',
            width: 88,
            height: 56,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => const SizedBox(width: 88, height: 56),
          ),
        ),
        const SizedBox(width: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: const Color(0xFFFF8FAB).withValues(alpha: 0.2),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: const Color(0xFFFF8FAB).withValues(alpha: 0.45),
            ),
          ),
          child: const Text(
            'Nala',
            style: TextStyle(
              fontFamily: SalonTheme.displayFont,
              fontSize: 18,
              fontWeight: FontWeight.w500,
              color: Color(0xFFFF8FAB),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFFFF8FAB).withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(
              'Un chaton bien nourri est un chaton heureux !',
              style: TextStyle(
                fontFamily: SalonTheme.uiFont,
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: Colors.white.withValues(alpha: 0.85),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
