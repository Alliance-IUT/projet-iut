import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../core/util.dart';
import '../../domain/models.dart';
import '../../state/app_state.dart';
import '../widgets/common.dart';

class MessagesScreen extends StatefulWidget {
  const MessagesScreen({super.key});

  @override
  State<MessagesScreen> createState() => _MessagesScreenState();
}

class _MessagesScreenState extends State<MessagesScreen> {
  String? _selected;

  IconData _icon(GroupKind k) {
    switch (k) {
      case GroupKind.all:
        return Icons.campaign_rounded;
      case GroupKind.filiere:
        return Icons.hub_rounded;
      case GroupKind.promotion:
        return Icons.groups_rounded;
      case GroupKind.staff:
        return Icons.badge_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final groups = s.myGroups;
    if (groups.isEmpty) {
      return const PageBody(title: 'Messages', child: SizedBox(height: 300, child: EmptyState(icon: Icons.forum_rounded, title: 'Aucun groupe')));
    }
    final selectedId = _selected ?? groups.first.id;
    final selected = groups.firstWhere((g) => g.id == selectedId, orElse: () => groups.first);

    return PageBody(
      title: 'Messages',
      subtitle: 'Groupes rattachés à l’annuaire officiel · modérés par rôle',
      scroll: false,
      child: LayoutBuilder(builder: (context, box) {
        final wide = box.maxWidth >= 820;
        final list = _GroupList(
          groups: groups,
          selectedId: wide ? selected.id : null,
          iconOf: _icon,
          onSelect: (g) {
            if (wide) {
              setState(() => _selected = g.id);
            } else {
              Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => ChatPage(groupId: g.id),
              ));
            }
          },
        );
        if (!wide) return list;
        return Row(
          children: [
            SizedBox(width: 320, child: list),
            const SizedBox(width: 16),
            Expanded(child: ChatPanel(groupId: selected.id)),
          ],
        );
      }),
    );
  }
}

class _GroupList extends StatelessWidget {
  const _GroupList({required this.groups, required this.selectedId, required this.iconOf, required this.onSelect});
  final List<ChatGroup> groups;
  final String? selectedId;
  final IconData Function(GroupKind) iconOf;
  final ValueChanged<ChatGroup> onSelect;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final cs = Theme.of(context).colorScheme;
    return ListView.separated(
      itemCount: groups.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, i) {
        final g = groups[i];
        final last = s.lastMessage(g.id);
        final sel = g.id == selectedId;
        return AppCard(
          padding: const EdgeInsets.all(14),
          borderColor: sel ? Pal.primary : null,
          onTap: () => onSelect(g),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(color: alpha(Pal.primary, 0.14), borderRadius: BorderRadius.circular(14)),
                child: Icon(iconOf(g.kind), color: Pal.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(g.name, style: const TextStyle(fontWeight: FontWeight.w800)),
                    Text(
                      last == null ? g.description : '${s.db.userName(last.senderId)} : ${last.text}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Page plein écran (mobile) contenant le panneau de discussion.
class ChatPage extends StatelessWidget {
  const ChatPage({super.key, required this.groupId});
  final String groupId;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final g = s.db.groups.firstWhere((x) => x.id == groupId);
    return Scaffold(
      appBar: AppBar(title: Text(g.name, style: const TextStyle(fontWeight: FontWeight.w800))),
      body: Padding(padding: const EdgeInsets.all(12), child: ChatPanel(groupId: groupId)),
    );
  }
}

class ChatPanel extends StatefulWidget {
  const ChatPanel({super.key, required this.groupId});
  final String groupId;

  @override
  State<ChatPanel> createState() => _ChatPanelState();
}

class _ChatPanelState extends State<ChatPanel> {
  final _ctrl = TextEditingController();
  final _scroll = ScrollController();

  @override
  void dispose() {
    _ctrl.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _send() {
    final s = AppScope.read(context);
    final r = s.sendMessage(widget.groupId, _ctrl.text);
    if (r.ok) {
      _ctrl.clear();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) {
          _scroll.animateTo(_scroll.position.maxScrollExtent + 120, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
        }
      });
    } else if (r.message.isNotEmpty) {
      showSnack(context, r);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final cs = Theme.of(context).colorScheme;
    final g = s.db.groups.firstWhere((x) => x.id == widget.groupId);
    final msgs = s.messagesFor(g.id);
    final me = s.user!.id;
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(children: [
              const Icon(Icons.lock_rounded, size: 18, color: Pal.teal),
              const SizedBox(width: 8),
              Expanded(child: Text('${g.name} · ${g.description}', style: const TextStyle(fontWeight: FontWeight.w800))),
            ]),
          ),
          Divider(height: 1, color: cs.outlineVariant),
          Expanded(
            child: msgs.isEmpty
                ? const EmptyState(icon: Icons.chat_bubble_outline_rounded, title: 'Aucun message', message: 'Soyez le premier à écrire.')
                : ListView.builder(
                    controller: _scroll,
                    padding: const EdgeInsets.all(16),
                    itemCount: msgs.length,
                    itemBuilder: (context, i) {
                      final m = msgs[i];
                      final mine = m.senderId == me;
                      final sender = s.db.userById(m.senderId);
                      return Align(
                        alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          constraints: const BoxConstraints(maxWidth: 440),
                          decoration: BoxDecoration(
                            color: mine ? Pal.primary : cs.surfaceContainerHighest,
                            borderRadius: BorderRadius.only(
                              topLeft: const Radius.circular(16),
                              topRight: const Radius.circular(16),
                              bottomLeft: Radius.circular(mine ? 16 : 4),
                              bottomRight: Radius.circular(mine ? 4 : 16),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (!mine)
                                Text('${sender?.name ?? '?'} · ${sender?.role.label ?? ''}',
                                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: cs.primary)),
                              Text(m.text, style: TextStyle(color: mine ? Colors.white : cs.onSurface)),
                              const SizedBox(height: 4),
                              Row(mainAxisSize: MainAxisSize.min, children: [
                                Text(fmtDateTime(m.createdAt), style: TextStyle(fontSize: 10, color: mine ? alpha(Colors.white, 0.75) : cs.onSurfaceVariant)),
                                if (m.pending) ...[
                                  const SizedBox(width: 6),
                                  Icon(Icons.schedule_rounded, size: 12, color: mine ? alpha(Colors.white, 0.75) : cs.onSurfaceVariant),
                                ],
                              ]),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _ctrl,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _send(),
                    decoration: InputDecoration(
                      hintText: s.online ? 'Écrire un message…' : 'Hors-ligne : le message sera envoyé à la reconnexion',
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                IconButton.filled(onPressed: _send, icon: const Icon(Icons.send_rounded)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
