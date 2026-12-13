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
    this.activeDays,
  });

  final String id;
  final String hour;
  final String label;
  final String detail;
  final IconData icon;
  final Color tint;

  /// Jours actifs (0=lun … 6=dim). `null` = tous les jours.
  final Set<int>? activeDays;

  bool isActive(int dayMon0) =>
      activeDays == null || activeDays!.contains(dayMon0);

  int get slotsPerWeek => activeDays?.length ?? 7;
}

/// Planning d'alimentation de Nala — cases cochables (semaine en cours).
class NalaPage extends StatefulWidget {
  const NalaPage({super.key});

  static const _daysShort = [
    'Lun',
    'Mar',
    'Mer',
    'Jeu',
    'Ven',
    'Sam',
    'Dim',
  ];

  /// Eau : mar / jeu / sam (1, 3, 5). Pâtée : 75g à 8h et 18h.
  static const _tasks = [
    _NalaTask(
      id: 'eau8',
      hour: '8h',
      label: 'Changer l\'eau',
      detail: 'Tous les 2 jours · mar · jeu · sam',
      icon: Icons.water_drop_rounded,
      tint: Color(0xFF7EB6FF),
      activeDays: {1, 3, 5},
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
      label: '75g de pâtée',
      detail: 'Matin',
      icon: Icons.restaurant_rounded,
      tint: Color(0xFFFF8FAB),
    ),
    _NalaTask(
      id: 'pate18',
      hour: '18h',
      label: '75g de pâtée',
      detail: 'Soir',
      icon: Icons.restaurant_rounded,
      tint: Color(0xFF8FCF9A),
    ),
  ];

  static int get totalSlots =>
      _tasks.fold<int>(0, (sum, t) => sum + t.slotsPerWeek);

  @override
  State<NalaPage> createState() => _NalaPageState();
}

