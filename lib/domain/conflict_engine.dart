/// Moteur de détection de conflits : salle, enseignant, promotion et agenda personnel.
/// Toute écriture passe par ce moteur : la validation est donc « atomique » côté client
/// et reproductible côté serveur (même logique sur transaction SQL).
library;

import 'models.dart';

enum ConflictKind { room, teacher, promotion, personal }

class Conflict {
  const Conflict(this.kind, this.message, {this.otherSlot, this.personal});
  final ConflictKind kind;
  final String message;
  final CourseSlot? otherSlot;
  final PersonalEvent? personal;
}

class ConflictEngine {
  static bool overlaps(int aStart, int aEnd, int bStart, int bEnd) => aStart < bEnd && bStart < aEnd;

  static String _range(int s, int e) {
    String f(int m) => '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}';
    return '${f(s)}–${f(e)}';
  }

  static List<Conflict> detect(Db db, CourseSlot c, {String? ignoreSlotId}) {
    final out = <Conflict>[];
    for (final s in db.slots) {
      if (s.id == ignoreSlotId || s.tenantId != c.tenantId || s.weekday != c.weekday) continue;
      if (!overlaps(c.startMin, c.endMin, s.startMin, s.endMin)) continue;
      final when = _range(s.startMin, s.endMin);
      if (s.roomId == c.roomId) {
        out.add(Conflict(
            ConflictKind.room,
            'Salle ${db.roomName(s.roomId)} déjà occupée ($when) par ${db.userName(s.teacherId)} — ${s.title}.',
            otherSlot: s));
      }
      if (s.teacherId == c.teacherId) {
        out.add(Conflict(ConflictKind.teacher,
            'L’enseignant ${db.userName(c.teacherId)} a déjà cours ($when) : ${s.title}.',
            otherSlot: s));
      }
      if (s.promotionId == c.promotionId) {
        out.add(Conflict(ConflictKind.promotion,
            'La promotion ${db.promoLabel(c.promotionId)} a déjà cours ($when) : ${s.title}.',
            otherSlot: s));
      }
    }
    for (final e in db.events) {
      if (e.teacherId != c.teacherId || e.weekday != c.weekday) continue;
      if (overlaps(c.startMin, c.endMin, e.startMin, e.endMin)) {
        out.add(Conflict(ConflictKind.personal,
            'Agenda personnel : « ${e.title} » (${_range(e.startMin, e.endMin)}).',
            personal: e));
      }
    }
    return out;
  }

  /// Propose des créneaux libres compatibles (même durée), en privilégiant le même jour et la même salle.
  static List<CourseSlot> suggest(Db db, CourseSlot c, {String? ignoreSlotId, int limit = 6}) {
    final dur = c.duration;
    final out = <CourseSlot>[];
    final sameTenantRooms = db.rooms.where((r) => r.tenantId == c.tenantId).toList();
    final rooms = <Room>[
      ...sameTenantRooms.where((r) => r.id == c.roomId),
      ...sameTenantRooms.where((r) => r.id != c.roomId),
    ];
    for (var d = 0; d < 6; d++) {
      final wd = ((c.weekday - 1 + d) % 6) + 1;
      for (var s = kDayStart; s + dur <= kDayEnd; s += 30) {
        for (final r in rooms) {
          final cand = c.copyWith(weekday: wd, startMin: s, endMin: s + dur, roomId: r.id);
          if (wd == c.weekday && s == c.startMin && r.id == c.roomId) continue;
          if (detect(db, cand, ignoreSlotId: ignoreSlotId).isEmpty) {
            out.add(cand);
            if (out.length >= limit) return out;
            break; // un seul choix de salle par plage horaire
          }
        }
      }
    }
    return out;
  }

  static bool _teacherFree(Db db, String teacherId, int wd, int start, int end, String? ignoreEventId) {
    for (final s in db.slots) {
      if (s.teacherId == teacherId && s.weekday == wd && overlaps(start, end, s.startMin, s.endMin)) {
        return false;
      }
    }
    for (final e in db.events) {
      if (e.id == ignoreEventId) continue;
      if (e.teacherId == teacherId && e.weekday == wd && overlaps(start, end, e.startMin, e.endMin)) {
        return false;
      }
    }
    return true;
  }

  /// Décale une activité personnelle vers le prochain créneau libre (jours suivants, même heure d'abord).
  static PersonalEvent? relocate(Db db, PersonalEvent e) {
    final dur = e.endMin - e.startMin;
    for (var d = 1; d <= 6; d++) {
      final wd = ((e.weekday - 1 + d) % 6) + 1;
      final starts = <int>[e.startMin, for (var s = kDayStart; s + dur <= kDayEnd; s += 30) s];
      for (final s in starts) {
        if (s + dur > kDayEnd) continue;
        if (_teacherFree(db, e.teacherId, wd, s, s + dur, e.id)) {
          return e.copyWith(weekday: wd, startMin: s, endMin: s + dur);
        }
      }
    }
    return null;
  }
}
