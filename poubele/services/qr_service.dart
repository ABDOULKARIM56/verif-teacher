import '../core/app_config.dart';

/// Contenu encodé dans un QR code de présence.
///
/// Format : `EMIG-PRESENCE|v1|<seanceId>|<slot>`
/// - `slot` est l'index du créneau de 30 secondes courant.
class QrToken {
  const QrToken({required this.seanceId, required this.slot});

  final String seanceId;
  final int slot;

  String get payload => '${QrService.prefix}|v1|$seanceId|$slot';

  @override
  String toString() => payload;
}

enum QrCheck {
  valid,
  malformed,
  wrongSession,
  expired;

  String get label {
    switch (this) {
      case QrCheck.valid:
        return 'QR code valide';
      case QrCheck.malformed:
        return 'Ce QR code ne correspond pas à un pointage.';
      case QrCheck.wrongSession:
        return "Ce QR code appartient à une autre séance.";
      case QrCheck.expired:
        return 'QR code expiré. Demandez le code affiché par l\'enseignant.';
    }
  }
}

class QrResult {
  const QrResult(this.check, [this.token]);

  final QrCheck check;
  final QrToken? token;

  bool get isValid => check == QrCheck.valid;
}

/// Génération et vérification des QR codes de présence.
///
/// La logique est pure (aucune dépendance à Flutter ni à Firebase) pour être
/// testable unitairement.
class QrService {
  const QrService();

  static const String prefix = 'EMIG-PRESENCE';
  static const String equipmentPrefix = 'EMIG-EQUIPEMENT';

  /// Index du créneau de 30 secondes pour une date donnée.
  static int slotFor(DateTime dateTime) {
    return dateTime.millisecondsSinceEpoch ~/
        AppConfig.qrSlotDuration.inMilliseconds;
  }

  /// Durée restante avant le prochain changement de code.
  static Duration remainingInSlot(DateTime dateTime) {
    final elapsed = dateTime.millisecondsSinceEpoch %
        AppConfig.qrSlotDuration.inMilliseconds;
    return Duration(
      milliseconds: AppConfig.qrSlotDuration.inMilliseconds - elapsed,
    );
  }

  static QrToken generate(String seanceId, {DateTime? now}) {
    return QrToken(
      seanceId: seanceId,
      slot: slotFor(now ?? DateTime.now()),
    );
  }

  static QrToken? parse(String raw) {
    final parts = raw.trim().split('|');
    if (parts.length != 4) return null;
    if (parts[0] != prefix || parts[1] != 'v1') return null;
    final seanceId = parts[2].trim();
    final slot = int.tryParse(parts[3].trim());
    if (seanceId.isEmpty || slot == null) return null;
    return QrToken(seanceId: seanceId, slot: slot);
  }

  /// Contenu du QR code collé sur un équipement de laboratoire.
  static String equipmentPayload(String code) =>
      '$equipmentPrefix|v1|${code.trim()}';

  /// Retourne le code d'un équipement, ou `null` si le QR n'en est pas un.
  static String? parseEquipmentCode(String raw) {
    final parts = raw.trim().split('|');
    if (parts.length != 3) return null;
    if (parts[0] != equipmentPrefix || parts[1] != 'v1') return null;
    final code = parts[2].trim();
    return code.isEmpty ? null : code;
  }

  /// Vérifie qu'un QR scanné correspond bien à la séance et n'est pas périmé.
  ///
  /// On accepte le créneau courant et, pendant [AppConfig.qrGraceSlots], le
  /// créneau précédent pour absorber la latence du scan.
  static QrResult check(
    String raw, {
    required String expectedSeanceId,
    DateTime? now,
  }) {
    final token = parse(raw);
    if (token == null) return const QrResult(QrCheck.malformed);
    if (token.seanceId != expectedSeanceId) {
      return QrResult(QrCheck.wrongSession, token);
    }
    final currentSlot = slotFor(now ?? DateTime.now());
    final age = currentSlot - token.slot;
    if (age < 0 || age > AppConfig.qrGraceSlots) {
      return QrResult(QrCheck.expired, token);
    }
    return QrResult(QrCheck.valid, token);
  }
}
