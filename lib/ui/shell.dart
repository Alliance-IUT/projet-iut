import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../core/util.dart';
import '../domain/models.dart';
import '../state/app_state.dart';
import 'screens/agenda_screen.dart';
import 'screens/dashboard_screen.dart';
import 'screens/messages_screen.dart';
import 'screens/notifications_screen.dart';
import 'screens/requests_screen.dart';
import 'screens/rooms_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/soc_screen.dart';
import 'screens/tenants_screen.dart';
import 'screens/timetable_screen.dart';
import 'widgets/common.dart';

enum Section { dashboard, timetable, agenda, requests, rooms, tenants, soc, messages, notifications, settings }

extension SectionX on Section {
  String get label {
    switch (this) {
      case Section.dashboard:
        return 'Tableau de bord';
      case Section.timetable:
        return 'Emploi du temps';
      case Section.agenda:
        return 'Agenda personnel';
      case Section.requests:
        return 'Permutations';
      case Section.rooms:
        return 'Salles';
      case Section.tenants:
        return 'Établissements';
      case Section.soc:
        return 'Supervision SOC';
      case Section.messages:
        return 'Messages';
      case Section.notifications:
        return 'Notifications';
      case Section.settings:
        return 'Paramètres';
    }
  }

  IconData get icon {
    switch (this) {
      case Section.dashboard:
        return Icons.space_dashboard_rounded;
      case Section.timetable:
        return Icons.calendar_month_rounded;
      case Section.agenda:
        return Icons.event_note_rounded;
      case Section.requests:
        return Icons.swap_horiz_rounded;
      case Section.rooms:
        return Icons.meeting_room_rounded;
      case Section.tenants:
        return Icons.apartment_rounded;
      case Section.soc:
        return Icons.shield_moon_rounded;
      case Section.messages:
        return Icons.forum_rounded;
      case Section.notifications:
        return Icons.notifications_rounded;
      case Section.settings:
        return Icons.settings_rounded;
    }
  }
}

List<Section> sectionsFor(Role r) {
  switch (r) {
    case Role.admin:
      return [Section.dashboard, Section.timetable, Section.rooms, Section.tenants, Section.soc, Section.messages, Section.notifications, Section.settings];
    case Role.teacher:
      return [Section.dashboard, Section.timetable, Section.agenda, Section.requests, Section.messages, Section.notifications, Section.settings];
    case Role.student:
      return [Section.dashboard, Section.timetable, Section.messages, Section.notifications, Section.settings];
  }
}

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  Section _section = Section.dashboard;

  void _go(Section s) => setState(() => _section = s);

  Widget _screen(Section s) {
    switch (s) {
      case Section.dashboard:
        return DashboardScreen(onNavigate: _go);
      case Section.timetable:
        return const TimetableScreen();
      case Section.agenda:
        return const AgendaScreen();
      case Section.requests:
        return const RequestsScreen();
      case Section.rooms:
        return const RoomsScreen();
      case Section.tenants:
        return const TenantsScreen();
      case Section.soc:
        return const SocScreen();
      case Section.messages:
        return const MessagesScreen();
      case Section.notifications:
        return const NotificationsScreen();
      case Section.settings:
        return const SettingsScreen();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final user = state.user;
    if (user == null) return const SizedBox.shrink();
    final sections = sectionsFor(user.role);
    if (!sections.contains(_section)) _section = Section.dashboard;

    return LayoutBuilder(builder: (context, c) {
      final wide = c.maxWidth >= 980;
      final body = Column(
        children: [
          if (!state.online) const NetworkBanner(),
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              child: KeyedSubtree(key: ValueKey(_section), child: _screen(_section)),
            ),
          ),
        ],
      );
      if (wide) {
        return Scaffold(
          body: Row(
            children: [
              _Sidebar(sections: sections, current: _section, onSelect: _go),
              Expanded(child: body),
            ],
          ),
        );
      }
      return Scaffold(
        appBar: AppBar(
          title: Text(_section.label, style: const TextStyle(fontWeight: FontWeight.w800)),
          actions: [
            IconButton(
              onPressed: () => _go(Section.notifications),
              icon: Badge(
                isLabelVisible: state.unreadCount > 0,
                label: Text('${state.unreadCount}'),
                child: const Icon(Icons.notifications_rounded),
              ),
            ),
            const SizedBox(width: 4),
          ],
        ),
        drawer: Drawer(
          width: 290,
          child: _Sidebar(
            sections: sections,
            current: _section,
            onSelect: (s) {
              Navigator.of(context).pop();
              _go(s);
            },
          ),
        ),
        body: body,
      );
    });
  }
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({required this.sections, required this.current, required this.onSelect});
  final List<Section> sections;
  final Section current;
  final ValueChanged<Section> onSelect;

  int _badge(AppState s, Section sec) {
    if (sec == Section.notifications) return s.unreadCount;
    if (sec == Section.requests) return s.pendingIncoming;
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final u = s.user!;
    return Container(
      width: 270,
      decoration: const BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF0A1330), Color(0xFF0E1B45)]),
      ),
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      gradient: const LinearGradient(colors: [Pal.primary, Pal.teal]),
                    ),
                    child: const Icon(Icons.school_rounded, color: Colors.white),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('NgaoUni EDT', style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w800)),
                        Text('Zero-Trust · RSI', style: TextStyle(color: Color(0xFF7F93C9), fontSize: 12)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(color: alpha(Colors.white, 0.06), borderRadius: BorderRadius.circular(12)),
                child: Row(
                  children: [
                    const Icon(Icons.apartment_rounded, size: 18, color: Color(0xFF9FB1E6)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(s.tenant.name,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 13)),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: [
                  for (final sec in sections)
                    _NavItem(
                      section: sec,
                      selected: sec == current,
                      badge: _badge(s, sec),
                      onTap: () => onSelect(sec),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: alpha(Colors.white, 0.07), borderRadius: BorderRadius.circular(16)),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 18,
                      backgroundColor: Pal.primary,
                      child: Text(u.initials, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13)),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(u.name, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13)),
                          Text(u.role.label, style: const TextStyle(color: Color(0xFF8FA2D8), fontSize: 11)),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Se déconnecter',
                      onPressed: s.logout,
                      icon: const Icon(Icons.logout_rounded, color: Color(0xFFFF8A8F), size: 20),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({required this.section, required this.selected, required this.badge, required this.onTap});
  final Section section;
  final bool selected;
  final int badge;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? Colors.white : const Color(0xFF9FB1E6);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Material(
        color: selected ? alpha(Pal.primary, 0.35) : Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Icon(section.icon, color: selected ? Pal.teal : fg, size: 22),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(section.label,
                      style: TextStyle(color: fg, fontWeight: selected ? FontWeight.w700 : FontWeight.w500, fontSize: 14)),
                ),
                if (badge > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(color: Pal.danger, borderRadius: BorderRadius.circular(999)),
                    child: Text('$badge', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800)),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
