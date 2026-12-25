/// Briques de sécurité : journal d'audit chaîné en SHA-256 (WORM logique)
/// et hachage salé des mots de passe.
library;

import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'models.dart';

class AuthCrypto {
  /// Hachage salé SHA-256 (démonstration). En production serveur : Argon2id / bcrypt.
  static String hashPassword(String salt, String password) =>
      sha256.convert(utf8.encode('$salt::$password')).toString();
}

class AuditChain {
  static const String genesisHash =
      '0000000000000000000000000000000000000000000000000000000000000000';

  static String compute({
    required int index,
    required String ts,
    required String actor,
    required String action,
    required String details,
    required String prevHash,
  }) =>
      sha256.convert(utf8.encode('$index|$ts|$actor|$action|$details|$prevHash')).toString();

  /// Ajoute une entrée à la fin de la chaîne (append-only).
  static AuditEntry append(
    List<AuditEntry> chain, {
    required String actor,
    required String action,
    required String details,
    DateTime? at,
  }) {
    final index = chain.length;
    final prev = chain.isEmpty ? genesisHash : chain.last.hash;
    final ts = (at ?? DateTime.now()).toUtc().toIso8601String();
    final hash = compute(
        index: index, ts: ts, actor: actor, action: action, details: details, prevHash: prev);
    final e = AuditEntry(
        index: index, ts: ts, actor: actor, action: action, details: details, prevHash: prev, hash: hash);
    chain.add(e);
    return e;
  }

  /// Retourne l'indice de la première entrée corrompue, ou null si la chaîne est intègre.
  static int? firstBroken(List<AuditEntry> chain) {
    var prev = genesisHash;
    for (var i = 0; i < chain.length; i++) {
      final e = chain[i];
      final expected = compute(
          index: e.index,
          ts: e.ts,
          actor: e.actor,
          action: e.action,
          details: e.details,
          prevHash: e.prevHash);
      if (e.index != i || e.prevHash != prev || e.hash != expected) return i;
      prev = e.hash;
    }
    return null;
  }
}
