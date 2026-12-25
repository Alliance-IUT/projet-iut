import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../core/util.dart';
import '../../domain/conflict_engine.dart';
import '../../domain/models.dart';
import '../../state/app_state.dart';
import '../widgets/common.dart';

/// Ouvre l'éditeur de cours (création ou modification) avec analyse des conflits en direct.
Future<void> showSlotEditor(BuildContext context, {CourseSlot? existing}) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680, maxHeight: 760),
        child: _SlotEditor(existing: existing, parentContext: context),
      ),
    ),
  );
}

class _SlotEditor extends StatefulWidget {
  const _SlotEditor({this.existing, required this.parentContext});
  final CourseSlot? existing;
  final BuildContext parentContext;

  @override
  State<_SlotEditor> createState() => _SlotEditorState();
}

class _SlotEditorState extends State<_SlotEditor> {
  late final TextEditingController _title;
  late String _promotionId;
  late String _roomId;
  late String _teacherId;
  late int _weekday;
  late int _start;
  late int _duration;
  List<CourseSlot>? _suggestions;
  String? _error;

  static const List<int> _durations = [60, 90, 120, 150, 180];

  @override
  void initState() {
    super.initState();
    final s = AppScope.read(context);
    final e = widget.existing;
    _title = TextEditingController(text: e?.title ?? '');
    _promotionId = e?.promotionId ?? s.promotions.first.id;
    _roomId = e?.roomId ?? s.rooms.first.id;
    _teacherId = e?.teacherId ?? (s.user!.role == Role.teacher ? s.user!.id : s.teachers.first.id);
    _weekday = e?.weekday ?? 1;
    _start = e?.startMin ?? 8 * 60;
    _duration = e?.duration ?? 120;
  }

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  CourseSlot _candidate(AppState s) => CourseSlot(
        id: widget.existing?.id ?? 'draft',
        tenantId: s.tid,
        title: _title.text.trim(),
        teacherId: _teacherId,
        roomId: _roomId,
        promotionId: _promotionId,
        weekday: _weekday,
        startMin: _start,
        endMin: _start + _duration,
      );

  void _changed() => setState(() {
        _suggestions = null;
        _error = null;
      });

  List<int> _startOptions() => [for (var m = kDayStart; m + _duration <= kDayEnd; m += 30) m];

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final cs = Theme.of(context).colorScheme;
    final isAdmin = s.user!.role == Role.admin;
    final cand = _candidate(s);
    final conflicts = ConflictEngine.detect(s.db, cand, ignoreSlotId: widget.existing?.id);
    final starts = _startOptions();
    if (!starts.contains(_start)) _start = starts.last;

