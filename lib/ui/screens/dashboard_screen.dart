import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../core/util.dart';
import '../../domain/models.dart';
import '../../state/app_state.dart';
import '../shell.dart';
import '../widgets/common.dart';
import 'slot_editor.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key, required this.onNavigate});
  final ValueChanged<Section> onNavigate;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final u = s.user!;
    final now = DateTime.now();
    final slots = s.visibleSlots;
    final today = now.weekday == 7 ? <CourseSlot>[] : s.slotsOnDay(slots, now.weekday);
    final next = s.nextSlot();

    return PageBody(
      title: 'Bonjour, ${u.firstName} 👋',
      subtitle: '${fmtLongDate(now)} · ${s.tenant.name}',
      actions: [
        if (s.can(Permission.manageSlots))
          FilledButton.icon(
            onPressed: () => showSlotEditor(context),
            icon: const Icon(Icons.add_rounded),
            label: const Text('Nouveau cours'),
          ),
      ],
      child: LayoutBuilder(builder: (context, box) {
        final cols = box.maxWidth >= 1000 ? 4 : (box.maxWidth >= 560 ? 2 : 1);
        final w = (box.maxWidth - 16 * (cols - 1)) / cols;
        final tiles = _tiles(s);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(spacing: 16, runSpacing: 16, children: [for (final t in tiles) SizedBox(width: w, child: t)]),
            const SizedBox(height: 20),
            LayoutBuilder(builder: (context, b2) {
              final two = b2.maxWidth >= 860;
              final nextCard = _NextClassCard(slot: next);
              final todayCard = _TodayCard(slots: today);
              if (two) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 5, child: nextCard),
                    const SizedBox(width: 16),
                    Expanded(flex: 6, child: todayCard),
                  ],
                );
              }
              return Column(children: [nextCard, const SizedBox(height: 16), todayCard]);
            }),
            const SizedBox(height: 20),
            _securityCard(context, s),
            if (u.role == Role.teacher) ...[const SizedBox(height: 20), _quickActions(context, s)],
          ],
        );
      }),
    );
  }

  List<Widget> _tiles(AppState s) {
    final u = s.user!;
    final unread = s.unreadCount;
    switch (u.role) {
      case Role.student:
        final slots = s.visibleSlots;
        final minutes = slots.fold<int>(0, (a, x) => a + x.duration);
        return [
          StatTile(icon: Icons.event_available_rounded, label: 'Cours cette semaine', value: '${slots.length}', color: Pal.primary),
          StatTile(icon: Icons.schedule_rounded, label: 'Volume horaire', value: fmtDuration(minutes), color: Pal.teal),
          StatTile(icon: Icons.notifications_active_rounded, label: 'Notifications non lues', value: '$unread', color: Pal.warning),
          StatTile(
              icon: s.online ? Icons.cloud_done_rounded : Icons.cloud_off_rounded,
              label: 'Synchronisation',
              value: s.online ? 'En ligne' : 'Hors-ligne',
              color: s.online ? Pal.success : Pal.warning),
        ];
      case Role.teacher:
        final mine = s.visibleSlots;
        final conflicts = s.myEvents.where((e) => s.visibleSlots.any((c) => c.weekday == e.weekday && c.startMin < e.endMin && e.startMin < c.endMin)).length;
        return [
          StatTile(icon: Icons.menu_book_rounded, label: 'Mes cours', value: '${mine.length}', color: Pal.primary),
          StatTile(icon: Icons.timer_rounded, label: 'Charge hebdomadaire', value: fmtDuration(s.weeklyMinutes(u.id)), color: Pal.teal),
          StatTile(icon: Icons.swap_horiz_rounded, label: 'Demandes à traiter', value: '${s.pendingIncoming}', color: Pal.warning, caption: s.pendingIncoming > 0 ? 'Action requise' : null),
          StatTile(icon: Icons.event_busy_rounded, label: 'Chevauchements agenda', value: '$conflicts', color: conflicts > 0 ? Pal.danger : Pal.success),
        ];
      case Role.admin:
        final broken = s.auditBrokenIndex;
        final avg = s.rooms.isEmpty ? 0.0 : s.rooms.fold<double>(0, (a, r) => a + s.roomOccupancy(r.id)) / s.rooms.length;
        return [
          StatTile(icon: Icons.calendar_month_rounded, label: 'Cours programmés', value: '${s.tenantSlots.length}', color: Pal.primary),
          StatTile(icon: Icons.meeting_room_rounded, label: 'Occupation moyenne des salles', value: '${(avg * 100).round()} %', color: Pal.teal),
          StatTile(icon: Icons.apartment_rounded, label: 'Établissements', value: '${s.db.tenants.length}', color: Pal.warning),
          StatTile(
              icon: broken == null ? Icons.verified_rounded : Icons.gpp_bad_rounded,
              label: 'Journal d’audit',
              value: broken == null ? 'Intègre' : 'Corrompu',
              color: broken == null ? Pal.success : Pal.danger),
        ];
    }
  }

  Widget _securityCard(BuildContext context, AppState s) {
    final cs = Theme.of(context).colorScheme;
    final u = s.user!;
    final broken = s.auditBrokenIndex;
    Widget item(IconData i, String t, String d, Color c) => Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 6),
            child: Row(
              children: [
                Icon(i, color: c, size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(t, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                      Text(d, style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
    final items = [
      item(Icons.verified_user_rounded, 'Session protégée', u.privileged ? 'MFA validée' : 'Authentifiée', Pal.success),
      item(Icons.fact_check_rounded, 'Audit SHA-256', broken == null ? '${s.db.audit.length} entrées, chaîne intègre' : 'Rupture à l’entrée #$broken', broken == null ? Pal.success : Pal.danger),
      item(s.online ? Icons.lock_rounded : Icons.cloud_off_rounded, s.online ? 'Canal sécurisé' : 'Cache local', s.online ? 'TLS 1.3 via reverse proxy' : '${s.pendingOps} opération(s) en file', s.online ? Pal.teal : Pal.warning),
    ];
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            const Icon(Icons.shield_rounded, color: Pal.primary),
            const SizedBox(width: 8),
            Text('Posture de sécurité', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          ]),
          const SizedBox(height: 10),
          LayoutBuilder(builder: (context, b) {
            if (b.maxWidth >= 700) return Row(children: items);
            return Column(children: [for (final i in items) SizedBox(width: double.infinity, child: Row(children: [i]))]);
          }),
        ],
      ),
    );
  }

  Widget _quickActions(BuildContext context, AppState s) {
    return AppCard(
      child: Wrap(
        spacing: 12,
        runSpacing: 12,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text('Actions rapides', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          OutlinedButton.icon(onPressed: () => onNavigate(Section.agenda), icon: const Icon(Icons.event_note_rounded), label: const Text('Mon agenda personnel')),
          OutlinedButton.icon(onPressed: () => onNavigate(Section.requests), icon: const Icon(Icons.swap_horiz_rounded), label: const Text('Demandes de permutation')),
          OutlinedButton.icon(onPressed: () => onNavigate(Section.timetable), icon: const Icon(Icons.calendar_month_rounded), label: const Text('Emploi du temps')),
        ],
      ),
    );
  }
}

