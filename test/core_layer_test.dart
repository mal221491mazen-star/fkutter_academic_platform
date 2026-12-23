import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_academic_platform/core/catalog/catalog_model.dart';
import 'package:flutter_academic_platform/core/config/academic_functions_client.dart';
import 'package:flutter_academic_platform/core/model/academic_enums.dart';
import 'package:flutter_academic_platform/core/model/academic_post.dart';
import 'package:flutter_academic_platform/core/model/notification_and_audit_models.dart';
import 'package:flutter_academic_platform/core/model/user_profile.dart';
import 'package:flutter_academic_platform/core/notifications/fcm_payload_helper.dart';
import 'package:flutter_academic_platform/core/spreadsheet/academic_lookup_helper.dart';
import 'package:flutter_academic_platform/core/spreadsheet/import_security_hasher.dart';
import 'package:flutter_academic_platform/core/spreadsheet/spreadsheet_parser.dart';
import 'package:flutter_academic_platform/core/storage/offline_cache_registry.dart';
import 'package:flutter_academic_platform/core/storage/storage_path_resolver.dart';
import 'package:flutter_academic_platform/core/ui/arabic_date_time_formatter.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AcademicEnums', () {
    test('fromRaw handles valid, lowercase, and unknown values', () {
      expect(UserRole.fromRaw('DEAN'), UserRole.dean);
      expect(UserRole.fromRaw('department_head'), UserRole.departmentHead);
      expect(UserRole.fromRaw('INVALID'), UserRole.student);
      expect(AcademicYear.fromRaw('YEAR_3'), AcademicYear.year3);
      expect(AcademicYear.fromRaw(null), AcademicYear.all);
      expect(PostCategory.fromRaw('TASK'), PostCategory.task);
    });
  });

  group('UserProfile RBAC & audience keys', () {
    test('generates UNIVERSITY plus 8 exact student audience keys', () {
      const student = UserProfile(
        uid: 'u1',
        displayName: 'طالب',
        studentNumber: '2024001',
        role: UserRole.student,
        verificationStatus: VerificationStatus.approved,
        collegeId: 'col_eng',
        departmentId: 'dept_cs',
        majorId: 'major_ai',
        groupId: 'grp_cs_a',
        academicYear: AcademicYear.year3,
        rosterBound: true,
      );

      final keys = student.studentAudienceKeys();
      expect(keys.length, 9);
      expect(
        keys,
        containsAll([
          'UNIVERSITY',
          'dept:dept_cs',
          'dept:dept_cs|year:YEAR_3',
          'dept:dept_cs|major:major_ai',
          'dept:dept_cs|major:major_ai|year:YEAR_3',
          'dept:dept_cs|group:grp_cs_a',
          'dept:dept_cs|group:grp_cs_a|year:YEAR_3',
          'dept:dept_cs|major:major_ai|group:grp_cs_a',
          'dept:dept_cs|major:major_ai|group:grp_cs_a|year:YEAR_3',
        ]),
      );
      expect(student.isIdentityLockedForStudentEdit(), isTrue);
    });

    test('dean delegation honors expiry timestamp', () {
      const now = 1000000;
      const deanActive = UserProfile(
        uid: 'd1',
        displayName: 'عميد',
        studentNumber: '',
        role: UserRole.dean,
        verificationStatus: VerificationStatus.approved,
        collegeId: 'col_eng',
        departmentId: 'dept_cs',
        majorId: '',
        academicYear: AcademicYear.all,
        assignedDepartmentIds: ['dept_cs', 'dept_is'],
        canManageDepartmentHeads: true,
        canApproveStudents: true,
        canManageContentAndSchedules: false,
        delegationExpiresAtMillis: now + 5000,
      );
      expect(deanActive.canViewDepartment('dept_is'), isTrue);
      expect(deanActive.canViewDepartment('dept_ba'), isFalse);
      expect(deanActive.canManageDepartmentHeadsIn('dept_cs', now), isTrue);
      expect(deanActive.canApproveStudentsIn('dept_is', now), isTrue);
      expect(deanActive.canManageDepartmentContentIn('dept_cs', now), isFalse);

      // After expiry
      expect(
        deanActive.canManageDepartmentHeadsIn('dept_cs', now + 6000),
        isFalse,
      );
      expect(deanActive.hasExpiredDelegation(now + 6000), isTrue);
    });

    test('faculty member can only manage assigned courses in assigned depts', () {
      const faculty = UserProfile(
        uid: 'f1',
        displayName: 'أستاذ',
        studentNumber: '',
        role: UserRole.facultyMember,
        verificationStatus: VerificationStatus.approved,
        collegeId: 'col_eng',
        departmentId: 'dept_cs',
        majorId: '',
        academicYear: AcademicYear.all,
        assignedDepartmentIds: ['dept_cs'],
        assignedCourseCodes: ['CS101', 'CS202'],
      );
      expect(faculty.canManageCourse('dept_cs', 'cs101'), isTrue);
      expect(faculty.canManageCourse('dept_cs', 'CS999'), isFalse);
      expect(faculty.canManageCourse('dept_is', 'CS101'), isFalse);
    });
  });

  group('AcademicPost.buildAudienceKey', () {
    test('builds keys matching firestore.rules expectations', () {
      expect(
        AcademicPost.buildAudienceKey(
          departmentId: 'dept_cs',
          majorId: '',
          academicYear: AcademicYear.all,
          scope: AcademicPostScope.university,
        ),
        'UNIVERSITY',
      );
      expect(
        AcademicPost.buildAudienceKey(
          departmentId: 'dept_cs',
          majorId: 'major_ai',
          groupId: 'grp_cs_a',
          academicYear: AcademicYear.year2,
        ),
        'dept:dept_cs|major:major_ai|group:grp_cs_a|year:YEAR_2',
      );
    });
  });

  group('ImportSecurityHasher', () {
    test('normalizes Arabic-Indic and Persian digits', () {
      expect(ImportSecurityHasher.normalizeDigits('٢٠٢٤٠١٥'), '2024015');
      expect(ImportSecurityHasher.normalizeDigits('۲۰۲۴۰۱۵'), '2024015');
    });

    test('buildActivationTicketKey matches STUDENT_NUMBER:CODE SHA-256 contract', () {
      final a = ImportSecurityHasher.buildActivationTicketKey('٢٠٢٤abc', ' 9988 ');
      final b = ImportSecurityHasher.sha256Hex('2024ABC:9988');
      expect(a, b);
      expect(a.length, 64);
    });
  });

  group('FunctionsFallbackPolicy', () {
    test('distinguishes undeployed functions from real domain NOT_FOUND', () {
      expect(
        FunctionsFallbackPolicy.isFunctionUnavailable('UNIMPLEMENTED', ''),
        isTrue,
      );
      expect(
        FunctionsFallbackPolicy.isFunctionUnavailable(
          'NOT_FOUND',
          'Function not found',
        ),
        isTrue,
      );
      expect(
        FunctionsFallbackPolicy.isFunctionUnavailable(
          'NOT_FOUND',
          'Student number not found in approved roster.',
        ),
        isFalse,
      );
      expect(
        FunctionsFallbackPolicy.isFunctionUnavailable(
          'PERMISSION_DENIED',
          'denied',
        ),
        isFalse,
      );
    });
  });

  group('SpreadsheetParser', () {
    test('parses UTF-8 BOM CSV with quoted Arabic fields', () {
      const csv = '\uFEFFالرقم الجامعي,الاسم الكامل,السنة\r\n'
          '2024001,"أحمد, علي",السنة الأولى\r\n'
          '2024002,سارة محمد,السنة الثانية\r\n';
      final parsed = SpreadsheetParser.parse(
        'students.csv',
        Uint8List.fromList(utf8.encode(csv)),
      );
      expect(parsed.formatLabel, 'CSV');
      expect(parsed.headers, ['الرقم الجامعي', 'الاسم الكامل', 'السنة']);
      expect(parsed.rows.length, 2);
      expect(parsed.rows.first.cells[1], 'أحمد, علي');
    });

    test('parses minimal XLSX archive with sharedStrings', () {
      final archive = Archive()
        ..addFile(
          ArchiveFile.string(
            'xl/workbook.xml',
            '<workbook><sheets><sheet name="الطلاب" r:id="rId1"/></sheets></workbook>',
          ),
        )
        ..addFile(
          ArchiveFile.string(
            'xl/_rels/workbook.xml.rels',
            '<Relationships><Relationship Id="rId1" Target="worksheets/sheet1.xml"/></Relationships>',
          ),
        )
        ..addFile(
          ArchiveFile.string(
            'xl/sharedStrings.xml',
            '<sst><si><t>الرقم</t></si><si><t>الاسم</t></si><si><t>خالد</t></si></sst>',
          ),
        )
        ..addFile(
          ArchiveFile.string(
            'xl/worksheets/sheet1.xml',
            '<worksheet><sheetData>'
                '<row r="1"><c r="A1" t="s"><v>0</v></c><c r="B1" t="s"><v>1</v></c></row>'
                '<row r="2"><c r="A2"><v>2024100</v></c><c r="B2" t="s"><v>2</v></c></row>'
                '</sheetData></worksheet>',
          ),
        );
      final bytes = Uint8List.fromList(ZipEncoder().encode(archive));
      final parsed = SpreadsheetParser.parse('roster.xlsx', bytes);
      expect(parsed.formatLabel, 'XLSX');
      expect(parsed.sheetName, 'الطلاب');
      expect(parsed.headers, ['الرقم', 'الاسم']);
      expect(parsed.rows.single.cells, ['2024100', 'خالد']);
    });

    test('rejects legacy .xls, OLE header, empty bytes, and DOCTYPE XML', () {
      expect(
        () => SpreadsheetParser.parse('old.xls', Uint8List.fromList([1, 2, 3])),
        throwsArgumentError,
      );
      expect(
        () => SpreadsheetParser.parse(
          'fake.xlsx',
          Uint8List.fromList([0xD0, 0xCF, 0x11, 0xE0, 0, 0, 0, 0]),
        ),
        throwsArgumentError,
      );
      expect(
        () => SpreadsheetParser.parse('empty.csv', Uint8List(0)),
        throwsArgumentError,
      );

      final xxeArchive = Archive()
        ..addFile(
          ArchiveFile.string(
            'xl/worksheets/sheet1.xml',
            '<!DOCTYPE foo [<!ENTITY xxe "boom">]><worksheet/>',
          ),
        );
      final xxeBytes = Uint8List.fromList(ZipEncoder().encode(xxeArchive));
      expect(
        () => SpreadsheetParser.parse('xxe.xlsx', xxeBytes),
        throwsArgumentError,
      );
    });
  });

  group('AcademicLookupHelper', () {
    test('resolves department, major, group, and Arabic year aliases', () {
      final dept = AcademicLookupHelper.resolveDepartment(
        'CS',
        DefaultAcademicCatalog.departments,
      );
      expect(dept?.id, 'dept_cs');

      final major = AcademicLookupHelper.resolveMajor(
        'الذكاء الاصطناعي وعلوم البيانات',
        'dept_cs',
        DefaultAcademicCatalog.majors,
      );
      expect(major?.id, 'major_ai');

      final group = AcademicLookupHelper.resolveStudyGroup(
        'مجموعة A',
        'dept_cs',
        'major_ai',
        DefaultAcademicCatalog.studyGroups,
      );
      expect(group?.id, 'grp_cs_a');

      expect(
        AcademicLookupHelper.parseAcademicYear('السنة الثالثة'),
        AcademicYear.year3,
      );
      expect(AcademicLookupHelper.parseAcademicYear('٢'), AcademicYear.year2);
    });
  });

  group('StoragePathResolver & OfflineCacheRegistry', () {
    test('sanitizes filenames and produces rules-compliant paths', () {
      final regName = StoragePathResolver.sanitizePdfFileName(
        'لائحة الاختبارات 2026.pdf',
        'ab12cd34',
      );
      expect(regName, endsWith('_ab12cd34.pdf'));
      expect(
        StoragePathResolver.regulationStoragePath(
          scope: RegulationScope.department,
          departmentId: 'dept_cs',
          regulationId: 'reg_1',
          sanitizedFileName: regName,
        ),
        'regulations/departments/dept_cs/reg_1/$regName',
      );
      expect(
        StoragePathResolver.isFirebaseStorageUrl(
          'https://firebasestorage.googleapis.com/v0/b/x/o/y',
        ),
        isTrue,
      );

      final dir = Directory('${Directory.systemTemp.path}/cache_test_unused');
      final file = OfflineCacheRegistry.regulationCacheFile(
        cacheRootDir: dir,
        regulationId: 'reg1',
        fileName: 'doc',
        documentCode: 'CS-01',
      );
      expect(file.path, endsWith('reg1_doc.pdf'));
    });
  });

  group('FcmPayloadHelper & TaskReminderSnapshotCodec', () {
    test('builds and parses FCM task payload round-trip', () {
      const notif = TargetedNotification(
        id: 'n1',
        postId: 't1',
        title: 'واجب 1',
        body: 'موعد التسليم قريب',
        category: PostCategory.task,
        departmentId: 'dept_cs',
        audienceKey: 'dept:dept_cs',
        createdByUid: 'u_admin',
        createdAtMillis: 123456,
      );
      final data = FcmPayloadHelper.buildFcmDataPayload(notif);
      expect(data[FcmPayloadHelper.extraOpenTab], FcmPayloadHelper.tabTasks);
      expect(data[FcmPayloadHelper.extraTaskId], 't1');

      final parsed = FcmPayloadHelper.parseNotificationData(data);
      expect(parsed?.id, 'n1');
      expect(parsed?.postId, 't1');
      expect(parsed?.category, PostCategory.task);
    });

    test('encodes, decodes, escapes, and prunes task reminders', () {
      const now = 1000;
      final items = [
        const TaskReminderItem(
          id: 't1',
          title: r'Task \ with special',
          courseName: 'CS101',
          dueAtMillis: now + 50000,
          active: true,
          completed: false,
        ),
        const TaskReminderItem(
          id: 't_done',
          title: 'Done',
          courseName: 'CS101',
          dueAtMillis: now + 60000,
          active: true,
          completed: true,
        ),
        const TaskReminderItem(
          id: 't_past',
          title: 'Past',
          courseName: 'CS101',
          dueAtMillis: now - 10,
          active: true,
          completed: false,
        ),
      ];
      final encoded = TaskReminderSnapshotCodec.encode(items, now);
      final decoded = TaskReminderSnapshotCodec.decode(encoded, now);
      expect(decoded.length, 1);
      expect(decoded.single.id, 't1');
      expect(decoded.single.title, r'Task \ with special');
    });
  });

  group('ArabicDateTimeFormatter', () {
    test('formats relative due labels deterministically', () {
      const now = 100000000;
      expect(
        ArabicDateTimeFormatter.formatRelativeDue(now - 1000, nowMillis: now),
        'متأخر',
      );
      expect(
        ArabicDateTimeFormatter.formatRelativeDue(
          now + 2 * 3600000,
          nowMillis: now,
        ),
        'اليوم',
      );
      expect(
        ArabicDateTimeFormatter.formatRelativeDue(
          now + 30 * 3600000,
          nowMillis: now,
        ),
        'غدًا',
      );
      expect(
        ArabicDateTimeFormatter.formatRelativeDue(
          now + 72 * 3600000,
          nowMillis: now,
        ),
        'متبقي 3 أيام',
      );
    });
  });
}
