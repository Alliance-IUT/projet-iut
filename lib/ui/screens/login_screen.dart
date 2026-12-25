import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../core/util.dart';
import '../../data/seed.dart';
import '../../state/app_state.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _email = TextEditingController();
  final _pw = TextEditingController();
  final _mfa = TextEditingController();
  bool _obscure = true;
  int _stage = 0; // 0 identifiants, 1 MFA
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _pw.dispose();
    _mfa.dispose();
    super.dispose();
  }

  void _submit() {
    final s = AppScope.read(context);
    if (_stage == 1) {
      final ok = s.verifyMfa(_mfa.text);
      if (!ok && mounted) setState(() => _error = 'Code MFA invalide. Réessayez.');
      return;
    }
    final r = s.login(_email.text, _pw.text);
    if (!mounted) return;
    switch (r) {
      case LoginResult.success:
        break;
      case LoginResult.mfaRequired:
        setState(() {
          _stage = 1;
          _error = null;
        });
        break;
      case LoginResult.invalid:
        setState(() => _error = 'Identifiants invalides. Après 5 échecs, le compte est verrouillé 30 s.');
        break;
      case LoginResult.locked:
        setState(() => _error = 'Trop de tentatives. Réessayez dans ${s.lockSecondsLeft} s.');
        break;
    }
  }

  void _fill(String email) {
    setState(() {
      _email.text = email;
      _pw.text = Seed.demoPassword;
      _error = null;
      _stage = 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: LayoutBuilder(builder: (context, c) {
        final wide = c.maxWidth >= 900;
        final form = _form(context);
        if (!wide) {
          return SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: Column(children: [_brandHeader(context), const SizedBox(height: 24), form]),
                ),
              ),
            ),
          );
        }
        return Row(
          children: [
            Expanded(flex: 6, child: _hero()),
            Expanded(
              flex: 5,
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(40),
                  child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 440), child: form),
                ),
              ),
            ),
          ],
        );
      }),
    );
  }

  Widget _brandHeader(BuildContext context) {
    return Column(
      children: [
        Container(
          width: 64,
          height: 64,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: const LinearGradient(colors: [Pal.primary, Pal.teal]),
          ),
          child: const Icon(Icons.school_rounded, color: Colors.white, size: 34),
        ),
        const SizedBox(height: 14),
        Text('NgaoUni EDT', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text('IUT de Ngaoundéré · Filière RSI', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
      ],
    );
  }

  Widget _hero() {
    Widget bullet(IconData i, String t, String d) => Padding(
          padding: const EdgeInsets.only(bottom: 20),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(color: alpha(Colors.white, 0.12), borderRadius: BorderRadius.circular(12)),
                child: Icon(i, color: Pal.teal),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(t, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16)),
                    const SizedBox(height: 2),
                    Text(d, style: const TextStyle(color: Color(0xFFA9B8E8), height: 1.35)),
                  ],
                ),
              ),
            ],
          ),
        );
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF0A1330), Color(0xFF16349E)]),
      ),
      child: Stack(
        children: [
          Positioned(
            right: -80,
            top: -80,
            child: Container(
              width: 300,
              height: 300,
              decoration: BoxDecoration(shape: BoxShape.circle, color: alpha(Pal.teal, 0.12)),
            ),
          ),
          Positioned(
            left: -60,
            bottom: -60,
            child: Container(
              width: 240,
              height: 240,
              decoration: BoxDecoration(shape: BoxShape.circle, color: alpha(Pal.primary, 0.25)),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(56),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        gradient: const LinearGradient(colors: [Pal.primary, Pal.teal]),
                      ),
                      child: const Icon(Icons.school_rounded, color: Colors.white, size: 28),
                    ),
                    const SizedBox(width: 14),
                    const Text('NgaoUni EDT', style: TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w800)),
                  ],
                ),
                const SizedBox(height: 28),
                const Text(
                  'Emplois du temps intelligents,\nsécurisés par conception.',
                  style: TextStyle(color: Colors.white, fontSize: 36, fontWeight: FontWeight.w800, height: 1.15),
                ),
                const SizedBox(height: 14),
                const Text('Université de Ngaoundéré · IUT · Filière Réseaux et Sécurité Informatique',
                    style: TextStyle(color: Color(0xFFA9B8E8), fontSize: 15)),
                const SizedBox(height: 36),
                bullet(Icons.verified_user_rounded, 'Zero-Trust & RBAC', 'Chaque rôle accède uniquement à son interface, MFA pour les comptes privilégiés.'),
                bullet(Icons.fact_check_rounded, 'Journal d’audit chaîné SHA-256', 'Toute action est tracée ; toute falsification est détectée.'),
                bullet(Icons.cloud_off_rounded, 'Résilience hors-ligne', 'Consultez votre planning sans réseau, synchronisation automatique ensuite.'),
                bullet(Icons.apartment_rounded, 'Multi-établissements', 'Une instance logique isolée par université, faculté ou département.'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _form(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final s = AppScope.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(_stage == 0 ? 'Connexion' : 'Vérification en deux étapes',
            style: t.headlineMedium?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        Text(
          _stage == 0
              ? 'Entrez vos identifiants institutionnels pour continuer.'
              : 'Saisissez le code à 6 chiffres de votre application d’authentification.',
          style: TextStyle(color: cs.onSurfaceVariant),
        ),
        const SizedBox(height: 24),
        if (_stage == 0) ...[
          TextField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.username],
            decoration: const InputDecoration(labelText: 'Adresse e-mail', prefixIcon: Icon(Icons.alternate_email_rounded)),
            onSubmitted: (_) => _submit(),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _pw,
            obscureText: _obscure,
            decoration: InputDecoration(
              labelText: 'Mot de passe',
              prefixIcon: const Icon(Icons.lock_rounded),
              suffixIcon: IconButton(
                onPressed: () => setState(() => _obscure = !_obscure),
                icon: Icon(_obscure ? Icons.visibility_rounded : Icons.visibility_off_rounded),
              ),
            ),
            onSubmitted: (_) => _submit(),
          ),
        ] else
          TextField(
            controller: _mfa,
            autofocus: true,
            keyboardType: TextInputType.number,
            maxLength: 6,
            style: const TextStyle(fontSize: 24, letterSpacing: 8, fontWeight: FontWeight.w700),
            decoration: const InputDecoration(labelText: 'Code MFA', prefixIcon: Icon(Icons.pin_rounded), counterText: ''),
            onSubmitted: (_) => _submit(),
          ),
        if (_error != null) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: alpha(Pal.danger, 0.12), borderRadius: BorderRadius.circular(12)),
            child: Row(
              children: [
                const Icon(Icons.error_outline_rounded, color: Pal.danger, size: 20),
                const SizedBox(width: 10),
                Expanded(child: Text(_error!, style: const TextStyle(color: Pal.danger, fontWeight: FontWeight.w600))),
              ],
            ),
          ),
        ],
        const SizedBox(height: 20),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: _submit,
            icon: Icon(_stage == 0 ? Icons.login_rounded : Icons.verified_rounded),
            label: Text(_stage == 0 ? 'Se connecter' : 'Valider le code'),
          ),
        ),
        if (_stage == 1)
          TextButton(
            onPressed: () {
              s.cancelMfa();
              setState(() {
                _stage = 0;
                _mfa.clear();
                _error = null;
              });
            },
            child: const Text('Retour'),
          ),
        const SizedBox(height: 28),
        Text('COMPTES DE DÉMONSTRATION', style: t.labelMedium?.copyWith(color: cs.onSurfaceVariant, fontWeight: FontWeight.w800, letterSpacing: 1)),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ActionChip(avatar: const Icon(Icons.school_rounded, size: 18), label: const Text('Étudiant RSI 2'), onPressed: () => _fill('etu.rsi2@iut-ngd.cm')),
            ActionChip(avatar: const Icon(Icons.badge_rounded, size: 18), label: const Text('Dr Mbarga (enseignant)'), onPressed: () => _fill('p.mbarga@iut-ngd.cm')),
            ActionChip(avatar: const Icon(Icons.badge_rounded, size: 18), label: const Text('Pr Njoya (enseignante)'), onPressed: () => _fill('a.njoya@iut-ngd.cm')),
            ActionChip(avatar: const Icon(Icons.admin_panel_settings_rounded, size: 18), label: const Text('Direction'), onPressed: () => _fill('direction@iut-ngd.cm')),
          ],
        ),
        const SizedBox(height: 12),
        Text('Mot de passe : ${Seed.demoPassword}  ·  Code MFA : ${AppState.mfaDemoCode}',
            style: t.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
      ],
    );
  }
}
