import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/util.dart';
import '../data/seed.dart';
import '../domain/conflict_engine.dart';
import '../domain/models.dart';
import '../domain/security.dart';

enum LoginResult { success, mfaRequired, invalid, locked }

enum Permission { manageSlots, manageRooms, viewAudit, manageTenants, manageAgenda, handleRequests }

class OpResult {
  const OpResult.success([this.message = '']) : ok = true;
  const OpResult.fail(this.message) : ok = false;
  final bool ok;
  final String message;
}

/// État global de l'application (ChangeNotifier) : session, données, règles métier et RBAC.
/// Toutes les écritures sont vérifiées (permissions + conflits) puis journalisées
/// dans la chaîne d'audit SHA-256.
class AppState extends ChangeNotifier {
  AppState._(this._prefs, this.db);

  /// Constructeur pour les tests (aucune persistance).
  AppState.memory(Db database)
      : _prefs = null,
        db = database;

  static const String _dbKey = 'ngaouni_db_v1';
  static const String mfaDemoCode = '123456';

  final SharedPreferences? _prefs;
  Db db;

  AppUser? user;
  ThemeMode themeMode = ThemeMode.system;
  bool online = true;
  int pendingOps = 0;
  int failedLogins = 0;
  int totalFailedLogins = 0;
  DateTime? lockedUntil;
  AppUser? _mfaPending;

  static Future<AppState> load() async {
    final prefs = await SharedPreferences.getInstance();
    Db db;
    final raw = prefs.getString(_dbKey);
    if (raw != null) {
      try {
        db = Db.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      } catch (_) {
        db = Seed.build();
      }
    } else {
      db = Seed.build();
    }
    final s = AppState._(prefs, db);
    final theme = prefs.getString('theme') ?? 'system';
    s.themeMode = ThemeMode.values.firstWhere((m) => m.name == theme, orElse: () => ThemeMode.system);
    s.online = prefs.getBool('online') ?? true;
    s.pendingOps = prefs.getInt('pending') ?? 0;
    if (raw == null) await s._save();
    return s;
  }

  Future<void> _save() async {
    final p = _prefs;
    if (p == null) return;
    await p.setString(_dbKey, jsonEncode(db.toJson()));
    await p.setBool('online', online);
    await p.setInt('pending', pendingOps);
    await p.setString('theme', themeMode.name);
  }

  void _commit({bool queue = true}) {
    if (queue && !online) pendingOps++;
    unawaited(_save());
    notifyListeners();
  }

  // ───────────────────────── Accès / RBAC ─────────────────────────
  bool can(Permission p) {
    final u = user;
    if (u == null) return false;
    switch (u.role) {
      case Role.admin:
        return p == Permission.manageSlots ||
            p == Permission.manageRooms ||
            p == Permission.viewAudit ||
            p == Permission.manageTenants;
      case Role.teacher:
        return p == Permission.manageSlots || p == Permission.manageAgenda || p == Permission.handleRequests;
      case Role.student:
        return false;
    }
  }

  OpResult _deny(String what) {
    _audit('ACCESS_DENIED', '403 — accès refusé : $what');
    unawaited(_save());
    notifyListeners();
    return OpResult.fail('403 — Accès refusé : $what.');
  }

  void _audit(String action, String details, {String? actor}) {
    AuditChain.append(db.audit,
        actor: actor ?? user?.email ?? 'anonymous', action: action, details: details);
  }

  // ───────────────────────── Authentification ─────────────────────────
  int get lockSecondsLeft {
    final l = lockedUntil;
    if (l == null) return 0;
    final s = l.difference(DateTime.now()).inSeconds + 1;
    return s < 0 ? 0 : s;
  }

  LoginResult login(String email, String password) {
    final now = DateTime.now();
    if (lockedUntil != null && now.isBefore(lockedUntil!)) return LoginResult.locked;
    final mail = email.trim().toLowerCase();
    final u = db.users.where((x) => x.email.toLowerCase() == mail).firstOrNull;
    if (u == null || AuthCrypto.hashPassword(u.salt, password) != u.passHash) {
      failedLogins++;
      totalFailedLogins++;
      _audit('LOGIN_FAILED', 'Tentative de connexion invalide', actor: mail.isEmpty ? 'anonymous' : mail);
      var result = LoginResult.invalid;
      if (failedLogins >= 5) {
        lockedUntil = now.add(const Duration(seconds: 30));
        failedLogins = 0;
        _audit('LOGIN_LOCKOUT', 'Verrouillage 30 s après 5 échecs consécutifs', actor: 'system');
        result = LoginResult.locked;
      }
      unawaited(_save());
      notifyListeners();
      return result;
    }
    failedLogins = 0;
    if (u.privileged) {
      _mfaPending = u;
      return LoginResult.mfaRequired;
    }
    _openSession(u);
    return LoginResult.success;
  }

