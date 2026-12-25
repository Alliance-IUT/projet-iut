import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../core/util.dart';
import '../../state/app_state.dart';
import '../widgets/common.dart';

class RoomsScreen extends StatelessWidget {
  const RoomsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final cs = Theme.of(context).colorScheme;
    return PageBody(
      title: 'Salles',
      subtitle: 'Occupation hebdomadaire (lundi–samedi, 08:00–19:00)',
      actions: [
        FilledButton.icon(onPressed: () => _add(context), icon: const Icon(Icons.add_rounded), label: const Text('Ajouter une salle')),
      ],
      child: LayoutBuilder(builder: (context, box) {
        final cols = box.maxWidth >= 900 ? 2 : 1;
        final w = (box.maxWidth - 16 * (cols - 1)) / cols;
        return Wrap(spacing: 16, runSpacing: 16, children: [
          for (final r in s.rooms)
            SizedBox(
              width: w,
              child: AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(color: alpha(Pal.teal, 0.14), borderRadius: BorderRadius.circular(14)),
                        child: const Icon(Icons.meeting_room_rounded, color: Pal.teal),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(r.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                          Text('${r.kind} · ${r.capacity} places', style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12)),
                        ]),
                      ),
                      Text('${(s.roomOccupancy(r.id) * 100).round()} %', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
                    ]),
                    const SizedBox(height: 12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: s.roomOccupancy(r.id).clamp(0.0, 1.0),
                        minHeight: 10,
                        color: s.roomOccupancy(r.id) > 0.7 ? Pal.danger : Pal.teal,
                        backgroundColor: alpha(cs.outlineVariant, 0.5),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ]);
      }),
    );
  }

  void _add(BuildContext context) {
    final name = TextEditingController();
    final cap = TextEditingController(text: '40');
    String kind = 'Salle';
    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('Ajouter une salle'),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: name, decoration: const InputDecoration(labelText: 'Nom')),
                const SizedBox(height: 12),
                TextField(controller: cap, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Capacité')),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: kind,
                  decoration: const InputDecoration(labelText: 'Type'),
                  items: const [
                    DropdownMenuItem(value: 'Salle', child: Text('Salle')),
                    DropdownMenuItem(value: 'Laboratoire', child: Text('Laboratoire')),
                    DropdownMenuItem(value: 'Amphithéâtre', child: Text('Amphithéâtre')),
                  ],
                  onChanged: (v) => setState(() => kind = v!),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')),
            FilledButton(
              onPressed: () {
                final r = AppScope.read(context).addRoom(name.text, int.tryParse(cap.text) ?? 30, kind);
                Navigator.pop(ctx);
                showSnack(context, r);
              },
              child: const Text('Ajouter'),
            ),
          ],
        ),
      ),
    );
  }
}
