import 'package:chronoapp/core/database/powersync_schema.dart';
import 'package:chronoapp/features/school_assessments/data/school_assessment_id_generator.dart';
import 'package:chronoapp/features/school_assessments/domain/models/school_assessment.dart';
import 'package:chronoapp/features/school_assessments/domain/models/school_assessment_kind.dart';
import 'package:chronoapp/features/school_assessments/domain/models/school_assessment_schedule_source.dart';
import 'package:powersync/powersync.dart';

class SchoolAssessmentRepository {
  SchoolAssessmentRepository(
    this._db, {
    required String? Function() writableProfileId,
  }) : _writableProfileId = writableProfileId;

  final PowerSyncDatabase _db;
  final String? Function() _writableProfileId;

  void _requireOwner(String profileId) {
    validateOwner(
      profileId: profileId,
      writableProfileId: _writableProfileId(),
    );
  }

  static void validateOwner({
    required String profileId,
    required String? writableProfileId,
  }) {
    if (profileId.isEmpty || profileId != writableProfileId) {
      throw StateError(
        'Prüfungen können nur im eigenen Profil geändert werden.',
      );
    }
  }

  static void validateSchedule({
    required String subjectId,
    required DateTime startTime,
    required DateTime endTime,
  }) {
    if (subjectId.trim().isEmpty || !endTime.isAfter(startTime)) {
      throw ArgumentError(
        'Fach und ein gültiger Prüfungszeitraum sind erforderlich.',
      );
    }
  }

  Stream<List<SchoolAssessment>> watchAssessments(String profileId) {
    return _db
        .watch(
          '''
          SELECT *
          FROM $kSchoolAssessmentsTable
          WHERE profile_id = ?
          ORDER BY scheduled_at ASC, created_at DESC
          ''',
          parameters: [profileId],
          triggerOnTables: const {kSchoolAssessmentsTable},
        )
        .map(_mapAssessments);
  }

  Future<void> insertAssessment({
    required String profileId,
    required SchoolAssessmentKind kind,
    required String subjectId,
    required DateTime scheduledAt,
    required SchoolAssessmentScheduleSource scheduleSource,
    DateTime? endedAt,
  }) async {
    _requireOwner(profileId);
    final endTime = endedAt ?? scheduledAt.add(const Duration(minutes: 45));
    validateSchedule(
      subjectId: subjectId,
      startTime: scheduledAt,
      endTime: endTime,
    );
    final id = generateSchoolAssessmentId();
    final now = DateTime.now().toUtc().toIso8601String();

    await _db.writeTransaction((tx) async {
      await tx.execute(
        '''
        INSERT INTO $kSchoolAssessmentsTable
          (id, profile_id, kind, subject_id, scheduled_at, ended_at, schedule_source,
           created_at, updated_at)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
        ''',
        [
          id,
          profileId,
          schoolAssessmentKindToJson(kind),
          subjectId,
          scheduledAt.toUtc().toIso8601String(),
          endTime.toUtc().toIso8601String(),
          schoolAssessmentScheduleSourceToJson(scheduleSource),
          now,
          now,
        ],
      );
    });
  }

  Future<void> updateAssessment(SchoolAssessment assessment) async {
    _requireOwner(assessment.profileId);
    validateSchedule(
      subjectId: assessment.subjectId,
      startTime: assessment.startTime,
      endTime: assessment.endTime,
    );
    await _db.execute(
      'UPDATE $kSchoolAssessmentsTable SET kind = ?, subject_id = ?, '
      'scheduled_at = ?, ended_at = ?, schedule_source = ?, updated_at = ? '
      'WHERE id = ? AND profile_id = ?',
      [
        schoolAssessmentKindToJson(assessment.kind),
        assessment.subjectId.trim(),
        assessment.startTime.toUtc().toIso8601String(),
        assessment.endTime.toUtc().toIso8601String(),
        schoolAssessmentScheduleSourceToJson(assessment.scheduleSource),
        DateTime.now().toUtc().toIso8601String(),
        assessment.id,
        assessment.profileId,
      ],
    );
  }

  Future<void> deleteAssessment({
    required String profileId,
    required String id,
  }) async {
    _requireOwner(profileId);
    await _db.execute(
      'DELETE FROM $kSchoolAssessmentsTable WHERE id = ? AND profile_id = ?',
      [id, profileId],
    );
  }

  List<SchoolAssessment> _mapAssessments(List<Map<String, Object?>> rows) {
    return rows
        .map((row) => SchoolAssessment.fromRow(Map<String, dynamic>.from(row)))
        .toList(growable: false);
  }
}