class _NextClassCard extends StatelessWidget {
  const _NextClassCard({required this.slot});
  final CourseSlot? slot;

  String _eta(CourseSlot s) {
    final now = DateTime.now();
    if (now.weekday != s.weekday) return dayFull(s.weekday);
    final nowMin = now.hour * 60 + now.minute;
    if (nowMin >= s.startMin) return 'En cours';
    final d = s.startMin - nowMin;
    return 'Dans ${fmtDuration(d)}';
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final sl = slot;
    return AppCard(
      gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF1B3BCC), Color(0xFF2F5BFF)]),
      borderColor: Colors.transparent,
      padding: const EdgeInsets.all(22),
      child: sl == null
          ? const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('PROCHAIN COURS', style: TextStyle(color: Color(0xFFBFD0FF), fontWeight: FontWeight.w800, letterSpacing: 1, fontSize: 12)),
                SizedBox(height: 12),
                Text('Aucun cours à venir', style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Text('PROCHAIN COURS', style: TextStyle(color: Color(0xFFBFD0FF), fontWeight: FontWeight.w800, letterSpacing: 1, fontSize: 12)),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(color: alpha(Colors.white, 0.18), borderRadius: BorderRadius.circular(999)),
                      child: Text(_eta(sl), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12)),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(sl.title, style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800, height: 1.15)),
                const SizedBox(height: 14),
                _line(Icons.schedule_rounded, '${dayFull(sl.weekday)} · ${fmtRange(sl.startMin, sl.endMin)}'),
                _line(Icons.meeting_room_rounded, s.db.roomName(sl.roomId)),
                _line(Icons.person_rounded, s.db.userName(sl.teacherId)),
                _line(Icons.groups_rounded, s.db.promoLabel(sl.promotionId)),
              ],
            ),
    );
  }

  Widget _line(IconData i, String t) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Row(children: [
          Icon(i, size: 18, color: const Color(0xFFBFD0FF)),
          const SizedBox(width: 8),
          Expanded(child: Text(t, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w500))),
        ]),
      );
}

class _TodayCard extends StatelessWidget {
  const _TodayCard({required this.slots});
  final List<CourseSlot> slots;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final cs = Theme.of(context).colorScheme;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Aujourd’hui', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 12),
          if (slots.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 18),
              child: Row(children: [
                Icon(Icons.beach_access_rounded, color: cs.onSurfaceVariant),
                const SizedBox(width: 10),
                Text('Aucun cours aujourd’hui.', style: TextStyle(color: cs.onSurfaceVariant)),
              ]),
            ),
          for (final sl in slots)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                children: [
                  Container(width: 5, height: 46, decoration: BoxDecoration(color: promoColor(s, sl.promotionId), borderRadius: BorderRadius.circular(4))),
                  const SizedBox(width: 12),
                  SizedBox(width: 92, child: Text(fmtRange(sl.startMin, sl.endMin), style: const TextStyle(fontWeight: FontWeight.w700))),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(sl.title, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                        Text('${s.db.roomName(sl.roomId)} · ${s.db.userName(sl.teacherId)}', overflow: TextOverflow.ellipsis, style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
