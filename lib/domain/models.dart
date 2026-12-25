/// Modèles métier de NgaoUni EDT.
/// Tous les objets sont sérialisables en JSON pour la persistance locale
/// (cache hors-ligne) et pourront être exposés tels quels par l'API serveur.
library;

const int kDayStart = 8 * 60; // 08:00
const int kDayEnd = 19 * 60; // 19:00

T _enum<T extends Enum>(List<T> values, Object? name, T fallback) {
  for (final v in values) {
    if (v.name == name) return v;
  }
  return fallback;
}

List<T> _list<T>(Map<String, dynamic> j, String k, T Function(Map<String, dynamic>) f) {
  final raw = (j[k] as List?) ?? const [];
  return raw.map((e) => f(Map<String, dynamic>.from(e as Map))).toList();
}

// ───────────────────────────── Rôles ─────────────────────────────
enum Role { admin, teacher, student }

extension RoleX on Role {
  String get label {
    switch (this) {
      case Role.admin:
        return 'Direction / Admin';
      case Role.teacher:
        return 'Enseignant';
      case Role.student:
        return 'Étudiant';
    }
  }
}

// ───────────────────────────── Établissement ─────────────────────────────
class Tenant {
  Tenant({
    required this.id,
    required this.name,
    required this.slug,
    this.status = 'actif',
    required this.createdAt,
  });
  final String id;
  final String name;
  final String slug;
  final String status;
  final DateTime createdAt;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'slug': slug,
        'status': status,
        'createdAt': createdAt.toIso8601String(),
      };
  factory Tenant.fromJson(Map<String, dynamic> j) => Tenant(
        id: j['id'] as String,
        name: j['name'] as String,
        slug: j['slug'] as String,
        status: (j['status'] as String?) ?? 'actif',
        createdAt: DateTime.parse(j['createdAt'] as String),
      );
}

// ───────────────────────────── Utilisateur ─────────────────────────────
class AppUser {
  AppUser({
    required this.id,
    required this.tenantId,
    required this.name,
    required this.email,
    required this.role,
    required this.salt,
    required this.passHash,
    this.promotionId,
    this.department = '',
  });
  final String id;
  final String tenantId;
  final String name;
  final String email;
  final Role role;
  final String salt;
  final String passHash;
  final String? promotionId;
  final String department;

  /// Les comptes privilégiés (admin, enseignant) exigent une double authentification.
  bool get privileged => role != Role.student;

  static const Set<String> _titles = {'Dr', 'Pr', 'M.', 'Mme', 'Mlle'};

  List<String> get _parts => name.split(' ').where((p) => p.isNotEmpty).toList();

  /// « Dr Mbarga Paul » → « Paul » ; « Étudiant RSI 2 » → « Étudiant ».
  String get firstName {
    final parts = _parts;
    if (parts.isEmpty) return name;
    if (_titles.contains(parts.first) && parts.length >= 3) return parts.last;
    return parts.first;
  }

  String get initials {
    final parts = _parts.where((p) => !_titles.contains(p)).toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts[0].substring(0, 1) + parts[1].substring(0, 1)).toUpperCase();
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'tenantId': tenantId,
        'name': name,
        'email': email,
        'role': role.name,
        'salt': salt,
        'passHash': passHash,
        'promotionId': promotionId,
        'department': department,
      };
  factory AppUser.fromJson(Map<String, dynamic> j) => AppUser(
        id: j['id'] as String,
        tenantId: j['tenantId'] as String,
        name: j['name'] as String,
        email: j['email'] as String,
        role: _enum(Role.values, j['role'], Role.student),
        salt: j['salt'] as String,
        passHash: j['passHash'] as String,
        promotionId: j['promotionId'] as String?,
        department: (j['department'] as String?) ?? '',
      );
}

// ───────────────────────────── Promotion / Salle ─────────────────────────────
class Promotion {
  Promotion({required this.id, required this.tenantId, required this.label, required this.filiere, required this.level});
  final String id;
  final String tenantId;
  final String label;
  final String filiere;
  final String level;