  bool verifyMfa(String code) {
    final u = _mfaPending;
    if (u == null) return false;
    if (code.trim() == mfaDemoCode) {
      _openSession(u);
      return true;
    }
    totalFailedLogins++;
    _audit('MFA_FAILED', 'Code MFA invalide', actor: u.email);
    unawaited(_save());
    notifyListeners();
    return false;
  }

  void cancelMfa() => _mfaPending = null;

  void _openSession(AppUser u) {
    user = u;
    _mfaPending = null;
    _audit('LOGIN_OK', 'Session ouverte (${u.role.label})', actor: u.email);
    unawaited(_save());
    notifyListeners();
  }

  void logout() {
    if (user != null) _audit('LOGOUT', 'Session fermée');
    user = null;
    unawaited(_save());
    notifyListeners();
  }

  // ───────────────────────── Requêtes (lecture) ─────────────────────────
  String get tid => user?.tenantId ?? Seed.tenantId;
  Tenant get tenant => db.tenants.firstWhere((t) => t.id == tid, orElse: () => db.tenants.first);

  List<Promotion> get promotions => db.promotions.where((p) => p.tenantId == tid).toList();
  List<Room> get rooms => db.rooms.where((r) => r.tenantId == tid).toList();
  List<AppUser> get teachers =>
      db.users.where((u) => u.tenantId == tid && u.role == Role.teacher).toList();
  List<CourseSlot> get tenantSlots => db.slots.where((s) => s.tenantId == tid).toList();

  /// Créneaux visibles par l'utilisateur courant par défaut.
  List<CourseSlot> get visibleSlots {
    final u = user;
    if (u == null) return const [];
    switch (u.role) {
      case Role.student:
        return tenantSlots.where((s) => s.promotionId == u.promotionId).toList();
      case Role.teacher:
        return tenantSlots.where((s) => s.teacherId == u.id).toList();
      case Role.admin:
        return tenantSlots;
    }
  }

  List<PersonalEvent> get myEvents =>
      db.events.where((e) => e.teacherId == user?.id).toList()
        ..sort((a, b) => a.weekday != b.weekday ? a.weekday - b.weekday : a.startMin - b.startMin);

  List<AppNotification> get myNotifications =>
      db.notifications.where((n) => n.userId == user?.id).toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  int get unreadCount => myNotifications.where((n) => !n.read).length;

  List<SwapRequest> get incomingRequests =>
      db.requests.where((r) => r.toTeacherId == user?.id).toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  List<SwapRequest> get outgoingRequests =>
      db.requests.where((r) => r.fromTeacherId == user?.id).toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  int get pendingIncoming => incomingRequests.where((r) => r.status == RequestStatus.pending).length;

  int? get auditBrokenIndex => AuditChain.firstBroken(db.audit);

  int promoColorIndex(String promoId) {
    final i = promotions.indexWhere((p) => p.id == promoId);
    return i < 0 ? 0 : i;
  }

  List<CourseSlot> slotsOnDay(List<CourseSlot> list, int weekday) =>
      list.where((s) => s.weekday == weekday).toList()..sort((a, b) => a.startMin - b.startMin);

  /// Prochain cours (à partir de maintenant) parmi les créneaux visibles.
  CourseSlot? nextSlot() {
    final now = DateTime.now();
    final nowMin = now.hour * 60 + now.minute;
    final list = visibleSlots;
    for (var offset = 0; offset < 7; offset++) {
      final wd = ((now.weekday - 1 + offset) % 7) + 1;
      if (wd == 7) continue;
      final day = slotsOnDay(list, wd).where((s) => offset > 0 || s.endMin > nowMin).toList();
      if (day.isNotEmpty) return day.first;
    }
    return null;
  }

  double roomOccupancy(String roomId) {
    final minutes = tenantSlots.where((s) => s.roomId == roomId).fold<int>(0, (a, s) => a + s.duration);
    const capacity = 6 * (kDayEnd - kDayStart);
    return minutes / capacity;
  }

