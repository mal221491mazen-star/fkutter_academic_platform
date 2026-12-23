import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../../core/model/academic_catalog_models.dart';
import '../../../core/model/academic_enums.dart';
import '../../../core/model/academic_post.dart';
import '../../../core/model/user_profile.dart';
import '../../../core/storage/attachment_file_manager.dart';
import '../../../core/ui/academic_dropdown_field.dart';
import '../../../core/ui/arabic_date_time_formatter.dart';
import '../../../core/ui/design_components.dart';
import '../../../core/ui/offline_available_badge.dart';

/// Post detail screen with attachment download/open, pin toggle, status actions, and edit trigger.
class PostDetailScreen extends StatefulWidget {
  const PostDetailScreen({
    super.key,
    required this.post,
    required this.profile,
    required this.departments,
    required this.majors,
    required this.onBack,
    required this.onFeedback,
    this.onEdit,
    this.onTogglePin,
    this.onChangeStatus,
  });

  final AcademicPost post;
  final UserProfile profile;
  final List<Department> departments;
  final List<Major> majors;
  final VoidCallback onBack;
  final ValueChanged<String> onFeedback;
  final VoidCallback? onEdit;
  final ValueChanged<bool>? onTogglePin;
  final void Function(PostStatus status, bool notify)? onChangeStatus;

  @override
  State<PostDetailScreen> createState() => _PostDetailScreenState();
}

class _PostDetailScreenState extends State<PostDetailScreen> {
  final Set<String> _downloadingRefs = {};

  bool get _canManage {
    final p = widget.profile;
    final post = widget.post;
    if (post.scope == AcademicPostScope.university) return p.isSystemAdmin;
    return p.canManageDepartmentContentIn(post.departmentId) ||
        (p.isFacultyMember &&
            p.canManageCourse(post.departmentId, post.courseCode));
  }