  Map<String, dynamic> toJson() =>
      {'id': id, 'tenantId': tenantId, 'label': label, 'filiere': filiere, 'level': level};
  factory Promotion.fromJson(Map<String, dynamic> j) => Promotion(
        id: j['id'] as String,
        tenantId: j['tenantId'] as String,
        label: j['label'] as String,
        filiere: j['filiere'] as String,
        level: j['level'] as String,
      );
}

class Room {
  Room({required this.id, required this.tenantId, required this.name, required this.capacity, this.kind = 'Salle'});
  final String id;
  final String tenantId;
  final String name;
  final int capacity;
  final String kind;

  Map<String, dynamic> toJson() =>
      {'id': id, 'tenantId': tenantId, 'name': name, 'capacity': capacity, 'kind': kind};
  factory Room.fromJson(Map<String, dynamic> j) => Room(
        id: j['id'] as String,
        tenantId: j['tenantId'] as String,
        name: j['name'] as String,
        capacity: (j['capacity'] as num).toInt(),
        kind: (j['kind'] as String?) ?? 'Salle',
      );
}

// ───────────────────────────── Créneau de cours ─────────────────────────────
class CourseSlot {
  const CourseSlot({
    required this.id,
    required this.tenantId,
    required this.title,
    required this.teacherId,
    required this.roomId,
    required this.promotionId,
    required this.weekday,
    required this.startMin,
    required this.endMin,
  });
  final String id;
  final String tenantId;
  final String title;
  final String teacherId;
  final String roomId;
  final String promotionId;

  /// 1 = lundi … 6 = samedi
  final int weekday;
  final int startMin;
  final int endMin;

  int get duration => endMin - startMin;

  CourseSlot copyWith({
    String? id,
    String? tenantId,
    String? title,
    String? teacherId,
    String? roomId,
    String? promotionId,
    int? weekday,
    int? startMin,
    int? endMin,
  }) =>
      CourseSlot(
        id: id ?? this.id,
        tenantId: tenantId ?? this.tenantId,
        title: title ?? this.title,
        teacherId: teacherId ?? this.teacherId,
        roomId: roomId ?? this.roomId,
        promotionId: promotionId ?? this.promotionId,
        weekday: weekday ?? this.weekday,
        startMin: startMin ?? this.startMin,
        endMin: endMin ?? this.endMin,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'tenantId': tenantId,
        'title': title,
        'teacherId': teacherId,
        'roomId': roomId,
        'promotionId': promotionId,
        'weekday': weekday,
        'startMin': startMin,
        'endMin': endMin,
      };
  factory CourseSlot.fromJson(Map<String, dynamic> j) => CourseSlot(
        id: j['id'] as String,
        tenantId: j['tenantId'] as String,
        title: j['title'] as String,
        teacherId: j['teacherId'] as String,
        roomId: j['roomId'] as String,
        promotionId: j['promotionId'] as String,
        weekday: (j['weekday'] as num).toInt(),
        startMin: (j['startMin'] as num).toInt(),
        endMin: (j['endMin'] as num).toInt(),
      );
}

// ───────────────────────────── Agenda personnel ─────────────────────────────
class PersonalEvent {
  const PersonalEvent({
    required this.id,
    required this.teacherId,
    required this.title,
    required this.weekday,
    required this.startMin,
    required this.endMin,
  });
  final String id;
  final String teacherId;
  final String title;
  final int weekday;
  final int startMin;
  final int endMin;

  PersonalEvent copyWith({String? title, int? weekday, int? startMin, int? endMin}) => PersonalEvent(
        id: id,
        teacherId: teacherId,
        title: title ?? this.title,
        weekday: weekday ?? this.weekday,
        startMin: startMin ?? this.startMin,
        endMin: endMin ?? this.endMin,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'teacherId': teacherId,
        'title': title,
        'weekday': weekday,
        'startMin': startMin,
        'endMin': endMin,
      };
  factory PersonalEvent.fromJson(Map<String, dynamic> j) => PersonalEvent(
        id: j['id'] as String,
        teacherId: j['teacherId'] as String,
        title: j['title'] as String,
        weekday: (j['weekday'] as num).toInt(),
        startMin: (j['startMin'] as num).toInt(),
        endMin: (j['endMin'] as num).toInt(),
      );
}

// ───────────────────────────── Demande de permutation ─────────────────────────────
enum RequestStatus { pending, accepted, declined }

