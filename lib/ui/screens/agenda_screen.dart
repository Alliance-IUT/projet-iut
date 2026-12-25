import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../core/util.dart';
import '../../domain/conflict_engine.dart';
import '../../domain/models.dart';
import '../../state/app_state.dart';
import '../widgets/common.dart';

class AgendaScreen extends StatelessWidget {
  const AgendaScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final cs = Theme.of(context).colorScheme;
    final events = s.myEvents;
    final courses = s.visibleSlots;

    return PageBody(
      title: 'Agenda personnel',
      subtitle: 'Vos engagements privés, croisés avec vos cours de l’IUT',
      actions: [
        FilledButton.icon(
          onPressed: () => _editEvent(context),
          icon: const Icon(Icons.add_rounded),
          label: const Text('Nouvelle activité'),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var d = 1; d <= 6; d++) ...[
            _dayBlock(context, s, cs, d, events.where((e) => e.weekday == d).toList(), s.slotsOnDay(courses, d)),
          ],
        ],
      ),
    );
  }

  Widget _dayBlock(BuildContext context, AppState s, ColorScheme cs, int d, List<PersonalEvent> evs, List<CourseSlot> courses) {
    if (evs.isEmpty && courses.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(dayFull(d), style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 10),
            for (final c in courses)
              _row(
                context,
                icon: Icons.school_rounded,
                color: Pal.primary,
                title: c.title,
                subtitle: '${fmtRange(c.startMin, c.endMin)} · ${s.db.roomName(c.roomId)} · cours IUT',
              ),
            for (final e in evs)
              _row(
                context,
                icon: Icons.lock_clock_rounded,
                color: courses.any((c) => ConflictEngine.overlaps(c.startMin, c.endMin, e.startMin, e.endMin)) ? Pal.danger : Pal.teal,
                title: e.title,
                subtitle: '${fmtRange(e.startMin, e.endMin)} · personnel'
                    '${courses.any((c) => ConflictEngine.overlaps(c.startMin, c.endMin, e.startMin, e.endMin)) ? ' · chevauche un cours' : ''}',
                trailing: PopupMenuButton<String>(
                  onSelected: (v) {
                    if (v == 'edit') _editEvent(context, existing: e);
                    if (v == 'postpone') showSnack(context, s.postponeEvent(e.id));
                    if (v == 'delete') showSnack(context, s.deleteEvent(e.id));
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'edit', child: Text('Modifier')),
                    PopupMenuItem(value: 'postpone', child: Text('Reporter au prochain créneau libre')),
                    PopupMenuItem(value: 'delete', child: Text('Supprimer')),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _row(BuildContext context, {required IconData icon, required Color color, required String title, required String subtitle, Widget? trailing}) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(color: alpha(color, 0.14), borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, size: 20, color: color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
                Text(subtitle, style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12)),
              ],
            ),
          ),
          if (trailing != null) trailing,
        ],
      ),
    );
  }

  void _editEvent(BuildContext context, {PersonalEvent? existing}) {
    showDialog<void>(
      context: context,
      builder: (_) => _EventDialog(existing: existing, parentContext: context),
    );
  }
}

class _EventDialog extends StatefulWidget {
  const _EventDialog({this.existing, required this.parentContext});
  final PersonalEvent? existing;
  final BuildContext parentContext;

  @override
  State<_EventDialog> createState() => _EventDialogState();
}

class _EventDialogState extends State<_EventDialog> {
  late final TextEditingController _title;
  late int _day;
  late int _start;
  late int _end;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _title = TextEditingController(text: e?.title ?? '');
    _day = e?.weekday ?? 1;
    _start = e?.startMin ?? 14 * 60;
    _end = e?.endMin ?? 16 * 60;
  }

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final times = [for (var m = kDayStart; m <= kDayEnd; m += 30) m];
    final valid = _title.text.trim().length >= 3 && _end > _start;
    final overlapping = s.visibleSlots.where((c) => c.weekday == _day && ConflictEngine.overlaps(c.startMin, c.endMin, _start, _end)).toList();
    return AlertDialog(
      title: Text(widget.existing == null ? 'Nouvelle activité personnelle' : 'Modifier l’activité'),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: _title, onChanged: (_) => setState(() {}), decoration: const InputDecoration(labelText: 'Intitulé')),
              const SizedBox(height: 12),
              DropdownButtonFormField<int>(
                value: _day,
                decoration: const InputDecoration(labelText: 'Jour'),
                items: [for (var d = 1; d <= 6; d++) DropdownMenuItem(value: d, child: Text(dayFull(d)))],
                onChanged: (v) => setState(() => _day = v!),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      value: _start,
                      decoration: const InputDecoration(labelText: 'Début'),
                      items: [for (final m in times) DropdownMenuItem(value: m, child: Text(fmtMin(m)))],
                      onChanged: (v) => setState(() => _start = v!),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      value: _end,
                      decoration: const InputDecoration(labelText: 'Fin'),
                      items: [for (final m in times) DropdownMenuItem(value: m, child: Text(fmtMin(m)))],
                      onChanged: (v) => setState(() => _end = v!),
                    ),
                  ),
                ],
              ),
              if (_end <= _start)
                const Padding(
                  padding: EdgeInsets.only(top: 10),
                  child: Text('L’heure de fin doit être postérieure au début.', style: TextStyle(color: Pal.danger)),
                ),
              if (overlapping.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text('Attention : chevauche « ${overlapping.first.title} ». Vous pourrez ensuite reporter cette activité.',
                      style: const TextStyle(color: Pal.warning, fontWeight: FontWeight.w600)),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Annuler')),
        FilledButton(
          onPressed: valid
              ? () {
                  final e = PersonalEvent(
                    id: widget.existing?.id ?? newId('e'),
                    teacherId: s.user!.id,
                    title: _title.text.trim(),
                    weekday: _day,
                    startMin: _start,
                    endMin: _end,
                  );
                  final r = s.saveEvent(e);
                  Navigator.pop(context);
                  showSnack(widget.parentContext, r);
                }
              : null,
          child: const Text('Enregistrer'),
        ),
      ],
    );
  }
}
