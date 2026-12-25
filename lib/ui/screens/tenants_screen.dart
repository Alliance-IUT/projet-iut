import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme.dart';
import '../../core/util.dart';
import '../../state/app_state.dart';
import '../widgets/common.dart';

class TenantsScreen extends StatelessWidget {
  const TenantsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final cs = Theme.of(context).colorScheme;
    return PageBody(
      title: 'Établissements',
      subtitle: 'Une instance logique isolée par université, faculté ou département',
      actions: [
        FilledButton.icon(
          onPressed: () => _provision(context),
          icon: const Icon(Icons.rocket_launch_rounded),
          label: const Text('Provisionner une instance'),
        ),
      ],
      child: Column(
        children: [
          for (final t in s.db.tenants)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: AppCard(
                child: Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(color: alpha(Pal.primary, 0.14), borderRadius: BorderRadius.circular(14)),
                      child: const Icon(Icons.apartment_rounded, color: Pal.primary),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(t.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                          Text('${t.slug} · réseau net_${t.slug.replaceAll('-', '_')} · créé le ${fmtDateTime(t.createdAt)}', style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12)),
                        ],
                      ),
                    ),
                    Pill(t.status, color: Pal.success, icon: Icons.circle),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  void _provision(BuildContext context) {
    showDialog<void>(context: context, builder: (_) => _ProvisionDialog(parentContext: context));
  }
}

class _ProvisionDialog extends StatefulWidget {
  const _ProvisionDialog({required this.parentContext});
  final BuildContext parentContext;

  @override
  State<_ProvisionDialog> createState() => _ProvisionDialogState();
}

class _ProvisionDialogState extends State<_ProvisionDialog> {
  final _name = TextEditingController();
  final _slug = TextEditingController();
  String? _snippet;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _slug.dispose();
    super.dispose();
  }

  String _compose(String slug) {
    final net = 'net_${slug.replaceAll('-', '_')}';
    return '''  edt-$slug:
    image: ngaouni-edt:latest
    container_name: edt-$slug
    environment:
      - TENANT_SLUG=$slug
    networks: [$net]
    read_only: true
    cap_drop: [ALL]
    security_opt: ["no-new-privileges:true"]

networks:
  $net:
    internal: true''';
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    return AlertDialog(
      title: const Text('Provisionner une instance'),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(controller: _name, decoration: const InputDecoration(labelText: 'Nom de l’établissement')),
              const SizedBox(height: 12),
              TextField(controller: _slug, decoration: const InputDecoration(labelText: 'Identifiant (ex. univ-douala)')),
              if (_error != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text(_error!, style: const TextStyle(color: Pal.danger))),
              if (_snippet != null) ...[
                const SizedBox(height: 16),
                const Text('Service à ajouter à docker-compose.yml', style: TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: const Color(0xFF070B16), borderRadius: BorderRadius.circular(12)),
                  child: SelectableText(_snippet!, style: const TextStyle(fontFamily: 'monospace', fontSize: 12, color: Colors.white)),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        if (_snippet != null)
          TextButton.icon(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: _snippet!));
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Configuration copiée.')));
            },
            icon: const Icon(Icons.copy_rounded),
            label: const Text('Copier'),
          ),
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Fermer')),
        if (_snippet == null)
          FilledButton(
            onPressed: () {
              final r = s.addTenant(_name.text, _slug.text);
              if (r.ok) {
                setState(() {
                  _snippet = _compose(_slug.text.trim().toLowerCase());
                  _error = null;
                });
                showSnack(widget.parentContext, r);
              } else {
                setState(() => _error = r.message);
              }
            },
            child: const Text('Provisionner'),
          ),
      ],
    );
  }
}