  int weeklyMinutes(String teacherId) =>
      tenantSlots.where((s) => s.teacherId == teacherId).fold<int>(0, (a, s) => a + s.duration);

  String exportCsv(List<CourseSlot> list) {
    final rows = <String>['Jour;Début;Fin;Cours;Salle;Enseignant;Promotion'];
    final sorted = [...list]..sort((a, b) => a.weekday != b.weekday ? a.weekday - b.weekday : a.startMin - b.startMin);
    for (final s in sorted) {
      rows.add([
        dayFull(s.weekday),
        fmtMin(s.startMin),
        fmtMin(s.endMin),
        s.title,
        db.roomName(s.roomId),
        db.userName(s.teacherId),
        db.promoLabel(s.promotionId),
      ].join(';'));
    }
    return rows.join('\n');
  }

  // ───────────────────────── Notifications ─────────────────────────
  void _notify(String userId, String title, String body, String kind) {
    db.notifications.add(AppNotification(
        id: newId('n'), userId: userId, title: title, body: body, createdAt: DateTime.now(), kind: kind));
  }

  /// Notification ciblée : uniquement les étudiants de la promotion concernée.
  int _notifyPromotion(String promoId, String title, String body) {
    var n = 0;
    for (final u in db.users) {
      if (u.role == Role.student && u.promotionId == promoId && u.tenantId == tid) {
        _notify(u.id, title, body, 'slot');
        n++;
      }
    }
    return n;
  }

  void markRead(String id) {
    for (final n in db.notifications) {
      if (n.id == id) n.read = true;
    }
    _commit(queue: false);
  }

  void markAllRead() {
    for (final n in db.notifications) {
      if (n.userId == user?.id) n.read = true;
    }
    _commit(queue: false);
  }

  String _describe(CourseSlot s) =>
      '${s.title} · ${db.promoLabel(s.promotionId)} · ${dayShort(s.weekday)} ${fmtRange(s.startMin, s.endMin)} · ${db.roomName(s.roomId)}';

  // ───────────────────────── Cours ─────────────────────────
  OpResult addSlot(CourseSlot s) {
    final u = user;
    if (u == null || !can(Permission.manageSlots)) return _deny('création de cours');
    if (u.role == Role.teacher && s.teacherId != u.id) return _deny('création de cours pour un autre enseignant');
    final conflicts = ConflictEngine.detect(db, s);
    if (conflicts.isNotEmpty) return OpResult.fail('Conflit : ${conflicts.first.message}');
    final slot = s.copyWith(id: newId('slot'), tenantId: tid);
    db.slots.add(slot);
    _audit('SLOT_CREATE', _describe(slot));
    final n = _notifyPromotion(slot.promotionId, 'Nouveau cours programmé', _describe(slot));
    if (slot.teacherId != u.id) {
      _notify(slot.teacherId, 'Cours ajouté à votre emploi du temps', _describe(slot), 'slot');
    }
    _commit();
    return OpResult.success('Cours enregistré · $n étudiant(s) notifié(s) dans la promotion concernée.');
  }

  OpResult updateSlot(CourseSlot s) {
    final u = user;
    if (u == null || !can(Permission.manageSlots)) return _deny('modification de cours');
    final i = db.slots.indexWhere((x) => x.id == s.id);
    if (i < 0) return const OpResult.fail('Ce cours n’existe plus.');
    if (u.role == Role.teacher && db.slots[i].teacherId != u.id) return _deny('modification du cours d’un collègue');
    final conflicts = ConflictEngine.detect(db, s, ignoreSlotId: s.id);
    if (conflicts.isNotEmpty) return OpResult.fail('Conflit : ${conflicts.first.message}');
    db.slots[i] = s;
    _audit('SLOT_UPDATE', _describe(s));
    final n = _notifyPromotion(s.promotionId, 'Emploi du temps modifié', _describe(s));
    _commit();
    return OpResult.success('Cours modifié · $n étudiant(s) notifié(s).');
  }

  OpResult deleteSlot(String id) {
    final u = user;
    if (u == null || !can(Permission.manageSlots)) return _deny('suppression de cours');
    final i = db.slots.indexWhere((x) => x.id == id);
    if (i < 0) return const OpResult.fail('Ce cours n’existe plus.');
    final s = db.slots[i];
    if (u.role == Role.teacher && s.teacherId != u.id) return _deny('suppression du cours d’un collègue');
    db.slots.removeAt(i);
    _audit('SLOT_DELETE', _describe(s));
    _notifyPromotion(s.promotionId, 'Cours annulé', _describe(s));
    _commit();
    return const OpResult.success('Cours supprimé et promotion notifiée.');
  }

