import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme.dart';
import '../../core/util.dart';
import '../../domain/models.dart';
import '../../state/app_state.dart';
import '../widgets/common.dart';
import 'slot_editor.dart';

enum _Scope { mine, all }

class TimetableScreen extends StatefulWidget {
  const TimetableScreen({super.key});

  @override
  State<TimetableScreen> createState() => _TimetableScreenState();
}

class _TimetableScreenState extends State<TimetableScreen> {
  _Scope _scope = _Scope.mine;
  String? _promoFilter;
  int _day = DateTime.now().weekday > 6 ? 1 : DateTime.now().weekday;

  List<CourseSlot> _slots(AppState s) {
    final u = s.user!;
    if (u.role == Role.student) return s.visibleSlots;
    var list = (u.role == Role.teacher && _scope == _Scope.mine) ? s.visibleSlots : s.tenantSlots;
    if (_promoFilter != null) list = list.where((x) => x.promotionId == _promoFilter).toList();
    return list;
  }

  void _export(BuildContext context, AppState s, List<CourseSlot> list) {
    final csv = s.exportCsv(list);
    Clipboard.setData(ClipboardData(text: csv));
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Planning exporté (CSV)'),
        content: SizedBox(
          width: 560,
          child: SingleChildScrollView(
            child: SelectableText(csv, style: const TextStyle(fontFamily: 'monospace', fontSize: 12)),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Fermer')),
        ],
      ),
    );
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Planning copié dans le presse-papiers (format CSV).')));
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final u = s.user!;
    final slots = _slots(s);
    final events = u.role == Role.teacher && _scope == _Scope.mine ? s.myEvents : <PersonalEvent>[];

    final filters = <Widget>[
      if (u.role == Role.teacher)
        SegmentedButton<_Scope>(
          segments: const [
            ButtonSegment(value: _Scope.mine, label: Text('Mes cours'), icon: Icon(Icons.person_rounded)),
            ButtonSegment(value: _Scope.all, label: Text('Tout l’établissement'), icon: Icon(Icons.apartment_rounded)),
          ],
          selected: {_scope},
          onSelectionChanged: (v) => setState(() => _scope = v.first),
        ),
      if (u.role != Role.student)
        SizedBox(
          width: 220,
          child: DropdownButtonFormField<String?>(
            value: _promoFilter,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Promotion', contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 10)),
            items: [
              const DropdownMenuItem<String?>(value: null, child: Text('Toutes les promotions')),
              for (final p in s.promotions) DropdownMenuItem<String?>(value: p.id, child: Text(p.label)),
            ],
            onChanged: (v) => setState(() => _promoFilter = v),
          ),
        ),
    ];

    return PageBody(
      title: 'Emploi du temps',
      subtitle: u.role == Role.student ? s.db.promoLabel(u.promotionId ?? '') : '${slots.length} cours affichés',
      scroll: false,
      actions: [
        OutlinedButton.icon(
          onPressed: () => _export(context, s, slots),
          icon: const Icon(Icons.download_rounded),
          label: const Text('Télécharger'),
        ),
        if (s.can(Permission.manageSlots))
          FilledButton.icon(
            onPressed: () => showSlotEditor(context),
            icon: const Icon(Icons.add_rounded),
            label: const Text('Nouveau cours'),
          ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (filters.isNotEmpty) ...[
            Wrap(spacing: 12, runSpacing: 12, crossAxisAlignment: WrapCrossAlignment.center, children: filters),
            const SizedBox(height: 14),
          ],
          Expanded(
            child: LayoutBuilder(builder: (context, box) {
              if (box.maxWidth >= 760) {
                return _WeekGrid(slots: slots, events: events);
              }
              return _DayList(slots: slots, events: events, day: _day, onDay: (d) => setState(() => _day = d));
            }),
          ),
        ],
      ),
    );
  }
}

// ───────────────────────── Grille hebdomadaire ─────────────────────────
class _WeekGrid extends StatelessWidget {
  const _WeekGrid({required this.slots, required this.events});
  final List<CourseSlot> slots;
  final List<PersonalEvent> events;

