import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flutter_academic_platform/core/config/firebase_constants.dart';
import 'package:flutter_academic_platform/main.dart';

void main() {
  testWidgets('Phase 0 bootstrap screen renders Arabic RTL shell and DB ID', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const ProviderScope(child: AcademicPlatformApp()));
    await tester.pumpAndSettle();

    expect(find.text('منصة القسم'), findsOneWidget);
    expect(find.text('منصة الخدمات الأكاديمية للقسم'), findsOneWidget);
    expect(find.text(FirebaseConstants.firestoreDatabaseId), findsOneWidget);

    final directionality = tester.widget<Directionality>(
      find.byType(Directionality).first,
    );
    expect(directionality.textDirection, TextDirection.rtl);
  });
}