  // ───────────────────────── Permutation / libération de salle ─────────────────────────
  OpResult requestSwap(CourseSlot draft, CourseSlot blocking) {
    final u = user;
    if (u == null || !can(Permission.handleRequests)) return _deny('demande de permutation');
    final duplicate = db.requests.any((r) =>
        r.status == RequestStatus.pending &&
        r.blockingSlotId == blocking.id &&
        r.fromTeacherId == draft.teacherId);
    if (duplicate) return const OpResult.fail('Une demande est déjà en attente pour ce créneau.');
    final req = SwapRequest(
      id: newId('req'),
      tenantId: tid,
      fromTeacherId: draft.teacherId,
      toTeacherId: blocking.teacherId,
      blockingSlotId: blocking.id,
      draft: draft,
      createdAt: DateTime.now(),
    );
    db.requests.add(req);
    _audit('SWAP_REQUEST', '${db.userName(req.fromTeacherId)} → ${db.userName(req.toTeacherId)} : ${_describe(draft)}');
    _notify(
      req.toTeacherId,
      'Demande de permutation / libération de salle',
      '${db.userName(req.fromTeacherId)} souhaite occuper ${dayShort(draft.weekday)} ${fmtRange(draft.startMin, draft.endMin)} en ${db.roomName(draft.roomId)}.',
      'swap',
    );
    _commit();
    return OpResult.success('Demande envoyée à ${db.userName(req.toTeacherId)}.');
  }

  /// Transaction atomique : libère le créneau bloquant, place le nouveau cours,
  /// replanifie automatiquement le cours déplacé ; en cas d'échec, tout est annulé.
  OpResult acceptSwap(String requestId) {
    final u = user;
    final ri = db.requests.indexWhere((r) => r.id == requestId);
    if (u == null || ri < 0) return const OpResult.fail('Demande introuvable.');
    final r = db.requests[ri];
    if (r.toTeacherId != u.id) return _deny('validation d’une demande qui ne vous est pas adressée');
    if (r.status != RequestStatus.pending) return const OpResult.fail('Cette demande a déjà été traitée.');
    final bi = db.slots.indexWhere((s) => s.id == r.blockingSlotId);
    if (bi < 0) return const OpResult.fail('Le créneau concerné n’existe plus.');

    final removed = db.slots.removeAt(bi);
    final remaining = ConflictEngine.detect(db, r.draft);
    if (remaining.isNotEmpty) {
      db.slots.insert(bi, removed);
      return OpResult.fail('Permutation impossible : ${remaining.first.message}');
    }
    final newSlot = r.draft.copyWith(id: newId('slot'), tenantId: tid);
    db.slots.add(newSlot);
    final alt = ConflictEngine.suggest(db, removed, limit: 1);
    if (alt.isEmpty) {
      db.slots.remove(newSlot);
      db.slots.insert(bi, removed);
      return const OpResult.fail('Aucun créneau alternatif disponible pour votre cours : permutation annulée.');
    }
    final moved = alt.first;
    db.slots.add(moved);
    r.status = RequestStatus.accepted;

    _audit('SWAP_ACCEPT',
        '${db.userName(r.toTeacherId)} libère ${_describe(removed)} → replanifié ${dayShort(moved.weekday)} ${fmtRange(moved.startMin, moved.endMin)} (${db.roomName(moved.roomId)}) ; nouveau cours : ${_describe(newSlot)}');
    _notify(r.fromTeacherId, 'Demande acceptée', 'Votre cours « ${newSlot.title} » est confirmé : ${_describe(newSlot)}.', 'swap');
    _notify(r.toTeacherId, 'Permutation confirmée',
        'Votre cours « ${moved.title} » est replanifié : ${dayShort(moved.weekday)} ${fmtRange(moved.startMin, moved.endMin)} en ${db.roomName(moved.roomId)}.', 'swap');
    _notifyPromotion(newSlot.promotionId, 'Nouveau cours programmé', _describe(newSlot));
    _notifyPromotion(moved.promotionId, 'Cours déplacé', 'Ancien horaire : ${dayShort(removed.weekday)} ${fmtRange(removed.startMin, removed.endMin)}. Nouveau : ${_describe(moved)}.');
    _commit();
    return const OpResult.success('Permutation validée : les deux emplois du temps et les promotions concernées ont été mis à jour.');
  }

