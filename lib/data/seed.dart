import '../domain/models.dart';
import '../domain/security.dart';

/// Données de démonstration (établissement « IUT de Ngaoundéré »).
/// Mot de passe de tous les comptes : Ngao@2026 — code MFA : 123456.
class Seed {
  static const String demoPassword = 'Ngao@2026';
  static const String tenantId = 't-iut';

  static AppUser _u(String id, String name, String email, Role role, {String? promo, String dept = ''}) {
    final salt = 's-$id';
    return AppUser(
      id: id,
      tenantId: tenantId,
      name: name,
      email: email,
      role: role,
      salt: salt,
      passHash: AuthCrypto.hashPassword(salt, demoPassword),
      promotionId: promo,
      department: dept,
    );
  }

  static CourseSlot _s(String id, String title, String teacher, String room, String promo, int wd, int sh, int sm, int eh, int em) =>
      CourseSlot(
        id: id,
        tenantId: tenantId,
        title: title,
        teacherId: teacher,
        roomId: room,
        promotionId: promo,
        weekday: wd,
        startMin: sh * 60 + sm,
        endMin: eh * 60 + em,
      );

  static Db build() {
    final now = DateTime.now();
    final audit = <AuditEntry>[];
    AuditChain.append(audit,
        actor: 'system', action: 'SYSTEM_INIT', details: 'Instance NgaoUni EDT initialisée (tenant iut-ngd)', at: now);
    AuditChain.append(audit,
        actor: 'system', action: 'TENANT_CREATE', details: 'Établissement « IUT de Ngaoundéré » provisionné', at: now);
    AuditChain.append(audit,
        actor: 'system', action: 'SEED_LOAD', details: 'Chargement du jeu de données de démonstration', at: now);

    final users = <AppUser>[
      _u('u-admin', 'Direction IUT', 'direction@iut-ngd.cm', Role.admin, dept: 'Direction'),
      _u('u-t1', 'Dr Mbarga Paul', 'p.mbarga@iut-ngd.cm', Role.teacher, dept: 'Réseaux'),
      _u('u-t2', 'Pr Njoya Aïcha', 'a.njoya@iut-ngd.cm', Role.teacher, dept: 'Sécurité'),
      _u('u-t3', 'M. Tchinda Eric', 'e.tchinda@iut-ngd.cm', Role.teacher, dept: 'Systèmes'),
      _u('u-t4', 'Mme Abba Ruth', 'r.abba@iut-ngd.cm', Role.teacher, dept: 'Développement'),
      _u('u-s1', 'Étudiant RSI 2', 'etu.rsi2@iut-ngd.cm', Role.student, promo: 'p-rsi2'),
      _u('u-s2', 'Étudiante RSI 2 Bis', 'etu2.rsi2@iut-ngd.cm', Role.student, promo: 'p-rsi2'),
      _u('u-s3', 'Étudiant RSI 1', 'etu.rsi1@iut-ngd.cm', Role.student, promo: 'p-rsi1'),
      _u('u-s4', 'Étudiante GL 2', 'etu.gl2@iut-ngd.cm', Role.student, promo: 'p-gl2'),
    ];

    final promotions = <Promotion>[
      Promotion(id: 'p-rsi1', tenantId: tenantId, label: 'RSI 1ʳᵉ année', filiere: 'RSI', level: 'L1'),
      Promotion(id: 'p-rsi2', tenantId: tenantId, label: 'RSI 2ᵉ année', filiere: 'RSI', level: 'L2'),
      Promotion(id: 'p-gl2', tenantId: tenantId, label: 'GL 2ᵉ année', filiere: 'GL', level: 'L2'),
    ];

    final rooms = <Room>[
      Room(id: 'r-a101', tenantId: tenantId, name: 'A101', capacity: 60),
      Room(id: 'r-a102', tenantId: tenantId, name: 'A102', capacity: 40),
      Room(id: 'r-lr', tenantId: tenantId, name: 'Labo Réseaux', capacity: 30, kind: 'Laboratoire'),
      Room(id: 'r-li', tenantId: tenantId, name: 'Labo Informatique', capacity: 30, kind: 'Laboratoire'),
      Room(id: 'r-amphi', tenantId: tenantId, name: 'Amphi 1', capacity: 200, kind: 'Amphithéâtre'),
    ];

    final slots = <CourseSlot>[
      _s('s1', 'Sécurité des réseaux', 'u-t2', 'r-a101', 'p-rsi2', 1, 8, 0, 10, 0),
      _s('s2', 'Administration Linux', 'u-t3', 'r-li', 'p-rsi2', 1, 10, 0, 12, 0),
      _s('s3', 'TP Routage & Switching', 'u-t1', 'r-lr', 'p-rsi2', 2, 8, 0, 11, 0),
      _s('s4', 'Cryptographie', 'u-t2', 'r-a101', 'p-rsi2', 3, 14, 0, 16, 0),
      _s('s5', 'Virtualisation & Docker', 'u-t3', 'r-li', 'p-rsi2', 4, 8, 0, 10, 0),
      _s('s6', 'Anglais technique', 'u-t4', 'r-a102', 'p-rsi2', 5, 10, 0, 12, 0),
      _s('s7', 'Algorithmique', 'u-t4', 'r-a102', 'p-rsi1', 1, 8, 0, 10, 0),
      _s('s8', 'Électronique numérique', 'u-t1', 'r-a102', 'p-rsi1', 1, 14, 0, 16, 0),
      _s('s9', 'Réseaux — Fondamentaux', 'u-t1', 'r-a101', 'p-rsi1', 2, 14, 0, 16, 0),
      _s('s10', 'Mathématiques', 'u-t3', 'r-amphi', 'p-rsi1', 3, 8, 0, 10, 0),
      _s('s11', 'Bureautique & Web', 'u-t4', 'r-li', 'p-rsi1', 4, 10, 0, 12, 0),
      _s('s12', 'POO Java', 'u-t4', 'r-a102', 'p-gl2', 1, 10, 0, 12, 0),
      _s('s13', 'Bases de données', 'u-t3', 'r-a101', 'p-gl2', 2, 8, 0, 10, 0),
      _s('s14', 'Génie logiciel', 'u-t4', 'r-a101', 'p-gl2', 3, 10, 0, 12, 0),
      _s('s15', 'TP Développement Web', 'u-t4', 'r-li', 'p-gl2', 4, 14, 0, 17, 0),
    ];

    final events = <PersonalEvent>[
      const PersonalEvent(id: 'e1', teacherId: 'u-t1', title: 'Réunion de département', weekday: 3, startMin: 10 * 60, endMin: 12 * 60),
      const PersonalEvent(id: 'e2', teacherId: 'u-t1', title: 'Déplacement à Yaoundé', weekday: 5, startMin: 14 * 60, endMin: 16 * 60),
      const PersonalEvent(id: 'e3', teacherId: 'u-t2', title: 'Séminaire externe', weekday: 2, startMin: 10 * 60, endMin: 12 * 60),
    ];

    final groups = <ChatGroup>[
      ChatGroup(id: 'g-all', tenantId: tenantId, name: 'Annonces IUT', kind: GroupKind.all, description: 'Informations officielles de l’établissement'),
      ChatGroup(id: 'g-rsi', tenantId: tenantId, name: 'Filière RSI', kind: GroupKind.filiere, key: 'RSI', description: 'Toutes les promotions RSI'),
      ChatGroup(id: 'g-rsi2', tenantId: tenantId, name: 'RSI 2ᵉ année', kind: GroupKind.promotion, key: 'p-rsi2', description: 'Promotion RSI 2'),
      ChatGroup(id: 'g-gl2', tenantId: tenantId, name: 'GL 2ᵉ année', kind: GroupKind.promotion, key: 'p-gl2', description: 'Promotion GL 2'),
      ChatGroup(id: 'g-staff', tenantId: tenantId, name: 'Salle des enseignants', kind: GroupKind.staff, description: 'Échanges enseignants et direction'),
    ];

    final messages = <ChatMessage>[
      ChatMessage(id: 'm1', groupId: 'g-all', senderId: 'u-admin', text: 'Bienvenue sur NgaoUni EDT : les emplois du temps sont désormais publiés en temps réel.', createdAt: now.subtract(const Duration(days: 1))),
      ChatMessage(id: 'm2', groupId: 'g-rsi2', senderId: 'u-t2', text: 'Rappel : TP de cryptographie mercredi, apportez vos ordinateurs.', createdAt: now.subtract(const Duration(hours: 5))),
      ChatMessage(id: 'm3', groupId: 'g-rsi2', senderId: 'u-s1', text: 'Bien reçu, merci Professeur.', createdAt: now.subtract(const Duration(hours: 4))),
      ChatMessage(id: 'm4', groupId: 'g-staff', senderId: 'u-admin', text: 'Pensez à vérifier votre agenda personnel avant de programmer un nouveau cours.', createdAt: now.subtract(const Duration(hours: 3))),
    ];

    final notifications = <AppNotification>[
      for (final u in users)
        AppNotification(
          id: 'n-welcome-${u.id}',
          userId: u.id,
          title: 'Bienvenue sur NgaoUni EDT',
          body: u.privileged
              ? 'Votre compte est protégé par une double authentification (MFA).'
              : 'Votre emploi du temps est disponible, y compris hors-ligne.',
          createdAt: now.subtract(const Duration(hours: 2)),
          kind: 'info',
        ),
    ];

    return Db(
      tenants: [
        Tenant(id: tenantId, name: 'IUT de Ngaoundéré', slug: 'iut-ngd', createdAt: now),
        Tenant(id: 't-fs', name: 'Faculté des Sciences', slug: 'fs-ngd', status: 'actif', createdAt: now),
      ],
      users: users,
      promotions: promotions,
      rooms: rooms,
      slots: slots,
      events: events,
      requests: [],
      notifications: notifications,
      groups: groups,
      messages: messages,
      audit: audit,
    );
  }
}