class SwapRequest {
  SwapRequest({
    required this.id,
    required this.tenantId,
    required this.fromTeacherId,
    required this.toTeacherId,
    required this.blockingSlotId,
    required this.draft,
    this.status = RequestStatus.pending,
    required this.createdAt,
  });
  final String id;
  final String tenantId;
  final String fromTeacherId;
  final String toTeacherId;
  final String blockingSlotId;
  final CourseSlot draft;
  RequestStatus status;
  final DateTime createdAt;

  Map<String, dynamic> toJson() => {
        'id': id,
        'tenantId': tenantId,
        'fromTeacherId': fromTeacherId,
        'toTeacherId': toTeacherId,
        'blockingSlotId': blockingSlotId,
        'draft': draft.toJson(),
        'status': status.name,
        'createdAt': createdAt.toIso8601String(),
      };
  factory SwapRequest.fromJson(Map<String, dynamic> j) => SwapRequest(
        id: j['id'] as String,
        tenantId: j['tenantId'] as String,
        fromTeacherId: j['fromTeacherId'] as String,
        toTeacherId: j['toTeacherId'] as String,
        blockingSlotId: j['blockingSlotId'] as String,
        draft: CourseSlot.fromJson(Map<String, dynamic>.from(j['draft'] as Map)),
        status: _enum(RequestStatus.values, j['status'], RequestStatus.pending),
        createdAt: DateTime.parse(j['createdAt'] as String),
      );
}

// ───────────────────────────── Notifications ─────────────────────────────
class AppNotification {
  AppNotification({
    required this.id,
    required this.userId,
    required this.title,
    required this.body,
    required this.createdAt,
    this.read = false,
    this.kind = 'info',
  });
  final String id;
  final String userId;
  final String title;
  final String body;
  final DateTime createdAt;
  bool read;
  final String kind; // info | slot | swap | sync | security

  Map<String, dynamic> toJson() => {
        'id': id,
        'userId': userId,
        'title': title,
        'body': body,
        'createdAt': createdAt.toIso8601String(),
        'read': read,
        'kind': kind,
      };
  factory AppNotification.fromJson(Map<String, dynamic> j) => AppNotification(
        id: j['id'] as String,
        userId: j['userId'] as String,
        title: j['title'] as String,
        body: j['body'] as String,
        createdAt: DateTime.parse(j['createdAt'] as String),
        read: (j['read'] as bool?) ?? false,
        kind: (j['kind'] as String?) ?? 'info',
      );
}

// ───────────────────────────── Messagerie ─────────────────────────────
enum GroupKind { all, filiere, promotion, staff }

class ChatGroup {
  ChatGroup({
    required this.id,
    required this.tenantId,
    required this.name,
    required this.kind,
    this.key = '',
    this.description = '',
  });
  final String id;
  final String tenantId;
  final String name;
  final GroupKind kind;
  final String key; // filière (RSI) ou id de promotion
  final String description;

  Map<String, dynamic> toJson() => {
        'id': id,
        'tenantId': tenantId,
        'name': name,
        'kind': kind.name,
        'key': key,
        'description': description,
      };
  factory ChatGroup.fromJson(Map<String, dynamic> j) => ChatGroup(
        id: j['id'] as String,
        tenantId: j['tenantId'] as String,
        name: j['name'] as String,
        kind: _enum(GroupKind.values, j['kind'], GroupKind.all),
        key: (j['key'] as String?) ?? '',
        description: (j['description'] as String?) ?? '',
      );
}

class ChatMessage {
  ChatMessage({
    required this.id,
    required this.groupId,
    required this.senderId,
    required this.text,
    required this.createdAt,
    this.pending = false,
  });
  final String id;
  final String groupId;
  final String senderId;
  final String text;
  final DateTime createdAt;
  bool pending;

  Map<String, dynamic> toJson() => {
        'id': id,
        'groupId': groupId,
        'senderId': senderId,
        'text': text,
        'createdAt': createdAt.toIso8601String(),
        'pending': pending,
      };
  factory ChatMessage.fromJson(Map<String, dynamic> j) => ChatMessage(
        id: j['id'] as String,
        groupId: j['groupId'] as String,
        senderId: j['senderId'] as String,
        text: j['text'] as String,
        createdAt: DateTime.parse(j['createdAt'] as String),
        pending: (j['pending'] as bool?) ?? false,
      );
}