  static const double hourH = 64;
  static const int startHour = 8;
  static const int endHour = 19;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final s = AppScope.of(context);
    final todayWd = DateTime.now().weekday;
    final totalH = (endHour - startHour) * hourH;
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(56, 12, 8, 12),
            child: Row(
              children: [
                for (var d = 1; d <= 6; d++)
                  Expanded(
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                        decoration: BoxDecoration(
                          color: d == todayWd ? Pal.primary : Colors.transparent,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(dayFull(d),
                            style: TextStyle(fontWeight: FontWeight.w700, color: d == todayWd ? Colors.white : cs.onSurface)),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Divider(height: 1, color: cs.outlineVariant),
          Expanded(
            child: SingleChildScrollView(
              child: SizedBox(
                height: totalH + 16,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(0, 8, 8, 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 56,
                        child: Stack(
                          children: [
                            for (var h = startHour; h <= endHour; h++)
                              Positioned(
                                top: (h - startHour) * hourH - 8,
                                left: 0,
                                right: 8,
                                child: Text('${two(h)}:00', textAlign: TextAlign.right, style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant)),
                              ),
                          ],
                        ),
                      ),
                      for (var d = 1; d <= 6; d++)
                        Expanded(
                          child: Container(
                            height: totalH,
                            decoration: BoxDecoration(border: Border(left: BorderSide(color: alpha(cs.outlineVariant, 0.6)))),
                            child: Stack(
                              clipBehavior: Clip.none,
                              children: [
                                for (var h = 0; h < endHour - startHour; h++)
                                  Positioned(
                                    top: h * hourH,
                                    left: 0,
                                    right: 0,
                                    child: Divider(height: 1, color: alpha(cs.outlineVariant, 0.5)),
                                  ),
                                for (final e in events.where((x) => x.weekday == d))
                                  _positioned(context, e.startMin, e.endMin, _PersonalBlock(event: e)),
                                for (final sl in slots.where((x) => x.weekday == d))
                                  _positioned(context, sl.startMin, sl.endMin, _SlotBlock(slot: sl, state: s)),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _positioned(BuildContext context, int start, int end, Widget child) {
    final top = (start - startHour * 60) / 60 * hourH + 1;
    final h = (end - start) / 60 * hourH - 3;
    return Positioned(top: top, left: 3, right: 3, height: h < 20 ? 20 : h, child: child);
  }
}

class _SlotBlock extends StatelessWidget {
  const _SlotBlock({required this.slot, required this.state});
  final CourseSlot slot;
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final color = promoColor(state, slot.promotionId);
    return Material(
      color: alpha(color, 0.16),
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => openSlotDetails(context, slot),
        child: Container(
          padding: const EdgeInsets.fromLTRB(8, 6, 6, 4),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border(left: BorderSide(color: color, width: 4)),
          ),
          child: ClipRect(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(slot.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12, height: 1.15)),
                const SizedBox(height: 2),
                Text('${state.db.roomName(slot.roomId)} · ${fmtMin(slot.startMin)}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11)),
                if (slot.duration >= 120)
                  Text(state.db.userName(slot.teacherId), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PersonalBlock extends StatelessWidget {
  const _PersonalBlock({required this.event});
  final PersonalEvent event;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 6, 6, 4),
      decoration: BoxDecoration(
        color: alpha(cs.onSurface, 0.07),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: alpha(cs.onSurface, 0.25)),
      ),
      child: ClipRect(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.lock_clock_rounded, size: 14, color: cs.onSurfaceVariant),
            const SizedBox(width: 4),
            Expanded(child: Text(event.title, maxLines: 3, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant, fontStyle: FontStyle.italic))),
          ],
        ),
      ),
    );
  }
}

// ───────────────────────── Vue mobile : liste par jour ─────────────────────────
class _DayList extends StatelessWidget {
  const _DayList({required this.slots, required this.events, required this.day, required this.onDay});
  final List<CourseSlot> slots;
  final List<PersonalEvent> events;
  final int day;
  final ValueChanged<int> onDay;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final cs = Theme.of(context).colorScheme;
    final list = s.slotsOnDay(slots, day);
    final evs = events.where((e) => e.weekday == day).toList();
    return Column(
      children: [
        SizedBox(
          height: 48,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              for (var d = 1; d <= 6; d++)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(label: Text(dayShort(d)), selected: day == d, onSelected: (_) => onDay(d)),
                ),
            ],
          ),
        ),
        Expanded(
          child: (list.isEmpty && evs.isEmpty)
              ? EmptyState(icon: Icons.free_breakfast_rounded, title: 'Aucun cours ${dayFull(day).toLowerCase()}')
              : ListView(
                  children: [
                    for (final e in evs)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: AppCard(
                          child: Row(children: [
                            Icon(Icons.lock_clock_rounded, color: cs.onSurfaceVariant),
                            const SizedBox(width: 12),
                            Expanded(child: Text('${e.title}\n${fmtRange(e.startMin, e.endMin)} · agenda personnel', style: TextStyle(color: cs.onSurfaceVariant))),
                          ]),
                        ),
                      ),
                    for (final sl in list)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: AppCard(
                          onTap: () => openSlotDetails(context, sl),
                          child: Row(
                            children: [
                              Container(width: 5, height: 56, decoration: BoxDecoration(color: promoColor(s, sl.promotionId), borderRadius: BorderRadius.circular(4))),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(sl.title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                                    const SizedBox(height: 2),
                                    Text('${fmtRange(sl.startMin, sl.endMin)} · ${s.db.roomName(sl.roomId)}', style: TextStyle(color: cs.onSurfaceVariant)),
                                    Text('${s.db.userName(sl.teacherId)} · ${s.db.promoLabel(sl.promotionId)}', style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}

// ───────────────────────── Détail d'un cours ─────────────────────────
void openSlotDetails(BuildContext context, CourseSlot slot) {
  final s = AppScope.read(context);
  final u = s.user!;
  final canEdit = s.can(Permission.manageSlots) && (u.role == Role.admin || slot.teacherId == u.id);
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) {
      final color = promoColor(s, slot.promotionId);
      Widget row(IconData i, String t) => Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(children: [Icon(i, size: 20, color: color), const SizedBox(width: 12), Expanded(child: Text(t, style: const TextStyle(fontSize: 15)))]),
          );
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(slot.title, style: Theme.of(ctx).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 10),
              row(Icons.schedule_rounded, '${dayFull(slot.weekday)} · ${fmtRange(slot.startMin, slot.endMin)} (${fmtDuration(slot.duration)})'),
              row(Icons.meeting_room_rounded, s.db.roomName(slot.roomId)),
              row(Icons.person_rounded, s.db.userName(slot.teacherId)),
              row(Icons.groups_rounded, s.db.promoLabel(slot.promotionId)),
              if (canEdit) ...[
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.pop(ctx);
                          showSlotEditor(context, existing: slot);
                        },
                        icon: const Icon(Icons.edit_rounded),
                        label: const Text('Modifier'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(backgroundColor: Pal.danger),
                        onPressed: () {
                          final r = s.deleteSlot(slot.id);
                          Navigator.pop(ctx);
                          showSnack(context, r);
                        },
                        icon: const Icon(Icons.delete_rounded),
                        label: const Text('Supprimer'),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      );
    },
  );
}