class _NalaPageState extends State<NalaPage> {
  Set<String> _checks = {};
  bool _loading = true;
  late DateTime _now;
  String _week = NalaFeedStore.weekKey();
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _now = DateTime.now();
    unawaited(_load());
    // Minuit / changement de semaine → tableau vide tout seul.
    _tick = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!mounted) return;
      final n = DateTime.now();
      final week = NalaFeedStore.weekKey(n);
      if (week != _week) {
        _week = week;
        setState(() {
          _now = n;
          _checks = {};
        });
        return;
      }
      if (n.day != _now.day || n.month != _now.month) {
        setState(() => _now = n);
      }
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final checks = await NalaFeedStore.loadChecks(_now);
    if (!mounted) return;
    // Ignore d’anciennes cases (pâtée 12h, eau tous les jours…).
    final valid = <String>{};
    for (final task in NalaPage._tasks) {
      for (var d = 0; d < 7; d++) {
        if (!task.isActive(d)) continue;
        final key = NalaFeedStore.checkKey(task.id, d);
        if (checks.contains(key)) valid.add(key);
      }
    }
    setState(() {
      _checks = valid;
      _loading = false;
      _week = NalaFeedStore.weekKey(_now);
    });
    if (valid.length != checks.length) {
      unawaited(NalaFeedStore.saveChecks(valid, _now));
    }
  }

  Future<void> _toggle(String taskId, int day) async {
    _NalaTask? task;
    for (final t in NalaPage._tasks) {
      if (t.id == taskId) {
        task = t;
        break;
      }
    }
    if (task == null || !task.isActive(day)) return;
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

  Color _rowBg(String hour) {
    return switch (hour) {
      '8h' => const Color(0xFF7EB6FF).withValues(alpha: 0.16),
      '18h' => const Color(0xFF8FCF9A).withValues(alpha: 0.16),
      _ => Colors.white.withValues(alpha: 0.05),
    };
  }

  @override
  Widget build(BuildContext context) {
    final todayMon0 = _now.weekday - 1;
    final age = NalaFeedStore.ageLabel(_now);
    final birth = NalaFeedStore.birthLabelFr();
    final total = NalaPage.totalSlots;
    final done = _checks.length.clamp(0, total);
    final progress = total == 0 ? 0.0 : done / total;

    return GlassCard(
      glow: true,
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Header(
            birth: birth,
            age: age,
            done: done,
            total: total,
            progress: progress,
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
                    days: NalaPage._daysShort,
                    tasks: NalaPage._tasks,
                    checks: _checks,
                    todayMon0: todayMon0,
                    rowBg: _rowBg,
                    onToggle: (taskId, day) => unawaited(_toggle(taskId, day)),
                  ),
          ),
          const SizedBox(height: 12),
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
    required this.done,
    required this.total,
    required this.progress,
  });

  final String birth;
  final String age;
  final int done;
  final int total;
  final double progress;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: 92,
          height: 92,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: const Color(0xFFFF8FAB).withValues(alpha: 0.55),
              width: 2.5,
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFFFF8FAB).withValues(alpha: 0.28),
                blurRadius: 16,
              ),
            ],
          ),
          child: ClipOval(
            child: SizedBox(
              width: 84,
              height: 84,
              child: Image.asset(
                'assets/nala/portrait.jpg',
                fit: BoxFit.cover,
                alignment: Alignment.center,
                errorBuilder: (_, __, ___) => ColoredBox(
                  color: const Color(0xFFFF8FAB).withValues(alpha: 0.25),
                  child: const Icon(Icons.pets_rounded, color: Colors.white70),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Planning d\'alimentation de Nala',
                style: TextStyle(
                  fontFamily: SalonTheme.displayFont,
                  fontSize: 28,
                  fontWeight: FontWeight.w400,
                  color: Colors.white,
                  height: 1.05,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Née le $birth  ·  $age',
                style: TextStyle(
                  fontFamily: SalonTheme.uiFont,
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: Colors.white.withValues(alpha: 0.7),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 8,
                        backgroundColor: Colors.white.withValues(alpha: 0.08),
                        color: const Color(0xFFFF8FAB),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    '$done / $total',
                    style: const TextStyle(
                      fontFamily: SalonTheme.uiFont,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFFFF8FAB),
                    ),
                  ),
                ],
              ),
            ],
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
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            const Color(0xFFFF8FAB).withValues(alpha: 0.12),
            const Color(0xFF7EB6FF).withValues(alpha: 0.08),
          ],
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
      ),
      child: const Row(
        children: [
          _QtyChip(
            icon: Icons.water_drop_rounded,
            color: Color(0xFF7EB6FF),
            text: 'Eau · mar · jeu · sam · 8h',
          ),
          SizedBox(width: 18),
          _QtyChip(
            icon: Icons.rice_bowl_rounded,
            color: Color(0xFFFFB86B),
            text: '60g croquettes · journée',
          ),
          SizedBox(width: 18),
          _QtyChip(
            icon: Icons.restaurant_rounded,
            color: Color(0xFFFF8FAB),
            text: '75g pâtée · 8h · 18h',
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
    return Expanded(
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 17, color: color),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: SalonTheme.uiFont,
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Colors.white.withValues(alpha: 0.85),
              ),
            ),
          ),
        ],
      ),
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
            const SizedBox(width: 64),
            const SizedBox(
              width: 200,
              child: Text(
                'Tâche',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.4,
                  color: Color(0xFFFF8FAB),
                ),
              ),
            ),
            for (var d = 0; d < 7; d++)
              Expanded(
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: d == todayMon0
                        ? const Color(0xFFFF8FAB).withValues(alpha: 0.2)
                        : Colors.white.withValues(alpha: 0.04),
                    borderRadius: BorderRadius.circular(12),
                    border: d == todayMon0
                        ? Border.all(
                            color:
                                const Color(0xFFFF8FAB).withValues(alpha: 0.45),
                          )
                        : null,
                  ),
                  child: Text(
                    days[d],
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: d == todayMon0
                          ? const Color(0xFFFF8FAB)
                          : Colors.white.withValues(alpha: 0.55),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Expanded(
          child: Column(
            children: [
              for (var i = 0; i < tasks.length; i++) ...[
                if (i > 0) const SizedBox(height: 8),
                Expanded(
                  child: _TaskRow(
                    task: tasks[i],
                    showHour: i == 0 || tasks[i - 1].hour != tasks[i].hour,
                    checks: checks,
                    todayMon0: todayMon0,
                    bg: rowBg(tasks[i].hour),
                    onToggle: onToggle,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _TaskRow extends StatelessWidget {
  const _TaskRow({
    required this.task,
    required this.showHour,
    required this.checks,
    required this.todayMon0,
    required this.bg,
    required this.onToggle,
  });

  final _NalaTask task;
  final bool showHour;
  final Set<String> checks;
  final int todayMon0;
  final Color bg;
  final void Function(String taskId, int day) onToggle;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      child: Row(
        children: [
          SizedBox(
            width: 64,
            child: Text(
              showHour ? task.hour : '',
              style: TextStyle(
                fontFamily: SalonTheme.displayFont,
                fontSize: 26,
                fontWeight: FontWeight.w500,
                color: task.tint,
              ),
            ),
          ),
          SizedBox(
            width: 200,
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: task.tint.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(task.icon, size: 20, color: task.tint),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        task.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                      if (task.detail.isNotEmpty)
                        Text(
                          task.detail,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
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
                child: task.isActive(d)
                    ? _CheckBox(
                        checked: checks.contains(
                          NalaFeedStore.checkKey(task.id, d),
                        ),
                        emphasize: d == todayMon0,
                        color: task.tint,
                        onTap: () => onToggle(task.id, d),
                      )
                    : _InactiveCell(emphasize: d == todayMon0),
              ),
            ),
        ],
      ),
    );
  }
}

class _InactiveCell extends StatelessWidget {
  const _InactiveCell({required this.emphasize});

  final bool emphasize;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 46,
      height: 46,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: emphasize ? 0.04 : 0.02),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        '·',
        style: TextStyle(
          fontSize: 22,
          color: Colors.white.withValues(alpha: 0.18),
        ),
      ),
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
        borderRadius: BorderRadius.circular(14),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            color: checked
                ? color.withValues(alpha: 0.9)
                : Colors.white.withValues(alpha: emphasize ? 0.12 : 0.05),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: checked
                  ? color
                  : Colors.white.withValues(alpha: emphasize ? 0.4 : 0.18),
              width: 1.8,
            ),
            boxShadow: checked
                ? [
                    BoxShadow(
                      color: color.withValues(alpha: 0.35),
                      blurRadius: 10,
                    ),
                  ]
                : null,
          ),
          child: checked
              ? const Icon(Icons.check_rounded, size: 26, color: Colors.white)
              : (emphasize
                  ? Icon(
                      Icons.circle_outlined,
                      size: 14,
                      color: Colors.white.withValues(alpha: 0.25),
                    )
                  : null),
        ),
      ),
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 10, 14, 10),
      decoration: BoxDecoration(
        color: const Color(0xFFFF8FAB).withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: const Color(0xFFFF8FAB).withValues(alpha: 0.25),
        ),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Image.asset(
              'assets/nala/sleep.jpg',
              width: 96,
              height: 60,
              fit: BoxFit.cover,
              alignment: Alignment.center,
              errorBuilder: (_, __, ___) =>
                  const SizedBox(width: 96, height: 60),
            ),
          ),
          const SizedBox(width: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFFF8FAB).withValues(alpha: 0.22),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: const Color(0xFFFF8FAB).withValues(alpha: 0.5),
              ),
            ),
            child: const Row(
              children: [
                Icon(Icons.pets_rounded, size: 16, color: Color(0xFFFF8FAB)),
                SizedBox(width: 6),
                Text(
                  'Nala',
                  style: TextStyle(
                    fontFamily: SalonTheme.displayFont,
                    fontSize: 18,
                    fontWeight: FontWeight.w500,
                    color: Color(0xFFFF8FAB),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              'Un chaton bien nourri est un chaton heureux !',
              style: TextStyle(
                fontFamily: SalonTheme.uiFont,
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: Colors.white.withValues(alpha: 0.88),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
