import 'package:flutter_test/flutter_test.dart';
import 'package:ngaouni_edt/data/seed.dart';
import 'package:ngaouni_edt/domain/conflict_engine.dart';
import 'package:ngaouni_edt/domain/models.dart';
import 'package:ngaouni_edt/domain/security.dart';
import 'package:ngaouni_edt/state/app_state.dart';

CourseSlot draft({
  required String teacher,
  required String room,
  required String promo,
  required int wd,
  required int start,
  required int end,
}) =>
    CourseSlot(
      id: 'draft',
      tenantId: Seed.tenantId,
      title: 'Cours test',
      teacherId: teacher,
      roomId: room,
      promotionId: promo,
      weekday: wd,
      startMin: start,
      endMin: end,
    );

AppState login(String email, {bool mfa = true}) {
  final s = AppState.memory(Seed.build());
  final r = s.login(email, Seed.demoPassword);
  if (r == LoginResult.mfaRequired && mfa) s.verifyMfa(AppState.mfaDemoCode);
  return s;
}

void main() {
  group('Moteur de conflits', () {
    final db = Seed.build();

    test('le jeu de données initial ne contient aucun conflit', () {
      for (final s in db.slots) {
        expect(ConflictEngine.detect(db, s, ignoreSlotId: s.id), isEmpty, reason: s.title);
      }
    });

    test('détecte un conflit de salle', () {
      final c = draft(teacher: 'u-t1', room: 'r-a101', promo: 'p-rsi1', wd: 3, start: 14 * 60, end: 16 * 60);
      final kinds = ConflictEngine.detect(db, c).map((x) => x.kind).toList();
      expect(kinds, contains(ConflictKind.room));
    });

    test('détecte un conflit avec l’agenda personnel', () {
      final c = draft(teacher: 'u-t1', room: 'r-a102', promo: 'p-rsi1', wd: 3, start: 10 * 60, end: 12 * 60);
      final kinds = ConflictEngine.detect(db, c).map((x) => x.kind).toList();
      expect(kinds, contains(ConflictKind.personal));
    });

    test('un créneau libre ne produit aucun conflit', () {
      final c = draft(teacher: 'u-t1', room: 'r-a102', promo: 'p-rsi1', wd: 6, start: 8 * 60, end: 10 * 60);
      expect(ConflictEngine.detect(db, c), isEmpty);
    });

    test('les suggestions proposées sont réellement libres', () {
      final c = draft(teacher: 'u-t1', room: 'r-a101', promo: 'p-rsi1', wd: 3, start: 14 * 60, end: 16 * 60);
      final sug = ConflictEngine.suggest(db, c);
      expect(sug, isNotEmpty);
      for (final s in sug) {
        expect(ConflictEngine.detect(db, s), isEmpty);
      }
    });

    test('un cours qui se touche sans se chevaucher n’est pas un conflit', () {
      expect(ConflictEngine.overlaps(480, 600, 600, 720), isFalse);
      expect(ConflictEngine.overlaps(480, 601, 600, 720), isTrue);
    });
  });

  group('Journal d’audit chaîné SHA-256', () {
    test('une chaîne neuve est intègre', () {
      expect(AuditChain.firstBroken(Seed.build().audit), isNull);
    });

    test('toute falsification est détectée à la bonne entrée', () {
      final chain = [...Seed.build().audit];
      chain[1] = chain[1].withDetails('modifié');
      expect(AuditChain.firstBroken(chain), 1);
    });

    test('la suppression d’une entrée rompt la chaîne', () {
      final chain = [...Seed.build().audit]..removeAt(1);
      expect(AuditChain.firstBroken(chain), isNotNull);
    });
  });

  group('Authentification et RBAC', () {
    test('mot de passe invalide refusé', () {
      final s = AppState.memory(Seed.build());
      expect(s.login('etu.rsi2@iut-ngd.cm', 'faux'), LoginResult.invalid);
      expect(s.user, isNull);
    });

    test('verrouillage après 5 échecs', () {
      final s = AppState.memory(Seed.build());
      LoginResult r = LoginResult.invalid;
      for (var i = 0; i < 5; i++) {
        r = s.login('etu.rsi2@iut-ngd.cm', 'faux');
      }
      expect(r, LoginResult.locked);
      expect(s.login('etu.rsi2@iut-ngd.cm', Seed.demoPassword), LoginResult.locked);
    });

    test('un enseignant exige le MFA', () {
      final s = AppState.memory(Seed.build());
      expect(s.login('p.mbarga@iut-ngd.cm', Seed.demoPassword), LoginResult.mfaRequired);
      expect(s.verifyMfa('000000'), isFalse);
      expect(s.verifyMfa(AppState.mfaDemoCode), isTrue);
      expect(s.user?.role, Role.teacher);
    });

    test('un étudiant ne peut pas créer de cours (403 journalisé)', () {
      final s = login('etu.rsi2@iut-ngd.cm');
      final before = s.db.audit.length;
      final r = s.addSlot(draft(teacher: 'u-t1', room: 'r-a102', promo: 'p-rsi2', wd: 6, start: 480, end: 600));
      expect(r.ok, isFalse);
      expect(r.message, contains('403'));
      expect(s.db.audit.length, greaterThan(before));
      expect(s.db.audit.last.action, 'ACCESS_DENIED');
    });
  });

  group('Scénarios métier', () {
    test('création bloquée en cas de conflit (atomicité)', () {
      final s = login('p.mbarga@iut-ngd.cm');
      final n = s.db.slots.length;
      final r = s.addSlot(draft(teacher: 'u-t1', room: 'r-a101', promo: 'p-rsi1', wd: 3, start: 14 * 60, end: 16 * 60));
      expect(r.ok, isFalse);
      expect(s.db.slots.length, n);
    });

    test('notification ciblée : seule la promotion concernée est notifiée', () {
      final s = login('p.mbarga@iut-ngd.cm');
      final r = s.addSlot(draft(teacher: 'u-t1', room: 'r-a102', promo: 'p-rsi1', wd: 6, start: 480, end: 600));
      expect(r.ok, isTrue);
      bool got(String uid) =>
          s.db.notifications.any((n) => n.userId == uid && n.title == 'Nouveau cours programmé');
      expect(got('u-s3'), isTrue); // étudiant RSI 1
      expect(got('u-s1'), isFalse); // étudiant RSI 2
      expect(got('u-s4'), isFalse); // étudiant GL 2
    });

    test('reporter l’activité personnelle libère le créneau', () {
      final s = login('p.mbarga@iut-ngd.cm');
      final r = s.postponeEvent('e1');
      expect(r.ok, isTrue);
      final c = draft(teacher: 'u-t1', room: 'r-a102', promo: 'p-rsi1', wd: 3, start: 10 * 60, end: 12 * 60);
      expect(ConflictEngine.detect(s.db, c).where((x) => x.kind == ConflictKind.personal), isEmpty);
    });

    test('permutation en un clic : demande puis acceptation', () {
      final teacher1 = login('p.mbarga@iut-ngd.cm');
      final d = draft(teacher: 'u-t1', room: 'r-a101', promo: 'p-rsi1', wd: 3, start: 14 * 60, end: 16 * 60);
      final blocking = teacher1.db.slotById('s4')!;
      expect(teacher1.requestSwap(d, blocking).ok, isTrue);

      // Le collègue (propriétaire du créneau) se connecte sur la même base.
      final db = teacher1.db;
      final teacher2 = AppState.memory(db);
      teacher2.login('a.njoya@iut-ngd.cm', Seed.demoPassword);
      teacher2.verifyMfa(AppState.mfaDemoCode);
      final req = teacher2.incomingRequests.first;
      final res = teacher2.acceptSwap(req.id);
      expect(res.ok, isTrue, reason: res.message);

      final moved = db.slotById('s4')!;
      expect(moved.weekday == 3 && moved.startMin == 14 * 60 && moved.roomId == 'r-a101', isFalse);
      expect(db.slots.any((s) => s.teacherId == 'u-t1' && s.promotionId == 'p-rsi1' && s.weekday == 3 && s.startMin == 14 * 60 && s.roomId == 'r-a101'), isTrue);
      // Aucun conflit ne subsiste après la permutation.
      for (final s in db.slots) {
        expect(ConflictEngine.detect(db, s, ignoreSlotId: s.id), isEmpty, reason: s.title);
      }
      expect(AuditChain.firstBroken(db.audit), isNull);
    });

    test('hors-ligne : les opérations sont mises en file puis synchronisées', () {
      final s = login('etu.rsi2@iut-ngd.cm');
      s.setOnline(false);
      s.sendMessage('g-rsi2', 'Bonjour hors-ligne');
      expect(s.pendingOps, 1);
      expect(s.db.messages.last.pending, isTrue);
      s.setOnline(true);
      expect(s.pendingOps, 0);
      expect(s.db.messages.last.pending, isFalse);
    });
  });
}
