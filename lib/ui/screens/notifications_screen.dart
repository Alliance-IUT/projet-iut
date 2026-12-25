import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../core/util.dart';
import '../../domain/models.dart';
import '../../state/app_state.dart';
import '../widgets/common.dart';

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  IconData _icon(String kind) {
    switch (kind) {
      case 'slot':
        return Icons.event_rounded;
      case 'swap':
        return Icons.swap_horiz_rounded;
      case 'sync':
        return Icons.sync_rounded;
      case 'security':
        return Icons.shield_rounded;
      default:
        return Icons.info_rounded;
    }
  }

  Color _color(String kind) {
    switch (kind) {
      case 'slot':
        return Pal.primary;
      case 'swap':
        return Pal.warning;
      case 'sync':
        return Pal.success;
      case 'security':
        return Pal.danger;
      default:
        return Pal.teal;
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final cs = Theme.of(context).colorScheme;
    final list = s.myNotifications;
    return PageBody(
      title: 'Notifications',
      subtitle: s.user!.role == Role.student ? 'Uniquement les informations de votre promotion' : 'Alertes ciblées et événements de sécurité',
      actions: [
        if (s.unreadCount > 0)
          OutlinedButton.icon(onPressed: s.markAllRead, icon: const Icon(Icons.done_all_rounded), label: const Text('Tout marquer comme lu')),
      ],
      child: list.isEmpty
          ? const SizedBox(height: 300, child: EmptyState(icon: Icons.notifications_off_rounded, title: 'Aucune notification'))
          : Column(
              children: [
                for (final n in list)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: AppCard(
                      onTap: () => s.markRead(n.id),
                      borderColor: n.read ? null : alpha(_color(n.kind), 0.6),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(color: alpha(_color(n.kind), 0.14), borderRadius: BorderRadius.circular(12)),
                            child: Icon(_icon(n.kind), color: _color(n.kind)),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(children: [
                                  Expanded(child: Text(n.title, style: TextStyle(fontWeight: n.read ? FontWeight.w600 : FontWeight.w800))),
                                  Text(timeAgo(n.createdAt), style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12)),
                                ]),
                                const SizedBox(height: 4),
                                Text(n.body, style: TextStyle(color: cs.onSurfaceVariant)),
                              ],
                            ),
                          ),
                          if (!n.read)
                            Container(margin: const EdgeInsets.only(left: 10, top: 6), width: 10, height: 10, decoration: const BoxDecoration(color: Pal.primary, shape: BoxShape.circle)),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}
