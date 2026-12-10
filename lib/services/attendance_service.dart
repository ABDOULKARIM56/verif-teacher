import '../models/models.dart';

/// Taux de présence d'un étudiant pour une matière.
class AttendanceStat {
  const AttendanceStat({
    required this.matiere,
    required this.totalSeances,
    required this.presentSeances,
    this.justifiedAbsences = 0,
  });

  final String matiere;
  final int totalSeances;
  final int presentSeances;
  final int justifiedAbsences;

  int get absences => totalSeances - presentSeances;

  double get rate {
    if (totalSeances == 0) return 0;
    return presentSeances / totalSeances;
  }

  String get rateLabel => '${(rate * 100).round()} %';
}

/// Calcule le taux de présence par matière.
///
/// Une présence compte une seule fois par séance, même si plusieurs documents
/// existent. Les séances encore ouvertes sont incluses dans le total.
List<AttendanceStat> computeAttendanceStats({
  required List<Seance> seances,
  required List<Presence> presences,
  required String studentId,
}) {
  final seancesByMatiere = <String, Set<String>>{};
  final matiereById = <String, String>{};
  for (final seance in seances) {
    seancesByMatiere.putIfAbsent(seance.matiere, () => <String>{}).add(seance.id);
    matiereById[seance.id] = seance.matiere;
  }

  final attended = <String, Set<String>>{};
  final justified = <String, Set<String>>{};
  for (final presence in presences) {
    if (presence.studentId != studentId) continue;
    final matiere = presence.matiere.isNotEmpty
        ? presence.matiere
        : (matiereById[presence.seanceId] ?? 'Autre');
    attended.putIfAbsent(matiere, () => <String>{}).add(presence.seanceId);
    if (presence.justificatif != null && presence.justificatif!.isNotEmpty) {
      justified.putIfAbsent(matiere, () => <String>{}).add(presence.seanceId);
    }
  }

  final stats = <AttendanceStat>[];
  seancesByMatiere.forEach((matiere, ids) {
    stats.add(AttendanceStat(
      matiere: matiere,
      totalSeances: ids.length,
      presentSeances: attended[matiere]?.length ?? 0,
      justifiedAbsences: justified[matiere]?.length ?? 0,
    ));
  });
  stats.sort((a, b) => a.matiere.toLowerCase().compareTo(b.matiere.toLowerCase()));
  return stats;
}

/// Génère un export CSV des présences (séparateur `;`, compatible Excel FR).
String buildAttendanceCsv(List<Presence> presences) {
  final buffer = StringBuffer();
  buffer.writeln(
    'Matiere;Date;Matricule;Etudiant;Latitude;Longitude;Justificatif',
  );
  final sorted = [...presences]
    ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
  for (final presence in sorted) {
    final date = _formatDate(presence.createdAt);
    buffer.writeln([
      presence.matiere,
      date,
      presence.matricule,
      presence.studentName,
      presence.latitude.toStringAsFixed(6),
      presence.longitude.toStringAsFixed(6),
      presence.justificatif ?? '',
    ].map(_escapeCsv).join(';'));
  }
  return buffer.toString();
}

String _formatDate(DateTime date) {
  String two(int value) => value.toString().padLeft(2, '0');
  return '${two(date.day)}/${two(date.month)}/${date.year} '
      '${two(date.hour)}:${two(date.minute)}';
}

String _escapeCsv(String value) {
  final needsQuotes = value.contains(';') ||
      value.contains('"') ||
      value.contains('\n') ||
      value.contains('\r');
  final escaped = value.replaceAll('"', '""');
  return needsQuotes ? '"$escaped"' : escaped;
}