// ───────────────────────────── Journal d'audit (WORM chaîné) ─────────────────────────────
class AuditEntry {
  const AuditEntry({
    required this.index,
    required this.ts,
    required this.actor,
    required this.action,
    required this.details,
    required this.prevHash,
    required this.hash,
  });
  final int index;
  final String ts;
  final String actor;
  final String action;
  final String details;
  final String prevHash;
  final String hash;

  AuditEntry withDetails(String d) => AuditEntry(
      index: index, ts: ts, actor: actor, action: action, details: d, prevHash: prevHash, hash: hash);

  Map<String, dynamic> toJson() => {
        'index': index,
        'ts': ts,
        'actor': actor,
        'action': action,
        'details': details,
        'prevHash': prevHash,
        'hash': hash,
      };
  factory AuditEntry.fromJson(Map<String, dynamic> j) => AuditEntry(
        index: (j['index'] as num).toInt(),
        ts: j['ts'] as String,
        actor: j['actor'] as String,
        action: j['action'] as String,
        details: j['details'] as String,
        prevHash: j['prevHash'] as String,
        hash: j['hash'] as String,
      );
}

// ───────────────────────────── Base de données locale ─────────────────────────────
class Db {
  Db({
    required this.tenants,
    required this.users,
    required this.promotions,
    required this.rooms,
    required this.slots,
    required this.events,
    required this.requests,
    required this.notifications,
    required this.groups,
    required this.messages,
    required this.audit,
  });
  final List<Tenant> tenants;
  final List<AppUser> users;
  final List<Promotion> promotions;
  final List<Room> rooms;
  final List<CourseSlot> slots;
  final List<PersonalEvent> events;
  final List<SwapRequest> requests;
  final List<AppNotification> notifications;
  final List<ChatGroup> groups;
  final List<ChatMessage> messages;
  final List<AuditEntry> audit;

  AppUser? userById(String id) => users.where((u) => u.id == id).firstOrNull;
  Room? roomById(String id) => rooms.where((r) => r.id == id).firstOrNull;
  Promotion? promoById(String id) => promotions.where((p) => p.id == id).firstOrNull;
  CourseSlot? slotById(String id) => slots.where((s) => s.id == id).firstOrNull;

  String userName(String id) => userById(id)?.name ?? 'Inconnu';
  String roomName(String id) => roomById(id)?.name ?? '—';
  String promoLabel(String id) => promoById(id)?.label ?? '—';

  Map<String, dynamic> toJson() => {
        'tenants': tenants.map((e) => e.toJson()).toList(),
        'users': users.map((e) => e.toJson()).toList(),
        'promotions': promotions.map((e) => e.toJson()).toList(),
        'rooms': rooms.map((e) => e.toJson()).toList(),
        'slots': slots.map((e) => e.toJson()).toList(),
        'events': events.map((e) => e.toJson()).toList(),
        'requests': requests.map((e) => e.toJson()).toList(),
        'notifications': notifications.map((e) => e.toJson()).toList(),
        'groups': groups.map((e) => e.toJson()).toList(),
        'messages': messages.map((e) => e.toJson()).toList(),
        'audit': audit.map((e) => e.toJson()).toList(),
      };

  factory Db.fromJson(Map<String, dynamic> j) => Db(
        tenants: _list(j, 'tenants', Tenant.fromJson),
        users: _list(j, 'users', AppUser.fromJson),
        promotions: _list(j, 'promotions', Promotion.fromJson),
        rooms: _list(j, 'rooms', Room.fromJson),
        slots: _list(j, 'slots', CourseSlot.fromJson),
        events: _list(j, 'events', PersonalEvent.fromJson),
        requests: _list(j, 'requests', SwapRequest.fromJson),
        notifications: _list(j, 'notifications', AppNotification.fromJson),
        groups: _list(j, 'groups', ChatGroup.fromJson),
        messages: _list(j, 'messages', ChatMessage.fromJson),
        audit: _list(j, 'audit', AuditEntry.fromJson),
      );
}