  OpResult declineSwap(String requestId) {
    final u = user;
    final ri = db.requests.indexWhere((r) => r.id == requestId);
    if (u == null || ri < 0) return const OpResult.fail('Demande introuvable.');
    final r = db.requests[ri];
    if (r.toTeacherId != u.id) return _deny('refus d’une demande qui ne vous est pas adressée');
    if (r.status != RequestStatus.pending) return const OpResult.fail('Cette demande a déjà été traitée.');
    r.status = RequestStatus.declined;
    _audit('SWAP_DECLINE', 'Demande refusée par ${db.userName(r.toTeacherId)}');
    _notify(r.fromTeacherId, 'Demande refusée', '${db.userName(r.toTeacherId)} a refusé votre demande de permutation.', 'swap');
    _commit();
    return const OpResult.success('Demande refusée.');
  }

  // ───────────────────────── Agenda personnel ─────────────────────────
  OpResult saveEvent(PersonalEvent e) {
    final u = user;
    if (u == null || !can(Permission.manageAgenda)) return _deny('agenda personnel');
    if (e.teacherId != u.id) return _deny('agenda d’un autre enseignant');
    final i = db.events.indexWhere((x) => x.id == e.id);
    if (i >= 0) {
      db.events[i] = e;
      _audit('AGENDA_UPDATE', '${e.title} · ${dayShort(e.weekday)} ${fmtRange(e.startMin, e.endMin)}');
    } else {
      db.events.add(e);
      _audit('AGENDA_CREATE', '${e.title} · ${dayShort(e.weekday)} ${fmtRange(e.startMin, e.endMin)}');
    }
    _commit();
    return const OpResult.success('Agenda personnel enregistré.');
  }

  OpResult deleteEvent(String id) {
    final u = user;
    if (u == null || !can(Permission.manageAgenda)) return _deny('agenda personnel');
    final i = db.events.indexWhere((x) => x.id == id && x.teacherId == u.id);
    if (i < 0) return const OpResult.fail('Activité introuvable.');
    final e = db.events.removeAt(i);
    _audit('AGENDA_DELETE', e.title);
    _commit();
    return const OpResult.success('Activité supprimée.');
  }

  /// « Reporter l'activité personnelle » : décale l'engagement privé vers le prochain créneau libre.
  OpResult postponeEvent(String id) {
    final u = user;
    if (u == null || !can(Permission.manageAgenda)) return _deny('agenda personnel');
    final i = db.events.indexWhere((x) => x.id == id && x.teacherId == u.id);
    if (i < 0) return const OpResult.fail('Activité introuvable.');
    final moved = ConflictEngine.relocate(db, db.events[i]);
    if (moved == null) return const OpResult.fail('Aucun créneau libre trouvé cette semaine.');
    db.events[i] = moved;
    _audit('AGENDA_POSTPONE', '« ${moved.title} » reportée au ${dayFull(moved.weekday)} ${fmtRange(moved.startMin, moved.endMin)}');
    _commit();
    return OpResult.success('« ${moved.title} » reportée au ${dayFull(moved.weekday)} ${fmtRange(moved.startMin, moved.endMin)}.');
  }

  // ───────────────────────── Salles / établissements ─────────────────────────
  OpResult addRoom(String name, int capacity, String kind) {
    if (!can(Permission.manageRooms)) return _deny('gestion des salles');
    final n = name.trim();
    if (n.isEmpty) return const OpResult.fail('Nom de salle requis.');
    if (rooms.any((r) => r.name.toLowerCase() == n.toLowerCase())) return const OpResult.fail('Cette salle existe déjà.');
    db.rooms.add(Room(id: newId('r'), tenantId: tid, name: n, capacity: capacity, kind: kind));
    _audit('ROOM_CREATE', '$n · $capacity places');
    _commit();
    return const OpResult.success('Salle ajoutée.');
  }

