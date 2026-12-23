import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'app_container.dart';
import 'core/config/firebase_bootstrap.dart';
import 'core/config/firebase_constants.dart';
import 'core/model/batch_commit_models.dart';
import 'core/mvc/ui_state.dart';
import 'core/ui/design_components.dart';
import 'core/ui/portal_tab.dart';
import 'core/ui/theme/app_colors.dart';
import 'core/ui/theme/app_theme.dart';
import 'features/auth/controller/auth_controller.dart';
import 'features/auth/view/auth_screen.dart';
import 'features/onboarding/controller/onboarding_controller.dart';
import 'features/onboarding/model/onboarding_model.dart';
import 'features/onboarding/view/enrollment_onboarding_screen.dart';
import 'features/onboarding/view/verification_pending_screen.dart';
import 'features/portal/view/main_portal_scaffold.dart';

/// Holds the startup Firebase bootstrap result for dependency injection.
final firebaseBootstrapProvider = Provider<FirebaseBootstrapResult>(
  (ref) => const FirebaseBootstrapResult(
    isInitialized: false,
    databaseId: FirebaseConstants.firestoreDatabaseId,
  ),
);

/// Optional override for tests and dependency injection.
final appContainerProvider = Provider<AppContainer?>((ref) {
  final bootstrap = ref.watch(firebaseBootstrapProvider);
  if (!bootstrap.isInitialized) return null;
  return AppContainer(bootstrap: bootstrap);
});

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

class AcademicPlatformApp extends ConsumerWidget {
  const AcademicPlatformApp({super.key, this.initialTabToOpen});

  final PortalTab? initialTabToOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final container = ref.watch(appContainerProvider);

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
      home: container == null
          ? const FirebasePendingSetupScreen()
          : AppNavigation(
              appContainer: container,
              initialTabToOpen: initialTabToOpen,
            ),
    );
  }
}

/// Root navigation gate mirroring Kotlin `MainActivity.kt` (`AppNavigation`).
class AppNavigation extends StatefulWidget {
  const AppNavigation({
    super.key,
    required this.appContainer,
    this.initialTabToOpen,
  });

  final AppContainer appContainer;
  final PortalTab? initialTabToOpen;

  @override
  State<AppNavigation> createState() => _AppNavigationState();
}

class _AppNavigationState extends State<AppNavigation> {
  AuthController? _authController;

  AuthController _ensureAuthController() {
    return _authController ??= AuthController(
      authModel: widget.appContainer.authModel,
    );
  }

  @override
  void dispose() {
    _authController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final initialSession = widget.appContainer.authModel.currentSession();

    return StreamBuilder<AuthUserSession?>(
      initialData: initialSession,
      stream: widget.appContainer.authModel.observeAuthSession(),
      builder: (context, snapshot) {
        final session = snapshot.data;
        if (session == null) {
          return AuthScreen(controller: _ensureAuthController());
        }
        return AuthenticatedPortalGate(
          key: ValueKey('gate_${session.uid}'),
          session: session,
          appContainer: widget.appContainer,
          initialTabToOpen: widget.initialTabToOpen,
        );
      },
    );
  }
}

/// Enforces enrollment onboarding & approval verification before opening the portal.
/// Mirrors Kotlin `AuthenticatedPortalGate` in `MainActivity.kt`.
class AuthenticatedPortalGate extends StatefulWidget {
  const AuthenticatedPortalGate({
    super.key,
    required this.session,
    required this.appContainer,
    this.initialTabToOpen,
  });

  final AuthUserSession session;
  final AppContainer appContainer;
  final PortalTab? initialTabToOpen;

  @override
  State<AuthenticatedPortalGate> createState() =>
      _AuthenticatedPortalGateState();
}

class _AuthenticatedPortalGateState extends State<AuthenticatedPortalGate> {
  late final OnboardingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = OnboardingController(
      session: widget.session,
      model: widget.appContainer.onboardingModel,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final gateState = _controller.gateState;
        final formState = _controller.formState;

        switch (gateState) {
          case UiLoading<EnrollmentCatalogData>():
            return const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            );
          case UiError<EnrollmentCatalogData>(:final message):
            return Scaffold(
              body: Center(
                child: EmptyAcademicState(
                  icon: Icons.error_outline_rounded,
                  title: 'تعذر الاتصال بقاعدة البيانات',
                  subtitle: message,
                ),
              ),
            );
          case UiSuccess<EnrollmentCatalogData>(:final data):
            final profile = data.profile;
            if (profile == null || formState.isEditingAffiliation) {
              return EnrollmentOnboardingScreen(
                data: data,
                controller: _controller,
                showCancelButton: profile != null,
                onCancel: _controller.cancelEditingAffiliation,
              );
            }
            if (!profile.isApproved) {
              return VerificationPendingScreen(
                profile: profile,
                catalogData: data,
                onEditAffiliation: _controller.startEditingAffiliation,
                onSignOut: _controller.signOut,
              );
            }
            return MainPortalHost(
              session: widget.session,
              initialProfile: profile,
              appContainer: widget.appContainer,
              initialTabToOpen: widget.initialTabToOpen,
            );
        }
      },
    );
  }
}

/// Shown only when `google-services.json` / `firebase_options.dart` is not yet configured.
class FirebasePendingSetupScreen extends ConsumerWidget {
  const FirebasePendingSetupScreen({super.key});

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
                            'بانتظار ربط Firebase',
                            style: textTheme.titleMedium,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            bootstrap.databaseId,
                            textDirection: TextDirection.ltr,
                            style: textTheme.bodySmall?.copyWith(
                              color: AppColors.onSandstoneMuted,
                            ),
                          ),
                          const SizedBox(height: 14),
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
