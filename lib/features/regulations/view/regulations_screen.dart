import 'package:flutter/material.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';

import '../../../core/model/academic_catalog_models.dart';
import '../../../core/model/academic_enums.dart';
import '../../../core/model/user_profile.dart';
import '../../../core/mvc/ui_state.dart';
import '../../../core/storage/cloud_storage_model.dart';
import '../../../core/storage/offline_cache_registry.dart';
import '../../../core/ui/design_components.dart';
import '../../../core/ui/offline_available_badge.dart';
import '../model/regulation_document.dart';

class RegulationsScreen extends StatefulWidget {
  const RegulationsScreen({
    super.key,
    required this.profile,
    required this.regulationsState,
    required this.departments,
    required this.cloudStorageModel,
    required this.onDeleteRegulation,
    required this.onRecordOpened,
    required this.onFeedback,
  });

  final UserProfile profile;
  final UiState<List<RegulationDocument>> regulationsState;
  final List<Department> departments;
  final CloudStorageModel cloudStorageModel;
  final ValueChanged<RegulationDocument> onDeleteRegulation;
  final void Function(RegulationDocument doc, String actionType) onRecordOpened;
  final ValueChanged<String> onFeedback;

  @override
  State<RegulationsScreen> createState() => _RegulationsScreenState();
}

class _RegulationsScreenState extends State<RegulationsScreen> {
  RegulationScope? _scopeFilter;
  final _searchCtrl = TextEditingController();
  final Set<String> _cachedIds = {};
  final Set<String> _downloadingIds = {};

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _refreshCachedFlags(List<RegulationDocument> regs) async {
    try {
      final cacheDir = await getApplicationCacheDirectory();
      final cached = <String>{};
      for (final reg in regs) {
        if (OfflineCacheRegistry.isRegulationCached(
          cacheRootDir: cacheDir,
          regulationId: reg.id,
          fileName: reg.fileName,
          documentCode: reg.documentCode,
        )) {
          cached.add(reg.id);
        }
      }
      if (mounted) {
        setState(() {
          _cachedIds
            ..clear()
            ..addAll(cached);
        });
      }
    } catch (_) {}
  }

  Future<void> _downloadOrOpen(RegulationDocument reg) async {
    if (reg.pdfUrl.trim().isEmpty) {
      await _showHighlightsDialog(reg);
      return;
    }
    setState(() => _downloadingIds.add(reg.id));
    try {
      final cacheDir = await getApplicationCacheDirectory();
      final target = OfflineCacheRegistry.regulationCacheFile(
        cacheRootDir: cacheDir,
        regulationId: reg.id,
        fileName: reg.fileName,
        documentCode: reg.documentCode,
      );
      if (!OfflineCacheRegistry.isCachedNonEmpty(target)) {
        await widget.cloudStorageModel.downloadStorageFile(
          urlOrReference: reg.pdfUrl,
          destinationFile: target,
        );
      }
      if (mounted) setState(() => _cachedIds.add(reg.id));
      widget.onRecordOpened(reg, 'OPEN_PDF');
      final res = await OpenFilex.open(target.path, type: 'application/pdf');
      if (res.type != ResultType.done) {
        widget.onFeedback('لا يوجد تطبيق مثبت لعرض ملفات PDF.');
      }
    } catch (e) {
      widget.onFeedback('تعذر تنزيل أو فتح ملف PDF: $e');
    } finally {
      if (mounted) setState(() => _downloadingIds.remove(reg.id));
    }
  }

