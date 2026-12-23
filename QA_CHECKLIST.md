# Flutter Academic Platform — Phase 7 QA & Release Readiness Checklist

## 1. Conversion Parity Summary (Kotlin → Flutter)
- **Phase 0 — Foundation & Config:** Cairo Arabic RTL font, named Firestore DB (`ai-studio-android-d8c37d98-7d49-42e6-9607-3386cb1858fd`), Android `minSdk = 24`, Java 17 + `coreLibraryDesugaring`, theme palette, FCM/local notification manifest metadata.
- **Phase 1 — Core Layer:** `BaseController`, `UiState<T>`, models/enums, RBAC helpers, `SpreadsheetParser` (`.xlsx`/`.csv` with zip-bomb & XXE guards), `ImportSecurityHasher`, `AcademicLookupHelper`, `OfflineCacheRegistry`, `CloudStorageModel`, `CatalogModel`, `UserProfileModel`, `RosterModel`, `AuditModel`, shared UI components.
- **Phase 2 — Auth, Onboarding & Shell:** `AuthScreen` (`google_sign_in` v7), `EnrollmentOnboardingScreen`, `VerificationPendingScreen`, adaptive `MainPortalHost` (`NavigationBar` on phone, `NavigationRail` on tablet), offline banner, `GovernanceReportExporter` (UTF-8 BOM, zero PII, formula-injection guard).
- **Phase 3 — Announcements, Notifications & Profile:** Feed search/filter/pin, detail & composer with attachments, targeted notifications + live unread badge + tap routing, profile + affiliation change requests + CSV export.
- **Phase 4 — Tasks & Regulations:** Task list/filtering/completion, local reminder snapshot sync, regulations with deterministic offline PDF caching (`متاح دون إنترنت` badge + native open via `open_filex`).
- **Phase 5 — Weekly Schedule:** Sat–Thu tabs, session type color chips, makeup/temporary schedule exceptions, conflict-checked Excel/CSV import preview & commit, RFC 5545 `.ics` export, Arabic RTL PDF export using bundled `cairo.ttf`.
- **Phase 6 — Governance:** 5-tab `AdminManagementScreen` (Users review & role assignment with dean delegation expiry, Affiliation requests, Student roster import with one-time activation codes, Academic catalog CRUD, Audit logs) + `DeanDashboardScreen` KPI overview.
- **Phase 7 — QA & Release Readiness:** Parity test suite (`test/phase7_parity_qa_test.dart`) covering security contracts, fractional Excel times, phone/tablet navigation across all 7 tabs, and this release checklist.

## 2. Security & Backend Contract Checklist
- [x] Always targets named Firestore database `ai-studio-android-d8c37d98-7d49-42e6-9607-3386cb1858fd` (never default `FirebaseFirestore.instance`).
- [x] Zero backend changes required (`firestore.rules`, `storage.rules`, `firestore.indexes.json`, `functions/index.js` reused as-is).
- [x] Never trusts `/users/{uid}.role` for authorization; resolves privileges from ID token claims + `staff_roles`.
- [x] `UserProfile.studentAudienceKeys()` emits `UNIVERSITY` + up to 8 department-scoped combinations matching `firestore.rules`.
- [x] `AcademicPost.buildAudienceKey(...)` matches `expectedAudienceKey(...)` in `firestore.rules`.
- [x] `ImportSecurityHasher.buildActivationTicketKey` normalizes Arabic-Indic (`٠-٩`) and Persian (`۰-۹`) digits and computes `SHA-256("STUDENT_NUMBER:CODE")`.
- [x] `SpreadsheetParser` enforces 5 MB file limit, 15 MB uncompressed XML limit, 5,000 row limit, legacy `.xls`/OLE rejection, and `<!DOCTYPE`/`<!ENTITY` XXE blocking.
- [x] `GovernanceReportExporter` emits UTF-8 BOM, strips PII (student numbers, emails, UIDs, hashes), and neutralizes formula injection (`=`, `+`, `-`, `@`, `\t`).
- [x] `StudentRosterImportAnalyzer` blocks silent mutation of already-bound students (`CONFLICT_BOUND`).
- [x] `GovernancePolicy` blocks client-side `SYSTEM_ADMIN` promotion, self-role edits, expired dean delegations, and cross-department transfers by non-admins.

## 3. Manual Pre-Release Steps (Required Before Store / Device Build)
- [ ] Decide Android `applicationId` in `android/app/build.gradle.kts` (`com.aistudio.academicdept.kqvtrm` to replace Kotlin in-place, or register `com.example.flutter_academic_platform` in Firebase Console).
- [ ] Run `cd android; .\gradlew signingReport` and add debug/release SHA-1 & SHA-256 fingerprints to Firebase Console.
- [ ] Run `flutterfire configure --project=gen-lang-client-0723638232` (or manually place `android/app/google-services.json` and enable `com.google.gms.google-services`) and pass `DefaultFirebaseOptions.currentPlatform` in `FirebaseBootstrap.initialize()`.
- [ ] Replace debug signing config in `android/app/build.gradle.kts` with a production release keystore (`key.properties`).
- [ ] Push local commit containing `assets/images/ic_dept_emblem.png` (780 KB) on a faster network/SSH or upload it directly via the GitHub web UI.
- [ ] Verify FCM `onRegistered` token persistence migration when upgrading `firebase_messaging` beyond 17.x.

## 4. Manual E2E Device QA Flows
- [ ] Google Sign-In on physical Android device (debug + release SHA-1).
- [ ] Student onboarding: self-bind with one-time activation code & Arabic-Indic digits; fallback pending review when code missing.
- [ ] Announcements: create draft/publish with PDF attachment, pin/unpin, verify student sees unread notification badge and tap opens post detail.
- [ ] Tasks: create task with due date, mark complete, verify local reminder toggle persists across app restart.
- [ ] Regulations: download PDF, verify `متاح دون إنترنت` badge persists in Airplane Mode and opens cleanly via native viewer.
- [ ] Schedule: import `.xlsx`/`.csv` with intentional room/instructor conflict, verify conflict flagged, commit valid rows, export `.ics` & Arabic RTL `.pdf`.
- [ ] Governance: approve/reject student (verify ≥ 5 char reason enforced), assign faculty member with course codes, import student roster & copy issued one-time activation codes, verify Dean Dashboard KPI counts and CSV export.
- [ ] Tablet layout (≥ 840 px): verify `NavigationRail` renders all 7 destinations cleanly in RTL.
