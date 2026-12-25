import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../domain/models.dart';
import '../../state/app_state.dart';
import '../widgets/common.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final cs = Theme.of(context).colorScheme;
    final u = s.user!;
    return PageBody(
      title: 'Paramètres',
      subtitle: 'Compte, apparence et résilience réseau',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppCard(
            child: Row(
              children: [
                CircleAvatar(radius: 28, backgroundColor: Pal.primary, child: Text(u.initials, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 18))),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(u.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
                    Text(u.email, style: TextStyle(color: cs.onSurfaceVariant)),
                    const SizedBox(height: 8),
                    Wrap(spacing: 8, runSpacing: 6, children: [
                      Pill(u.role.label, color: Pal.primary, icon: Icons.badge_rounded),
                      Pill(u.privileged ? 'MFA activée' : 'Compte standard', color: u.privileged ? Pal.success : Pal.teal, icon: Icons.verified_user_rounded),
                      Pill(s.tenant.name, color: Pal.warning, icon: Icons.apartment_rounded),
                    ]),
                  ]),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Apparence', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                const SizedBox(height: 12),
                SegmentedButton<ThemeMode>(
                  segments: const [
                    ButtonSegment(value: ThemeMode.system, label: Text('Système'), icon: Icon(Icons.brightness_auto_rounded)),
                    ButtonSegment(value: ThemeMode.light, label: Text('Clair'), icon: Icon(Icons.light_mode_rounded)),
                    ButtonSegment(value: ThemeMode.dark, label: Text('Sombre'), icon: Icon(Icons.dark_mode_rounded)),
                  ],
                  selected: {s.themeMode},
                  onSelectionChanged: (v) => s.setThemeMode(v.first),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Résilience hors-ligne', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: s.online,
                  onChanged: s.setOnline,
                  title: Text(s.online ? 'Connecté au serveur' : 'Mode hors-ligne simulé', style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(s.online
                      ? 'Désactivez pour simuler une coupure réseau : les données déjà chargées restent consultables.'
                      : '${s.pendingOps} opération(s) seront synchronisées automatiquement à la reconnexion.'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          AppCard(
            child: Wrap(
              spacing: 12,
              runSpacing: 12,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: Pal.danger),
                  onPressed: s.logout,
                  icon: const Icon(Icons.logout_rounded),
                  label: const Text('Se déconnecter'),
                ),
                OutlinedButton.icon(
                  onPressed: () async {
                    final ok = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('Réinitialiser les données de démonstration ?'),
                        content: const Text('Tous les changements locaux seront perdus et la session sera fermée.'),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
                          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Réinitialiser')),
                        ],
                      ),
                    );
                    if (ok == true) s.resetDemo();
                  },
                  icon: const Icon(Icons.restart_alt_rounded),
                  label: const Text('Réinitialiser la démo'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