  Future<void> _showHighlightsDialog(RegulationDocument reg) {
    widget.onRecordOpened(reg, 'VIEW_HIGHLIGHTS');
    return showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(reg.title),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('${reg.documentCode} • ${reg.versionLabel}'),
              const SizedBox(height: 8),
              Text(reg.description),
              if (reg.articleHighlights.trim().isNotEmpty) ...[
                const SizedBox(height: 12),
                const Divider(),
                const SizedBox(height: 8),
                Text(reg.articleHighlights),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('إغلاق'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final allRegs =
        widget.regulationsState is UiSuccess<List<RegulationDocument>>
            ? (widget.regulationsState as UiSuccess<List<RegulationDocument>>)
                .data
            : const <RegulationDocument>[];
    final univCount =
        allRegs.where((r) => r.scope == RegulationScope.university).length;
    final deptCount =
        allRegs.where((r) => r.scope == RegulationScope.department).length;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 820),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(22),
                  gradient: LinearGradient(
                    colors: [
                      scheme.primary,
                      scheme.primary.withValues(alpha: 0.84),
                    ],
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'اللوائح والأدلة الأكاديمية',
                            style: theme.textTheme.titleMedium?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            'لوائح الجامعة: $univCount • لوائح القسم: $deptCount',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: Colors.white.withValues(alpha: 0.9),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: scheme.secondary,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '${allRegs.length} PDF',
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
              child: AcademicPillSearchBar(
                controller: _searchCtrl,
                onChanged: (_) => setState(() {}),
                placeholderText: 'ابحث في اللوائح والأدلة...',
              ),
            ),
            SizedBox(
              height: 48,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 6,
                ),
                children: [
                  FilterChip(
                    selected: _scopeFilter == null,
                    label: const Text('الكل'),
                    onSelected: (_) => setState(() => _scopeFilter = null),
                  ),
                  const SizedBox(width: 8),
                  for (final scope in RegulationScope.values) ...[
                    FilterChip(
                      selected: _scopeFilter == scope,
                      label: Text(scope.arabicLabel),
                      onSelected: (_) => setState(
                        () => _scopeFilter = _scopeFilter == scope ? null : scope,
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                ],
              ),
            ),
            Expanded(
              child: switch (widget.regulationsState) {
                UiLoading<List<RegulationDocument>>() => const Center(
                    child: CircularProgressIndicator(),
                  ),
                UiError<List<RegulationDocument>>(:final message) => Center(
                    child: EmptyAcademicState(
                      icon: Icons.gavel_outlined,
                      title: 'تعذر تحميل اللوائح',
                      subtitle: message,
                    ),
                  ),
                UiSuccess<List<RegulationDocument>>(:final data) => () {
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (_cachedIds.isEmpty && data.isNotEmpty) {
                        _refreshCachedFlags(data);
                      }
                    });
                    final q = _searchCtrl.text.trim().toLowerCase();
                    final filtered = data.where((r) {
                      if (_scopeFilter != null && r.scope != _scopeFilter) {
                        return false;
                      }
                      if (q.isEmpty) return true;
                      return r.title.toLowerCase().contains(q) ||
                          r.description.toLowerCase().contains(q) ||
                          r.documentCode.toLowerCase().contains(q);
                    }).toList();
                    if (filtered.isEmpty) {
                      return const Center(
                        child: EmptyAcademicState(
                          icon: Icons.gavel_outlined,
                          title: 'لا توجد لوائح متاحة',
                          subtitle:
                              'ستظهر هنا اللوائح الأكاديمية الرسمية للجامعة والقسم.',
                        ),
                      );
                    }
                    return ListView.separated(
                      padding: const EdgeInsets.all(16),
                      itemCount: filtered.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 12),
                      itemBuilder: (context, idx) {
                        final reg = filtered[idx];
                        final isCached = _cachedIds.contains(reg.id);
                        final isDownloading = _downloadingIds.contains(reg.id);
                        final deptName = widget.departments
                            .where((d) => d.id == reg.departmentId)
                            .map((d) => d.nameAr)
                            .firstOrNull;
                        final canDelete = reg.scope == RegulationScope.university
                            ? widget.profile.isSystemAdmin
                            : widget.profile
                                .canManageDepartmentContentIn(reg.departmentId);

                        return Card(
                          key: Key('regulation_card_${reg.id}'),
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      Icons.picture_as_pdf_rounded,
                                      color: scheme.tertiary,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        reg.title,
                                        style: theme.textTheme.titleMedium
                                            ?.copyWith(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    if (isCached)
                                      const OfflineAvailableBadge(),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  '${reg.scope.arabicLabel}${deptName != null ? " • $deptName" : ""} • ${reg.documentCode} • ${reg.formattedSize}',
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: scheme.primary,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  reg.description,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    ElevatedButton.icon(
                                      onPressed: isDownloading
                                          ? null
                                          : () => _downloadOrOpen(reg),
                                      icon: isDownloading
                                          ? const SizedBox(
                                              width: 16,
                                              height: 16,
                                              child: CircularProgressIndicator(
                                                color: Colors.white,
                                                strokeWidth: 2,
                                              ),
                                            )
                                          : Icon(
                                              reg.pdfUrl.trim().isEmpty
                                                  ? Icons.article_outlined
                                                  : (isCached
                                                      ? Icons.open_in_new_rounded
                                                      : Icons.download_rounded),
                                              size: 18,
                                            ),
                                      label: Text(
                                        isDownloading
                                            ? 'جارٍ التنزيل'
                                            : (reg.pdfUrl.trim().isEmpty
                                                ? 'عرض البنود'
                                                : (isCached
                                                    ? 'عرض PDF'
                                                    : 'تنزيل')),
                                      ),
                                    ),
                                    if (reg.articleHighlights.trim().isNotEmpty &&
                                        reg.pdfUrl.trim().isNotEmpty)
                                      OutlinedButton(
                                        onPressed: () =>
                                            _showHighlightsDialog(reg),
                                        child: const Text('ملخص البنود'),
                                      ),
                                    if (canDelete)
                                      TextButton.icon(
                                        onPressed: () =>
                                            widget.onDeleteRegulation(reg),
                                        icon: const Icon(
                                          Icons.delete_outline_rounded,
                                          size: 18,
                                        ),
                                        label: const Text('حذف'),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    );
                  }(),
              },
            ),
          ],
        ),
      ),
    );
  }
}
