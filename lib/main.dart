import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'core/config/firebase_bootstrap.dart';
import 'core/config/firebase_constants.dart';
import 'core/ui/theme/app_colors.dart';
import 'core/ui/theme/app_theme.dart';

/// Holds the startup Firebase bootstrap result for dependency injection.
final firebaseBootstrapProvider = Provider<FirebaseBootstrapResult>(
  (ref) => const FirebaseBootstrapResult(
    isInitialized: false,
    databaseId: FirebaseConstants.firestoreDatabaseId,
  ),
);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarIconBrightness: Brightness.dark,
    ),
  );
  await initializeDateFormatting('ar');
  final bootstrapResult = await FirebaseBootstrap.initialize();

  runApp(
    ProviderScope(
      overrides: [
        firebaseBootstrapProvider.overrideWithValue(bootstrapResult),
      ],
      child: const AcademicPlatformApp(),
    ),
  );
}

class AcademicPlatformApp extends StatelessWidget {
  const AcademicPlatformApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'منصة القسم',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: const PhaseZeroBootstrapScreen(),
    );
  }
}

/// Temporary Phase 0 verification screen confirming RTL layout, Cairo font,
/// color palette, bundled assets, and Firebase initialization status.
class PhaseZeroBootstrapScreen extends ConsumerWidget {
  const PhaseZeroBootstrapScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bootstrap = ref.watch(firebaseBootstrapProvider);
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 88,
                    height: 88,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.sandstoneSurface,
                      borderRadius: BorderRadius.circular(AppTheme.radiusLarge),
                      border: Border.all(color: AppColors.outlineSandstone),
                    ),
                    child: Image.asset(
                      'assets/images/ic_dept_emblem.png',
                      fit: BoxFit.contain,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'منصة القسم',
                    style: textTheme.headlineMedium?.copyWith(
                      color: AppColors.deepAcademicTeal,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'منصة الخدمات الأكاديمية للقسم',
                    style: textTheme.bodyMedium?.copyWith(
                      color: AppColors.onSandstoneMuted,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'حالة التهيئة (المرحلة 0)',
                            style: textTheme.titleMedium,
                          ),
                          const SizedBox(height: 12),
                          _StatusRow(
                            label: 'الواجهة العربية (RTL) وخط Cairo',
                            value: 'جاهز',
                            isReady: true,
                          ),
                          const SizedBox(height: 10),
                          _StatusRow(
                            label: 'اتصال Firebase وApp Check',
                            value: bootstrap.isInitialized
                                ? 'متصل'
                                : 'بانتظار الإعداد',
                            isReady: bootstrap.isInitialized,
                          ),
                          const SizedBox(height: 10),
                          _StatusRow(
                            label: 'قاعدة Firestore المسماة',
                            value: bootstrap.databaseId,
                            isReady: true,
                            monospaceValue: true,
                          ),
                          if (!bootstrap.isInitialized) ...[
                            const SizedBox(height: 16),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: AppColors.statusPendingBg,
                                borderRadius: BorderRadius.circular(
                                  AppTheme.radiusSmall,
                                ),
                              ),
                              child: Text(
                                'لربط التطبيق بمشروع Firebase (${FirebaseConstants.projectId})، راجع ملف FIREBASE_SETUP.md وأضف google-services.json أو شغّل flutterfire configure.',
                                style: textTheme.bodySmall?.copyWith(
                                  color: AppColors.statusPendingFg,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StatusRow extends StatelessWidget {
  const _StatusRow({
    required this.label,
    required this.value,
    required this.isReady,
    this.monospaceValue = false,
  });

  final String label;
  final String value;
  final bool isReady;
  final bool monospaceValue;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          isReady ? Icons.check_circle_rounded : Icons.schedule_rounded,
          size: 18,
          color: isReady
              ? AppColors.statusApprovedFg
              : AppColors.statusPendingFg,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: textTheme.bodyMedium),
              const SizedBox(height: 2),
              Text(
                value,
                textDirection: monospaceValue
                    ? TextDirection.ltr
                    : TextDirection.rtl,
                style: textTheme.bodySmall?.copyWith(
                  color: AppColors.onSandstoneMuted,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
