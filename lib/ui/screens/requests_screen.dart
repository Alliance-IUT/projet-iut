import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../core/util.dart';
import '../../domain/models.dart';
import '../../state/app_state.dart';
import '../widgets/common.dart';

class RequestsScreen extends StatelessWidget {
  const RequestsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    return DefaultTabController(
      length: 2,
      child: PageBody(
        title: 'Permutations de créneaux',
        subtitle: 'Libération de salle validée en un seul clic',
        scroll: false,
        child: Column(
          children: [
            TabBar(
              tabs: [
                Tab(text: 'Reçues (${s.incomingRequests.length})'),
                Tab(text: 'Envoyées (${s.outgoingRequests.length})'),
              ],
            ),
            const SizedBox(height: 12),
            Expanded(
              child: TabBarView(
                children: [
                  _list(context, s, s.incomingRequests, incoming: true),
                  _list(context, s, s.outgoingRequests, incoming: false),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _list(BuildContext context, AppState s, List<SwapRequest> list, {required bool incoming}) {
    if (list.isEmpty) {
      return EmptyState(
        icon: Icons.swap_horiz_rounded,
        title: incoming ? 'Aucune demande reçue' : 'Aucune demande envoyée',
        message: incoming ? 'Les demandes de vos collègues apparaîtront ici.' : 'Programmez un cours sur un créneau occupé pour demander une permutation.',
      );
    }
    return ListView.separated(
      itemCount: list.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (context, i) => _RequestCard(req: list[i], incoming: incoming),
    );
  }
}

class _RequestCard extends StatelessWidget {
  const _RequestCard({required this.req, required this.incoming});
  final SwapRequest req;
  final bool incoming;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final cs = Theme.of(context).colorScheme;
    final d = req.draft;
    final blocking = s.db.slotById(req.blockingSlotId);
    Color color;
    String label;
    switch (req.status) {
      case RequestStatus.pending:
        color = Pal.warning;
        label = 'En attente';
        break;
      case RequestStatus.accepted:
        color = Pal.success;
        label = 'Acceptée';
        break;
      case RequestStatus.declined:
        color = Pal.danger;
        label = 'Refusée';
        break;
    }
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(backgroundColor: alpha(Pal.primary, 0.14), child: const Icon(Icons.swap_horiz_rounded, color: Pal.primary)),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  incoming
                      ? '${s.db.userName(req.fromTeacherId)} demande un créneau'
                      : 'Demande envoyée à ${s.db.userName(req.toTeacherId)}',
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                ),
              ),
              Pill(label, color: color),
            ],
          ),
          const SizedBox(height: 12),
          Text('Cours souhaité : ${d.title}', style: const TextStyle(fontWeight: FontWeight.w700)),
          Text('${dayFull(d.weekday)} ${fmtRange(d.startMin, d.endMin)} · ${s.db.roomName(d.roomId)} · ${s.db.promoLabel(d.promotionId)}', style: TextStyle(color: cs.onSurfaceVariant)),
          if (blocking != null) ...[
            const SizedBox(height: 8),
            Text('Créneau occupé : ${blocking.title} (${s.db.userName(blocking.teacherId)})', style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13)),
          ],
          Text('Envoyée ${timeAgo(req.createdAt)}', style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12)),
          if (incoming && req.status == RequestStatus.pending) ...[
            const SizedBox(height: 14),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                FilledButton.icon(
                  onPressed: () => showSnack(context, s.acceptSwap(req.id)),
                  icon: const Icon(Icons.check_circle_rounded),
                  label: const Text('Accepter la demande'),
                ),
                OutlinedButton.icon(
                  onPressed: () => showSnack(context, s.declineSwap(req.id)),
                  icon: const Icon(Icons.close_rounded),
                  label: const Text('Refuser'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