    final blocking = conflicts
        .where((c) => c.otherSlot != null && c.otherSlot!.teacherId != cand.teacherId)
        .map((c) => c.otherSlot!)
        .toList();
    final personal = conflicts.where((c) => c.personal != null).map((c) => c.personal!).toList();
    final canSave = conflicts.isEmpty && _title.text.trim().length >= 3;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 22, 12, 8),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(color: alpha(Pal.primary, 0.14), borderRadius: BorderRadius.circular(12)),
                child: const Icon(Icons.edit_calendar_rounded, color: Pal.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(widget.existing == null ? 'Nouveau cours' : 'Modifier le cours',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
              ),
              IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close_rounded)),
            ],
          ),
        ),
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: _title,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(labelText: 'Intitulé du cours', prefixIcon: Icon(Icons.menu_book_rounded)),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    _field(
                      DropdownButtonFormField<String>(
                        value: _promotionId,
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: 'Promotion'),
                        items: [for (final p in s.promotions) DropdownMenuItem(value: p.id, child: Text(p.label))],
                        onChanged: (v) {
                          _promotionId = v!;
                          _changed();
                        },
                      ),
                    ),
                    _field(
                      DropdownButtonFormField<String>(
                        value: _roomId,
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: 'Salle'),
                        items: [for (final r in s.rooms) DropdownMenuItem(value: r.id, child: Text('${r.name} · ${r.capacity} pl.'))],
                        onChanged: (v) {
                          _roomId = v!;
                          _changed();
                        },
                      ),
                    ),
                    if (isAdmin)
                      _field(
                        DropdownButtonFormField<String>(
                          value: _teacherId,
                          isExpanded: true,
                          decoration: const InputDecoration(labelText: 'Enseignant'),
                          items: [for (final t in s.teachers) DropdownMenuItem(value: t.id, child: Text(t.name))],
                          onChanged: (v) {
                            _teacherId = v!;
                            _changed();
                          },
                        ),
                      ),
                    _field(
                      DropdownButtonFormField<int>(
                        value: _weekday,
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: 'Jour'),
                        items: [for (var d = 1; d <= 6; d++) DropdownMenuItem(value: d, child: Text(dayFull(d)))],
                        onChanged: (v) {
                          _weekday = v!;
                          _changed();
                        },
                      ),
                    ),
                    _field(
                      DropdownButtonFormField<int>(
                        value: _start,
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: 'Début'),
                        items: [for (final m in starts) DropdownMenuItem(value: m, child: Text(fmtMin(m)))],
                        onChanged: (v) {
                          _start = v!;
                          _changed();
                        },
                      ),
                    ),
                    _field(
                      DropdownButtonFormField<int>(
                        value: _duration,
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: 'Durée'),
                        items: [for (final d in _durations) DropdownMenuItem(value: d, child: Text(fmtDuration(d)))],
                        onChanged: (v) {
                          _duration = v!;
                          _changed();
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                if (conflicts.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(color: alpha(Pal.success, 0.12), borderRadius: BorderRadius.circular(14)),
                    child: const Row(children: [
                      Icon(Icons.check_circle_rounded, color: Pal.success),
                      SizedBox(width: 10),
                      Expanded(child: Text('Aucun conflit : salle, enseignant, promotion et agenda personnel sont disponibles.', style: TextStyle(fontWeight: FontWeight.w600))),
                    ]),
                  )
                else
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(color: alpha(Pal.danger, 0.1), borderRadius: BorderRadius.circular(14), border: Border.all(color: alpha(Pal.danger, 0.4))),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(children: [
                          Icon(Icons.warning_amber_rounded, color: Pal.danger),
                          SizedBox(width: 8),
                          Text('Conflit détecté — enregistrement bloqué', style: TextStyle(color: Pal.danger, fontWeight: FontWeight.w800)),
                        ]),
                        const SizedBox(height: 8),
                        for (final c in conflicts)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              const Text('•  '),
                              Expanded(child: Text(c.message)),
                            ]),
                          ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: [
                            if (blocking.isNotEmpty)
                              FilledButton.icon(
                                onPressed: () {
                                  final r = s.requestSwap(cand, blocking.first);
                                  if (r.ok) {
                                    Navigator.pop(context);
                                    showSnack(widget.parentContext, r);
                                  } else {
                                    setState(() => _error = r.message);
                                  }
                                },
                                icon: const Icon(Icons.swap_horiz_rounded),
                                label: const Text('Demander une permutation / libération de salle'),
                              ),
                            for (final e in personal)
                              OutlinedButton.icon(
                                onPressed: () {
                                  final r = s.postponeEvent(e.id);
                                  setState(() => _error = r.ok ? null : r.message);
                                  showSnack(widget.parentContext, r);
                                },
                                icon: const Icon(Icons.update_rounded),
                                label: const Text('Reporter l’activité personnelle'),
                              ),
                            OutlinedButton.icon(
                              onPressed: () => setState(() => _suggestions = ConflictEngine.suggest(s.db, cand, ignoreSlotId: widget.existing?.id)),
                              icon: const Icon(Icons.auto_awesome_rounded),
                              label: const Text('Proposer un autre créneau libre'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                if (_suggestions != null) ...[
                  const SizedBox(height: 14),
                  Text('Créneaux libres compatibles', style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  if (_suggestions!.isEmpty)
                    Text('Aucun créneau libre trouvé cette semaine.', style: TextStyle(color: cs.onSurfaceVariant))
                  else
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final sg in _suggestions!)
                          ActionChip(
                            avatar: const Icon(Icons.bolt_rounded, size: 18, color: Pal.teal),
                            label: Text('${dayShort(sg.weekday)} ${fmtRange(sg.startMin, sg.endMin)} · ${s.db.roomName(sg.roomId)}'),
                            onPressed: () => setState(() {
                              _weekday = sg.weekday;
                              _start = sg.startMin;
                              _roomId = sg.roomId;
                              _suggestions = null;
                            }),
                          ),
                      ],
                    ),
                ],
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(_error!, style: const TextStyle(color: Pal.danger, fontWeight: FontWeight.w600)),
                ],
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(onPressed: () => Navigator.pop(context), child: const Text('Annuler')),
              const SizedBox(width: 8),
              FilledButton.icon(
                onPressed: canSave
                    ? () {
                        final c = _candidate(s);
                        final r = widget.existing == null ? s.addSlot(c) : s.updateSlot(c);
                        if (r.ok) {
                          Navigator.pop(context);
                          showSnack(widget.parentContext, r);
                        } else {
                          setState(() => _error = r.message);
                        }
                      }
                    : null,
                icon: const Icon(Icons.check_rounded),
                label: const Text('Enregistrer'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _field(Widget child) => SizedBox(width: 290, child: child);
}