  OpResult addTenant(String name, String slug) {
    if (!can(Permission.manageTenants)) return _deny('provisionnement d’un établissement');
    final n = name.trim();
    final s = slug.trim().toLowerCase();
    if (n.length < 3) return const OpResult.fail('Nom trop court.');
    if (!RegExp(r'^[a-z0-9-]{3,24}$').hasMatch(s)) {
      return const OpResult.fail('Identifiant invalide : 3 à 24 caractères (a-z, 0-9, tiret).');
    }
    if (db.tenants.any((t) => t.slug == s)) return const OpResult.fail('Cet identifiant est déjà utilisé.');
    db.tenants.add(Tenant(id: newId('t'), name: n, slug: s, createdAt: DateTime.now()));
    _audit('TENANT_CREATE', 'Instance « $n » ($s) provisionnée — réseau et schéma dédiés');
    _commit();
    return const OpResult.success('Instance provisionnée.');
  }

  /// Démonstration SOC : tentative d'accès à une ressource interdite (HTTP 403).
  OpResult simulateForbidden() {
    _audit('ACCESS_DENIED', '403 — tentative d’accès à /api/admin/audit/export sans privilège');
    unawaited(_save());
    notifyListeners();
    return const OpResult.fail('403 — Accès refusé : événement journalisé et alerte SIEM simulée.');
  }

  // ───────────────────────── Messagerie ─────────────────────────
  bool isMember(ChatGroup g) {
    final u = user;
    if (u == null) return false;
    if (u.role == Role.admin) return true;
    switch (g.kind) {
      case GroupKind.all:
        return true;
      case GroupKind.staff:
        return u.role != Role.student;
      case GroupKind.promotion:
        if (u.role == Role.student) return u.promotionId == g.key;
        return tenantSlots.any((s) => s.teacherId == u.id && s.promotionId == g.key);
      case GroupKind.filiere:
        if (u.role == Role.student) return db.promoById(u.promotionId ?? '')?.filiere == g.key;
        return tenantSlots.any((s) => s.teacherId == u.id && db.promoById(s.promotionId)?.filiere == g.key);
    }
  }

  List<ChatGroup> get myGroups => db.groups.where((g) => g.tenantId == tid && isMember(g)).toList();

  List<ChatMessage> messagesFor(String groupId) =>
      db.messages.where((m) => m.groupId == groupId).toList()..sort((a, b) => a.createdAt.compareTo(b.createdAt));

  ChatMessage? lastMessage(String groupId) {
    final l = messagesFor(groupId);
    return l.isEmpty ? null : l.last;
  }

  OpResult sendMessage(String groupId, String text) {
    final u = user;
    final g = db.groups.where((x) => x.id == groupId).firstOrNull;
    if (u == null || g == null) return const OpResult.fail('Groupe introuvable.');
    if (!isMember(g)) return _deny('envoi dans un groupe dont vous n’êtes pas membre');
    final t = text.trim();
    if (t.isEmpty) return const OpResult.fail('Message vide.');
    db.messages.add(ChatMessage(
        id: newId('m'), groupId: groupId, senderId: u.id, text: t, createdAt: DateTime.now(), pending: !online));
    _commit();
    return const OpResult.success();
  }

  // ───────────────────────── Réseau, thème, réinitialisation ─────────────────────────
  void setOnline(bool value) {
    if (online == value) return;
    online = value;
    if (value) {
      final n = pendingOps;
      pendingOps = 0;
      for (final m in db.messages) {
        m.pending = false;
      }
      if (n > 0) {
        _audit('SYNC', '$n opération(s) locale(s) synchronisée(s) avec le serveur');
        if (user != null) {
          _notify(user!.id, 'Synchronisation terminée', '$n opération(s) effectuée(s) hors-ligne ont été envoyées.', 'sync');
        }
      }
    } else {
      _audit('OFFLINE', 'Passage en mode hors-ligne (cache local)');
    }
    unawaited(_save());
    notifyListeners();
  }

  void setThemeMode(ThemeMode m) {
    themeMode = m;
    unawaited(_save());
    notifyListeners();
  }

  void resetDemo() {
    db = Seed.build();
    user = null;
    pendingOps = 0;
    online = true;
    failedLogins = 0;
    totalFailedLogins = 0;
    lockedUntil = null;
    unawaited(_save());
    notifyListeners();
  }
}

/// Fournit l'état à tout l'arbre de widgets et le reconstruit à chaque changement.
class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child}) : super(notifier: state);

  /// À utiliser dans `build` : abonne le widget aux changements.
  static AppState of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;

  /// À utiliser dans les callbacks / initState : lecture sans abonnement.
  static AppState read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<AppScope>()!.notifier!;
}
