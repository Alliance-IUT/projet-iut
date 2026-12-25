import 'dart:math';
import 'package:flutter/material.dart';

const List<String> kDaysShort = ['Lun', 'Mar', 'Mer', 'Jeu', 'Ven', 'Sam'];
const List<String> kDaysFull = ['Lundi', 'Mardi', 'Mercredi', 'Jeudi', 'Vendredi', 'Samedi'];
const List<String> kMonths = [
  'janvier', 'février', 'mars', 'avril', 'mai', 'juin',
  'juillet', 'août', 'septembre', 'octobre', 'novembre', 'décembre'
];

int _dayIndex(int wd) => wd < 1 ? 0 : (wd > 6 ? 5 : wd - 1);
String dayShort(int wd) => kDaysShort[_dayIndex(wd)];
String dayFull(int wd) => kDaysFull[_dayIndex(wd)];

String fmtMin(int m) =>
    '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}';
String fmtRange(int s, int e) => '${fmtMin(s)} – ${fmtMin(e)}';

String fmtDuration(int minutes) {
  final h = minutes ~/ 60;
  final m = minutes % 60;
  if (h == 0) return '$m min';
  if (m == 0) return '${h}h';
  return '${h}h${m.toString().padLeft(2, '0')}';
}

final Random _rnd = Random();
String newId([String prefix = 'id']) =>
    '$prefix-${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}${_rnd.nextInt(0xFFFF).toRadixString(36)}';

/// Applique une opacité sans API dépréciée.
Color alpha(Color c, double o) => c.withAlpha((o.clamp(0.0, 1.0) * 255).round());

String two(int n) => n.toString().padLeft(2, '0');

String fmtDateTime(DateTime d) {
  final l = d.toLocal();
  return '${two(l.day)}/${two(l.month)} ${two(l.hour)}:${two(l.minute)}';
}

String fmtLongDate(DateTime d) => '${dayFullFromDart(d.weekday)} ${d.day} ${kMonths[d.month - 1]} ${d.year}';

String dayFullFromDart(int weekday) => weekday == 7 ? 'Dimanche' : kDaysFull[weekday - 1];

String timeAgo(DateTime d) {
  final diff = DateTime.now().difference(d);
  if (diff.inMinutes < 1) return 'à l’instant';
  if (diff.inMinutes < 60) return 'il y a ${diff.inMinutes} min';
  if (diff.inHours < 24) return 'il y a ${diff.inHours} h';
  return 'il y a ${diff.inDays} j';
}
