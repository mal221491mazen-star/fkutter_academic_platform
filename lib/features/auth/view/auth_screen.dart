import 'package:flutter/material.dart';

import '../../../core/ui/theme/app_colors.dart';
import '../controller/auth_controller.dart';

/// Arabic RTL Google Sign-In screen mirroring Kotlin `AuthScreen.kt`.
class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key, required this.controller});

  final AuthController controller;

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Future<void>.delayed(const Duration(milliseconds: 350), () {
        if (mounted) widget.controller.attemptAutoSignIn();
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final uiState = widget.controller.state;

        return Scaffold(
          body: Container(
            width: double.infinity,
            height: double.infinity,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  scheme.primary,
                  scheme.primary.withValues(alpha: 0.88),
                  theme.scaffoldBackgroundColor,
                ],
              ),
            ),
            child: SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 16,
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: Column(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(24),
                          child: SizedBox(
                            width: double.infinity,
                            height: 210,
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                Container(
                                  color: scheme.primary,
                                  child: Image.asset(
                                    'assets/images/img_academic_hero.jpg',
                                    fit: BoxFit.cover,
                                    semanticLabel:
                                        'صورة تعبيرية للحرم الجامعي والمكتبة الأكاديمية',
                                    errorBuilder: (_, _, _) => Image.asset(
                                      'assets/images/ic_dept_emblem.png',
                                      fit: BoxFit.contain,
                                      errorBuilder: (_, _, _) =>
                                          const SizedBox.shrink(),
                                    ),
                                  ),
                                ),
                                DecoratedBox(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                      colors: [
                                        Colors.transparent,
                                        scheme.primary.withValues(alpha: 0.85),
                                      ],
                                    ),
                                  ),
                                ),
                                Align(
                                  alignment: AlignmentDirectional.bottomStart,
                                  child: Padding(
                                    padding: const EdgeInsets.all(16),
                                    child: Row(
                                      children: [
                                        Container(
                                          width: 44,
                                          height: 44,
                                          decoration: BoxDecoration(
                                            color: scheme.secondary,
                                            shape: BoxShape.circle,
                                          ),
                                          alignment: Alignment.center,
                                          child: const Icon(
                                            Icons.school_rounded,
                                            color: Colors.white,
                                            size: 24,
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                'منصة القسم',
                                                style: theme
                                                    .textTheme.headlineSmall
                                                    ?.copyWith(
                                                  color: Colors.white,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                              Text(
                                                'منصة الخدمات الأكاديمية للقسم',
                                                style: theme.textTheme.bodySmall
                                                    ?.copyWith(
                                                  color: Colors.white
                                                      .withValues(alpha: 0.9),
                                                ),
                                              ),
                                            ],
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
                        const SizedBox(height: 20),
                        Card(
                          elevation: 3,
                          shadowColor: Colors.black12,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(24),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(22),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'بوابة التواصل الأكاديمي المعتمدة',
                                  style: theme.textTheme.titleLarge,
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'اربط حسابك بقسمك وتخصصك لتلقي الإعلانات والجداول واللوائح والمهام الخاصة بمجموعتك الأكاديمية فور اعتمادك من رئاسة القسم.',
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                                const SizedBox(height: 16),
                                const _AuthFeatureRow(
                                  icon: Icons.verified_user_rounded,
                                  title: 'تحقق واعتماد الانتساب',
                                  subtitle:
                                      'لا تُتاح المنشورات المقيدة إلا بعد مراجعة واعتماد رئيس القسم.',
                                ),
                                const SizedBox(height: 12),
                                const _AuthFeatureRow(
                                  icon: Icons.campaign_rounded,
                                  title: 'توجيه دقيق للمحتوى',
                                  subtitle:
                                      'إعلانات وجداول ومهام مخصصة لقسمك وتخصصك وسنتك الدراسية.',
                                ),
                                const SizedBox(height: 12),
                                const _AuthFeatureRow(
                                  icon: Icons.lock_rounded,
                                  title: 'حماية البيانات والصلاحيات',
                                  subtitle:
                                      'دخول موثوق وعزل كامل للملفات والمعلومات الخاصة.',
                                ),
                                if (uiState.errorMessage != null &&
                                    uiState.errorMessage!.trim().isNotEmpty) ...[
                                  const SizedBox(height: 14),
                                  Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: AppColors.statusRejectedBg,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Text(
                                      uiState.errorMessage!,
                                      style: theme.textTheme.bodySmall?.copyWith(
                                        color: AppColors.statusRejectedFg,
                                      ),
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 20),
                                SizedBox(
                                  width: double.infinity,
                                  height: 54,
                                  child: ElevatedButton(
                                    key: const Key('google_sign_in_button'),
                                    onPressed: uiState.isLoading
                                        ? null
                                        : widget.controller.onGoogleSignInClicked,
                                    style: ElevatedButton.styleFrom(
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                    ),
                                    child: uiState.isLoading
                                        ? const Row(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: [
                                              SizedBox(
                                                width: 22,
                                                height: 22,
                                                child:
                                                    CircularProgressIndicator(
                                                  color: Colors.white,
                                                  strokeWidth: 2.5,
                                                ),
                                              ),
                                              SizedBox(width: 10),
                                              Text('جارٍ تسجيل الدخول...'),
                                            ],
                                          )
                                        : const Text(
                                            'تسجيل الدخول بحساب Google',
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
          ),
        );
      },
    );
  }
}

class _AuthFeatureRow extends StatelessWidget {
  const _AuthFeatureRow({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: scheme.primaryContainer,
            borderRadius: BorderRadius.circular(10),
          ),
          alignment: Alignment.center,
          child: Icon(icon, size: 20, color: scheme.primary),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: theme.textTheme.titleSmall),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
