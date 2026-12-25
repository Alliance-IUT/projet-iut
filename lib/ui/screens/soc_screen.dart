import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../core/util.dart';
import '../../domain/models.dart';
import '../../domain/security.dart';
import '../../state/app_state.dart';
import '../widgets/common.dart';

class SocScreen extends StatefulWidget {
  const SocScreen({super.key});

  @override
  State<SocScreen> createState() => _SocScreenState();
}

class _SocScreenState extends State<SocScreen> {
  bool _tamper = false;

  Color _actionColor(String a) {
    if (a.contains('FAILED') || a.contains('DENIED') || a.contains('LOCKOUT')) return Pal.danger;
    if (a.startsWith('SWAP') || a.startsWith('SYNC') || a == 'OFFLINE') return Pal.warning;
    if (a.startsWith('LOGIN') || a.startsWith('LOGOUT')) return Pal.teal;
    return Pal.primary;
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final cs = Theme.of(context).colorScheme;

    // Simulation d'une falsification : on corrompt une copie, jamais les données réelles.
    final chain = [...s.db.audit];
    if (_tamper && chain.length > 2) {
      chain[2] = chain[2].withDetails('${chain[2].details} [MODIFIÉ PAR UN ATTAQUANT]');
    }
    final broken = AuditChain.firstBroken(chain);
    final ok = broken == null;
    final denied = s.db.audit.where((e) => e.action == 'ACCESS_DENIED').length;
    final failed = s.db.audit.where((e) => e.action.contains('FAILED')).length;
    final entries = chain.reversed.take(60).toList();

    return PageBody(
      title: 'Supervision SOC',
      subtitle: 'Journal d’audit WORM chaîné en SHA-256 · détection d’intrusion simulée',
      actions: [
        OutlinedButton.icon(
          onPressed: () => showSnack(context, s.simulateForbidden()),
          icon: const Icon(Icons.gpp_maybe_rounded),
          label: const Text('Simuler un accès 403'),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppCard(
            borderColor: ok ? alpha(Pal.success, 0.6) : Pal.danger,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Icon(ok ? Icons.verified_rounded : Icons.gpp_bad_rounded, color: ok ? Pal.success : Pal.danger, size: 34),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(ok ? 'Chaîne d’audit intègre' : 'FALSIFICATION DÉTECTÉE',
                            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18, color: ok ? Pal.success : Pal.danger)),
                        Text(
                          ok
                              ? '${chain.length} entrées vérifiées : chaque empreinte dépend de la précédente.'
                              : 'Rupture à l’entrée #$broken : l’empreinte SHA-256 ne correspond plus au contenu.',
                          style: TextStyle(color: cs.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                ]),
                const SizedBox(height: 12),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _tamper,
                  onChanged: (v) => setState(() => _tamper = v),
                  title: const Text('Simuler une falsification du journal (démonstration)', style: TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: const Text('Modifie une copie en mémoire de l’entrée #2 pour montrer la détection immédiate.'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          LayoutBuilder(builder: (context, box) {
            final cols = box.maxWidth >= 900 ? 3 : 1;
            final w = (box.maxWidth - 16 * (cols - 1)) / cols;
            return Wrap(spacing: 16, runSpacing: 16, children: [
              SizedBox(width: w, child: StatTile(icon: Icons.list_alt_rounded, label: 'Entrées du journal', value: '${chain.length}', color: Pal.primary)),
              SizedBox(width: w, child: StatTile(icon: Icons.password_rounded, label: 'Échecs d’authentification', value: '$failed', color: failed > 0 ? Pal.warning : Pal.success)),
              SizedBox(width: w, child: StatTile(icon: Icons.block_rounded, label: 'Accès refusés (403)', value: '$denied', color: denied > 0 ? Pal.danger : Pal.success)),
            ]);
          }),
          const SizedBox(height: 16),
          AppCard(
            padding: const EdgeInsets.all(8),
            child: Column(
              children: [
                for (final e in entries) _entry(context, e, broken),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _entry(BuildContext context, AuditEntry e, int? broken) {
    final cs = Theme.of(context).colorScheme;
    final bad = broken != null && e.index == broken;
    final color = _actionColor(e.action);
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 3),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bad ? alpha(Pal.danger, 0.1) : Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        border: bad ? Border.all(color: Pal.danger) : null,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 44, child: Text('#${e.index}', style: TextStyle(color: cs.onSurfaceVariant, fontWeight: FontWeight.w700))),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  Pill(e.action, color: color),
                  Text(e.actor, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                  Text(fmtDateTime(DateTime.parse(e.ts)), style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12)),
                ]),
                const SizedBox(height: 4),
                Text(e.details, style: TextStyle(color: cs.onSurface, fontSize: 13)),
                const SizedBox(height: 4),
                Text('sha256 ${e.hash.substring(0, 20)}…  ←  ${e.prevHash.substring(0, 12)}…',
                    style: TextStyle(fontFamily: 'monospace', fontSize: 11, color: cs.onSurfaceVariant)),
              ],
            ),
          ),
          if (bad) const Icon(Icons.error_rounded, color: Pal.danger),
        ],
      ),
    );
  }
}