  Future<void> _openAttachment(PostAttachment att) async {
    setState(() => _downloadingRefs.add(att.urlOrReference));
    try {
      final File file =
          await AttachmentFileManager.ensureLocalAttachmentFile(att);
      final err =
          await AttachmentFileManager.openFile(file, mimeType: att.mimeType);
      if (err != null) widget.onFeedback(err);
    } catch (e) {
      widget.onFeedback('تعذر فتح المرفق: $e');
    } finally {
      if (mounted) setState(() => _downloadingRefs.remove(att.urlOrReference));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final post = widget.post;
    final deptName = widget.departments
            .where((d) => d.id == post.departmentId)
            .map((d) => d.nameAr)
            .firstOrNull ??
        (post.scope == AcademicPostScope.university ? 'على مستوى الجامعة' : 'القسم');
    final majorName = widget.majors
        .where((m) => m.id == post.majorId)
        .map((m) => m.nameAr)
        .firstOrNull;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: widget.onBack,
        ),
        title: const Text('تفاصيل المنشور'),
        actions: [
          if (_canManage &&
              post.category == PostCategory.announcement &&
              widget.onTogglePin != null)
            IconButton(
              tooltip: post.pinned ? 'إلغاء التثبيت' : 'تثبيت',
              onPressed: () => widget.onTogglePin!(!post.pinned),
              icon: Icon(
                post.pinned
                    ? Icons.push_pin_rounded
                    : Icons.push_pin_outlined,
              ),
            ),
          if (_canManage && widget.onEdit != null)
            IconButton(
              tooltip: 'تعديل',
              onPressed: widget.onEdit,
              icon: const Icon(Icons.edit_rounded),
            ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 740),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  CategoryBadge(category: post.category),
                  if (post.category == PostCategory.announcement)
                    AnnouncementTypeBadge(type: post.announcementType),
                  if (post.pinned) const PinnedAnnouncementBadge(),
                  PostStatusChip(status: post.status),
                ],
              ),
              const SizedBox(height: 12),
              Text(post.title, style: theme.textTheme.headlineSmall),
              const SizedBox(height: 8),
              Text(
                '$deptName${majorName != null ? " • $majorName" : ""}${post.academicYear != AcademicYear.all ? " • ${post.academicYear.arabicLabel}" : ""}',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: scheme.primary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'بواسطة ${post.createdByName} • ${ArabicDateTimeFormatter.formatDateTime(post.publishedAtMillis ?? post.updatedAtMillis)}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Text(
                    post.content,
                    style: theme.textTheme.bodyLarge,
                  ),
                ),
              ),
              if (post.attachments.isNotEmpty) ...[
                const SizedBox(height: 18),
                Text(
                  'المرفقات (${post.attachments.length})',
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                for (final att in post.attachments) ...[
                  Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      leading: const Icon(Icons.attach_file_rounded),
                      title: Text(att.fileName),
                      subtitle: Row(
                        children: [
                          Text(att.formattedSize),
                          if (!att.urlOrReference.startsWith('http')) ...[
                            const SizedBox(width: 8),
                            const OfflineAvailableBadge(),
                          ],
                        ],
                      ),
                      trailing: _downloadingRefs.contains(att.urlOrReference)
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.open_in_new_rounded),
                      onTap: () => _openAttachment(att),
                    ),
                  ),
                ],
              ],
              if (_canManage && widget.onChangeStatus != null) ...[
                const SizedBox(height: 20),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (post.status != PostStatus.published)
                      ElevatedButton.icon(
                        onPressed: () =>
                            widget.onChangeStatus!(PostStatus.published, true),
                        icon: const Icon(Icons.publish_rounded),
                        label: const Text('نشر وإشعار'),
                      ),
                    if (post.status == PostStatus.published)
                      OutlinedButton.icon(
                        onPressed: () =>
                            widget.onChangeStatus!(PostStatus.archived, false),
                        icon: const Icon(Icons.archive_rounded),
                        label: const Text('أرشفة'),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Announcement composer / editor mirroring Kotlin `AnnouncementBoardComposer.kt`.
class AnnouncementComposerScreen extends StatefulWidget {
  const AnnouncementComposerScreen({
    super.key,
    this.existingPost,
    required this.profile,
    required this.departments,
    required this.majors,
    required this.studyGroups,
    required this.defaultDepartmentId,
    required this.isBusy,
    required this.uploadProgress,
    required this.onBack,
    required this.onSave,
    required this.onFeedback,
  });

  final AcademicPost? existingPost;
  final UserProfile profile;
  final List<Department> departments;
  final List<Major> majors;
  final List<StudyGroup> studyGroups;
  final String defaultDepartmentId;
  final bool isBusy;
  final UploadProgressState uploadProgress;
  final VoidCallback onBack;
  final void Function({
    AcademicPost? existingPost,
    required String title,
    required String content,
    required AnnouncementType announcementType,
    required bool pinned,
    required PostStatus status,
    required String collegeId,
    required String departmentId,
    required String majorId,
    required String groupId,
    required AcademicYear academicYear,
    required List<PostAttachment> attachments,
    required bool notifyAudience,
    required AcademicPostScope scope,
    required String courseCode,
    required bool isSharedCourse,
  }) onSave;
  final ValueChanged<String> onFeedback;

  @override
  State<AnnouncementComposerScreen> createState() =>
      _AnnouncementComposerScreenState();
}

class _AnnouncementComposerScreenState
    extends State<AnnouncementComposerScreen> {
  late final TextEditingController _titleCtrl;
  late final TextEditingController _contentCtrl;
  late final TextEditingController _courseCodeCtrl;
  late AnnouncementType _type;
  late bool _pinned;
  late bool _notifyAudience;
  late bool _isSharedCourse;
  late AcademicPostScope _scope;
  late String _deptId;
  late String _majorId;
  late String _groupId;
  late AcademicYear _year;
  late List<PostAttachment> _attachments;

  @override
  void initState() {
    super.initState();
    final e = widget.existingPost;
    _titleCtrl = TextEditingController(text: e?.title ?? '');
    _contentCtrl = TextEditingController(text: e?.content ?? '');
    _courseCodeCtrl = TextEditingController(
      text: e?.courseCode ??
          (widget.profile.isFacultyMember &&
                  widget.profile.assignedCourseCodes.isNotEmpty
              ? widget.profile.assignedCourseCodes.first
              : ''),
    );
    _type = e?.announcementType ?? AnnouncementType.generalNews;
    _pinned = e?.pinned ?? false;
    _notifyAudience = e?.notifyAudience ?? true;
    _isSharedCourse = e?.isSharedCourse ?? false;
    _scope = e?.scope ?? AcademicPostScope.department;
    _deptId = (e?.departmentId.trim().isNotEmpty ?? false)
        ? e!.departmentId
        : (widget.defaultDepartmentId.trim().isNotEmpty
            ? widget.defaultDepartmentId
            : (widget.departments.isNotEmpty ? widget.departments.first.id : ''));
    _majorId = e?.majorId ?? '';
    _groupId = e?.groupId ?? '';
    _year = e?.academicYear ?? AcademicYear.all;
    _attachments = List<PostAttachment>.from(e?.attachments ?? const []);
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _contentCtrl.dispose();
    _courseCodeCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickAttachment() async {
    if (_attachments.length >= AcademicPost.maxAttachments) {
      widget.onFeedback(
        'تم الوصول إلى الحد الأقصى للمرفقات (${AcademicPost.maxAttachments}).',
      );
      return;
    }
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const [
        'pdf',
        'png',
        'jpg',
        'jpeg',
        'webp',
        'doc',
        'docx',
        'xls',
        'xlsx',
        'txt',
      ],
    );
    if (files.isEmpty) return;
    final picked = files.first;
    final path = picked.path;
    if (path == null) return;
    final size = await File(path).length();
    if (size > AcademicPost.maxAttachmentSizeBytes) {
      widget.onFeedback('حجم الملف يتجاوز 10 ميجابايت المسموح بها.');
      return;
    }
    final mime = _mimeFromName(picked.name);
    setState(() {
      _attachments.add(
        PostAttachment(
          fileName: picked.name,
          mimeType: mime,
          sizeBytes: size,
          urlOrReference: path,
        ),
      );
    });
  }

  String _mimeFromName(String name) {
    final ext = name.split('.').last.toLowerCase();
    return switch (ext) {
      'pdf' => 'application/pdf',
      'png' => 'image/png',
      'jpg' || 'jpeg' => 'image/jpeg',
      'webp' => 'image/webp',
      'doc' => 'application/msword',
      'docx' =>
        'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
      'xls' => 'application/vnd.ms-excel',
      'xlsx' =>
        'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      'txt' => 'text/plain',
      _ => 'application/octet-stream',
    };
  }

  void _submit(PostStatus status) {
    final dept =
        widget.departments.where((d) => d.id == _deptId).firstOrNull;
    widget.onSave(
      existingPost: widget.existingPost,
      title: _titleCtrl.text,
      content: _contentCtrl.text,
      announcementType: _type,
      pinned: _pinned,
      status: status,
      collegeId: dept?.collegeId ?? widget.profile.collegeId,
      departmentId: _deptId,
      majorId: _majorId,
      groupId: _groupId,
      academicYear: _year,
      attachments: _attachments,
      notifyAudience: _notifyAudience,
      scope: _scope,
      courseCode: _courseCodeCtrl.text,
      isSharedCourse: _isSharedCourse,
    );
  }

  @override
  Widget build(BuildContext context) {
    final filteredMajors =
        widget.majors.where((m) => m.departmentId == _deptId).toList();
    final filteredGroups = widget.studyGroups
        .where(
          (g) =>
              g.departmentId == _deptId &&
              (g.majorId.trim().isEmpty || _majorId.isEmpty || g.majorId == _majorId),
        )
        .toList();

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: widget.uploadProgress.isUploading ? null : widget.onBack,
        ),
        title: Text(
          widget.existingPost == null ? 'إنشاء إعلان جديد' : 'تعديل الإعلان',
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (widget.uploadProgress.isUploading) ...[
                UploadProgressCard(
                  progress: widget.uploadProgress.progress,
                  statusLabel: widget.uploadProgress.statusLabel,
                  completedFiles: widget.uploadProgress.completedFiles,
                  totalFiles: widget.uploadProgress.totalFiles,
                ),
                const SizedBox(height: 14),
              ],
              TextField(
                key: const Key('composer_title_input'),
                controller: _titleCtrl,
                decoration: const InputDecoration(labelText: 'عنوان الإعلان'),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('composer_content_input'),
                controller: _contentCtrl,
                minLines: 4,
                maxLines: 8,
                decoration: const InputDecoration(labelText: 'محتوى الإعلان'),
              ),
              const SizedBox(height: 12),
              AcademicDropdownField(
                label: 'نوع الإعلان',
                selectedValue: _type.wireName,
                options: AnnouncementType.values
                    .map((t) => (id: t.wireName, title: t.arabicLabel))
                    .toList(),
                onOptionSelected: (raw) =>
                    setState(() => _type = AnnouncementType.fromRaw(raw)),
              ),
              if (widget.profile.isSystemAdmin) ...[
                const SizedBox(height: 12),
                AcademicDropdownField(
                  label: 'نطاق النشر',
                  selectedValue: _scope.wireName,
                  options: AcademicPostScope.values
                      .map((s) => (id: s.wireName, title: s.arabicLabel))
                      .toList(),
                  onOptionSelected: (raw) =>
                      setState(() => _scope = AcademicPostScope.fromRaw(raw)),
                ),
              ],
              if (_scope == AcademicPostScope.department) ...[
                const SizedBox(height: 12),
                AcademicDropdownField(
                  label: 'القسم',
                  selectedValue: _deptId,
                  options: widget.departments
                      .where(
                        (d) =>
                            widget.profile.isSystemAdmin ||
                            widget.profile.assignedDepartmentIds.contains(d.id),
                      )
                      .map((d) => (id: d.id, title: d.nameAr))
                      .toList(),
                  onOptionSelected: (id) => setState(() {
                    _deptId = id;
                    _majorId = '';
                    _groupId = '';
                  }),
                ),
                const SizedBox(height: 12),
                AcademicDropdownField(
                  label: 'التخصص (اختياري)',
                  selectedValue: _majorId,
                  options: [
                    (id: '', title: 'جميع تخصصات القسم'),
                    ...filteredMajors.map((m) => (id: m.id, title: m.nameAr)),
                  ],
                  onOptionSelected: (id) => setState(() {
                    _majorId = id;
                    _groupId = '';
                  }),
                ),
                if (filteredGroups.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  AcademicDropdownField(
                    label: 'المجموعة الدراسية (اختياري)',
                    selectedValue: _groupId,
                    options: [
                      (id: '', title: 'جميع المجموعات'),
                      ...filteredGroups.map((g) => (id: g.id, title: g.nameAr)),
                    ],
                    onOptionSelected: (id) => setState(() => _groupId = id),
                  ),
                ],
                const SizedBox(height: 12),
                AcademicDropdownField(
                  label: 'السنة الدراسية',
                  selectedValue: _year.wireName,
                  options: AcademicYear.values
                      .map((y) => (id: y.wireName, title: y.arabicLabel))
                      .toList(),
                  onOptionSelected: (raw) =>
                      setState(() => _year = AcademicYear.fromRaw(raw)),
                ),
                if (widget.profile.isFacultyMember) ...[
                  const SizedBox(height: 12),
                  TextField(
                    controller: _courseCodeCtrl,
                    decoration:
                        const InputDecoration(labelText: 'رمز المقرر'),
                  ),
                ],
                SwitchListTile(
                  title: const Text('مقرر مشترك لكل مجموعات القسم'),
                  value: _isSharedCourse,
                  onChanged: (v) => setState(() => _isSharedCourse = v),
                ),
              ],
              SwitchListTile(
                title: const Text('تثبيت الإعلان أعلى اللوحة'),
                value: _pinned,
                onChanged: (v) => setState(() => _pinned = v),
              ),
              SwitchListTile(
                title: const Text('إرسال إشعار للجمهور المستهدف عند النشر'),
                value: _notifyAudience,
                onChanged: (v) => setState(() => _notifyAudience = v),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: widget.isBusy ? null : _pickAttachment,
                icon: const Icon(Icons.attach_file_rounded),
                label: Text('إرفاق ملف من الجهاز (${_attachments.length}/5)'),
              ),
              for (var i = 0; i < _attachments.length; i++)
                ListTile(
                  dense: true,
                  leading: const Icon(Icons.insert_drive_file_rounded),
                  title: Text(_attachments[i].fileName),
                  subtitle: Text(_attachments[i].formattedSize),
                  trailing: IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => setState(() => _attachments.removeAt(i)),
                  ),
                ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: widget.isBusy
                          ? null
                          : () => _submit(PostStatus.draft),
                      child: const Text('حفظ كمسودة'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton.icon(
                      key: const Key('publish_announcement_button'),
                      onPressed: widget.isBusy
                          ? null
                          : () => _submit(PostStatus.published),
                      icon: widget.isBusy
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2,
                              ),
                            )
                          : const Icon(Icons.publish_rounded),
                      label: const Text('نشر الإعلان'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
