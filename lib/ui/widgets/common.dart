import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../core/util.dart';
import '../../state/app_state.dart';

/// Carte « verre » arrondie, adaptée au mode clair et sombre.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.onTap,
    this.color,
    this.borderColor,
    this.gradient,
  });
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? color;
  final Color? borderColor;
  final Gradient? gradient;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final bg = color ?? (dark ? const Color(0xFF131A2E) : Colors.white);
    final deco = BoxDecoration(
      color: gradient == null ? bg : null,
      gradient: gradient,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: borderColor ?? alpha(cs.outlineVariant, dark ? 0.5 : 0.7)),
      boxShadow: dark
          ? null
          : [BoxShadow(color: alpha(const Color(0xFF1B2B5B), 0.06), blurRadius: 24, offset: const Offset(0, 8))],
    );
    final content = Padding(padding: padding, child: child);
    if (onTap == null) return Container(decoration: deco, child: content);
    return Container(
      decoration: deco,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(borderRadius: BorderRadius.circular(20), onTap: onTap, child: content),
      ),
    );
  }
}

class Pill extends StatelessWidget {
  const Pill(this.text, {super.key, required this.color, this.icon});
  final String text;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: alpha(color, 0.14), borderRadius: BorderRadius.circular(999)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 14, color: color), const SizedBox(width: 5)],
          Flexible(
            child: Text(text,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }
}

class StatTile extends StatelessWidget {
  const StatTile({super.key, required this.icon, required this.label, required this.value, required this.color, this.caption});
  final IconData icon;
  final String label;
  final String value;
  final Color color;
  final String? caption;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    return AppCard(
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(color: alpha(color, 0.14), borderRadius: BorderRadius.circular(14)),
            child: Icon(icon, color: color),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(value, style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
                Text(label, style: t.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
                if (caption != null)
                  Text(caption!, style: t.bodySmall?.copyWith(color: color, fontWeight: FontWeight.w600)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.title, this.message = ''});
  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: alpha(cs.primary, 0.5)),
            const SizedBox(height: 14),
            Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            if (message.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(message, textAlign: TextAlign.center, style: TextStyle(color: cs.onSurfaceVariant)),
            ],
          ],
        ),
      ),
    );
  }
}

/// Page standard : titre, sous-titre, actions, contenu centré (max 1240 px).
class PageBody extends StatelessWidget {
  const PageBody({
    super.key,
    required this.title,
    this.subtitle,
    this.actions = const [],
    required this.child,
    this.scroll = true,
  });
  final String title;
  final String? subtitle;
  final List<Widget> actions;
  final Widget child;
  final bool scroll;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    return LayoutBuilder(builder: (context, box) {
      final narrow = box.maxWidth < 720;
      final pad = narrow ? 16.0 : 32.0;
      final header = Padding(
        padding: const EdgeInsets.only(bottom: 20),
        child: Wrap(
          spacing: 16,
          runSpacing: 12,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(title, style: (narrow ? t.titleLarge : t.headlineSmall)?.copyWith(fontWeight: FontWeight.w800)),
                if (subtitle != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(subtitle!, style: t.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
                  ),
              ],
            ),
            if (actions.isNotEmpty) Wrap(spacing: 10, runSpacing: 10, children: actions),
          ],
        ),
      );
      if (scroll) {
        return SingleChildScrollView(
          padding: EdgeInsets.all(pad),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1240),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [header, child]),
            ),
          ),
        );
      }
      return Padding(
        padding: EdgeInsets.all(pad),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1240),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [header, Expanded(child: child)]),
          ),
        ),
      );
    });
  }
}

class NetworkBanner extends StatelessWidget {
  const NetworkBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    return Container(
      width: double.infinity,
      color: Pal.warning,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        children: [
          const Icon(Icons.wifi_off_rounded, size: 18, color: Colors.black87),
          Text(
            'Mode hors-ligne — cache local actif · ${s.pendingOps} opération(s) en attente de synchronisation',
            style: const TextStyle(color: Colors.black87, fontWeight: FontWeight.w600),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: Colors.black87),
            onPressed: () => s.setOnline(true),
            child: const Text('Se reconnecter'),
          ),
        ],
      ),
    );
  }
}

void showSnack(BuildContext context, OpResult r) {
  final m = ScaffoldMessenger.of(context);
  m.hideCurrentSnackBar();
  m.showSnackBar(SnackBar(
    backgroundColor: r.ok ? Pal.success : Pal.danger,
    content: Text(r.message.isEmpty ? (r.ok ? 'Opération réussie.' : 'Opération refusée.') : r.message,
        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
  ));
}

Color promoColor(AppState s, String promoId) => Pal.promo[s.promoColorIndex(promoId) % Pal.promo.length];
