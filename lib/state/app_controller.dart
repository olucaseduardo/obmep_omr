import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:ommc_gabaritos/models/ommc_models.dart';
import 'package:ommc_gabaritos/services/auth_service.dart';
import 'package:ommc_gabaritos/services/firestore_service.dart';
import 'package:ommc_gabaritos/services/omr_answer_reader_service.dart';
import 'package:ommc_gabaritos/services/yolo_tflite_service.dart';

enum AppRoute {
  home,
  exams,
  uploadStates,
  review,
  ranking,
  studentResult,
}

class AppController extends ChangeNotifier {
  AppController({
    required this.firebaseEnabled,
    required this.authService,
    required this.firestoreService,
  }) {
    // Synchronously restore an existing Firebase Auth session so the app opens
    // directly on HomeScreen without flashing LoginScreen.
    final existingUser = authService.currentFirebaseUser;
    if (firebaseEnabled && existingUser != null) {
      final name = (existingUser.displayName?.trim().isNotEmpty ?? false)
          ? existingUser.displayName!.trim()
          : _nameFromEmail(existingUser.email ?? '');
      _currentUser = UserProfile(
        uid: existingUser.uid,
        name: name,
        email: existingUser.email ?? '',
        role: 'Comissão OMMC',
        initials: _initials(name),
      );
      _isCheckingSession = false;
    } else if (firebaseEnabled) {
      // Wait for FirebaseAuth's first authStateChanges() emission before
      // deciding whether to show LoginScreen (prevents login flash on startup).
      _isCheckingSession = true;
    }
    _initAuthListener();
  }

  final bool firebaseEnabled;
  final AuthService authService;
  final FirestoreService firestoreService;
  final YoloTfliteService yoloService = YoloTfliteService();

  BatchAnalysisReport? _lastBatchReport;
  bool _isAnalyzingBatch = false;
  bool _isCheckingSession = false;
  DateTime? _lastSyncedAt;

  UserProfile? _currentUser;
  bool _isLoadingAuth = false;
  String? _authError;
  bool _rememberSession = true;
  String _lastEmail = '';

  AppRoute _currentRoute = AppRoute.home;
  int _selectedRankingLevel = 1;
  StudentResultModel? _selectedStudentResult;
  ExamModel? _editingExam;

  List<ExamModel> _exams = [];
  List<BatchModel> _batches = [];
  List<ReviewItemModel> _reviews = [];
  List<StudentResultModel> _results = [];

  int _processingDone = 0;
  int _processingTotal = 0;
  String _processingBatchCode = '';

  StreamSubscription<dynamic>? _authSub;
  StreamSubscription<List<ExamModel>>? _examsSub;
  StreamSubscription<List<BatchModel>>? _batchesSub;
  StreamSubscription<List<ReviewItemModel>>? _reviewsSub;
  StreamSubscription<List<StudentResultModel>>? _resultsSub;

  static ExamModel _blankExamTemplate({int level = 1}) {
    final audience = switch (level) {
      1 => '6º e 7º anos',
      2 => '8º e 9º anos',
      _ => 'Ensino Médio',
    };
    return ExamModel(
      id: 'exam_nivel_$level',
      title: 'OMMC 2026 — 1ª Fase (Nível $level)',
      level: level,
      audience: audience,
      applicationDate: '22/08/2026',
      totalQuestions: 20,
      optionsCount: 5,
      identificationType: 'QR Code por estudante',
      pointsPerCorrect: 1.0,
      readCount: 0,
      expectedCount: 100,
      pendingReviewCount: 0,
      officialAnswers: const {},
    );
  }

  // Getters
  UserProfile? get currentUser => _currentUser;
  bool get isAuthenticated => _currentUser != null;
  bool get isCheckingSession => _isCheckingSession;
  DateTime? get lastSyncedAt => _lastSyncedAt;
  bool get isLoadingAuth => _isLoadingAuth;
  String? get authError => _authError;
  bool get rememberSession => _rememberSession;
  String get lastEmail => _lastEmail;

  AppRoute get currentRoute => _currentRoute;
  int get selectedRankingLevel => _selectedRankingLevel;
  StudentResultModel? get selectedStudentResult => _selectedStudentResult;
  ExamModel get editingExam =>
      _editingExam ??
      (_exams.isNotEmpty ? _exams.first : _blankExamTemplate(level: 1));

  List<ExamModel> get exams => List.unmodifiable(_exams);
  List<BatchModel> get batches => List.unmodifiable(_batches);
  List<ReviewItemModel> get allReviews => List.unmodifiable(_reviews);
  List<ReviewItemModel> get pendingReviews =>
      _reviews.where((r) => !r.resolved).toList();
  List<StudentResultModel> get studentResults => List.unmodifiable(_results);

  int get processingDone => _processingDone;
  int get processingTotal => _processingTotal;
  String get processingBatchCode => _processingBatchCode;
  BatchAnalysisReport? get lastBatchReport => _lastBatchReport;
  bool get isAnalyzingBatch => _isAnalyzingBatch;

  // Dynamic KPIs derived exclusively from real Firestore records
  int get totalCorrectedCards =>
      _exams.fold(0, (sum, e) => sum + e.readCount);

  int get totalExpectedCards =>
      _exams.fold(0, (sum, e) => sum + e.expectedCount);

  double get correctedPercent => totalExpectedCards > 0
      ? (totalCorrectedCards / totalExpectedCards) * 100
      : 0;

  int get totalAmbiguousCount => pendingReviews.length;

  int get rasurasCount => pendingReviews
      .where((r) => r.issueType == ReviewIssueType.rasura)
      .length;

  int get emBrancoCount => pendingReviews
      .where((r) => r.issueType == ReviewIssueType.emBranco)
      .length;

  int get schoolsWithQrRead {
    final validSchools = _batches
        .where((b) => b.qrErrorsCount == 0 && b.school.trim().isNotEmpty)
        .map((b) => b.school.trim().toLowerCase())
        .toSet();
    return validSchools.length;
  }

  int get totalSchools {
    final allSchools = _batches
        .where((b) => b.school.trim().isNotEmpty)
        .map((b) => b.school.trim().toLowerCase())
        .toSet();
    return allSchools.length;
  }

  List<StudentResultModel> rankingForLevel(int level, {String query = ''}) {
    final filtered = _results.where((r) {
      if (r.level != level) return false;
      if (query.trim().isEmpty) return true;
      final q = query.trim().toLowerCase();
      return r.studentName.toLowerCase().contains(q) ||
          r.school.toLowerCase().contains(q) ||
          r.qrCode.toLowerCase().contains(q);
    }).toList()
      ..sort((a, b) {
        final cmp = b.score.compareTo(a.score);
        if (cmp != 0) return cmp;
        return b.correctCount.compareTo(a.correctCount);
      });
    return filtered;
  }

  int totalStudentsForLevel(int level) => rankingForLevel(level).length;

  Future<void> _initAuthListener() async {
    _rememberSession = await authService.loadRememberSession();
    final savedEmail = await authService.loadLastEmail();
    if (savedEmail != null && savedEmail.isNotEmpty) {
      _lastEmail = savedEmail;
    }

    if (firebaseEnabled) {
      if (_currentUser != null && !_rememberSession) {
        await authService.signOut();
        _currentUser = null;
        _isCheckingSession = false;
        notifyListeners();
      }

      _authSub = authService.authStateChanges().listen((firebaseUser) async {
        if (firebaseUser != null) {
          if (!_rememberSession && _currentUser == null) {
            await authService.signOut();
            _isCheckingSession = false;
            notifyListeners();
            return;
          }
          final existing =
              await firestoreService.fetchUserProfile(firebaseUser.uid);
          final name = existing?.name ??
              ((firebaseUser.displayName?.trim().isNotEmpty ?? false)
                  ? firebaseUser.displayName!.trim()
                  : _nameFromEmail(firebaseUser.email ?? ''));
          _currentUser = existing ??
              UserProfile(
                uid: firebaseUser.uid,
                name: name,
                email: firebaseUser.email ?? '',
                role: 'Comissão OMMC',
                initials: _initials(name),
              );
          _isCheckingSession = false;
          notifyListeners();
          await firestoreService.saveUserProfile(_currentUser!);
          await _connectFirestoreStreams();
          _lastSyncedAt = DateTime.now();
          notifyListeners();
        } else {
          _disconnectFirestoreStreams();
          _currentUser = null;
          _isCheckingSession = false;
          _exams = [];
          _batches = [];
          _reviews = [];
          _results = [];
          notifyListeners();
        }
      });

      // Connect immediately if user was restored synchronously
      if (_currentUser != null) {
        await _connectFirestoreStreams();
        _lastSyncedAt = DateTime.now();
      }
    }
    notifyListeners();
  }

  /// Pull-to-refresh handler across all screens.
  Future<void> refreshData() async {
    if (firebaseEnabled && _currentUser != null) {
      try {
        final fresh = await firestoreService.fetchAllFresh();
        _exams = fresh.exams;
        _batches = fresh.batches;
        _reviews = fresh.reviews;
        _results = fresh.results;
        _lastSyncedAt = DateTime.now();
        await _connectFirestoreStreams();
      } catch (_) {
        // Keep current cached data if offline.
      }
    } else {
      await Future<void>.delayed(const Duration(milliseconds: 250));
      _lastSyncedAt = DateTime.now();
    }
    notifyListeners();
  }

  Future<void> _connectFirestoreStreams() async {
    if (!firebaseEnabled) return;
    _disconnectFirestoreStreams();

    try {
      _examsSub = firestoreService.watchExams().listen((list) {
        _exams = list;
        notifyListeners();
      });
      _batchesSub = firestoreService.watchBatches().listen((list) {
        _batches = list;
        notifyListeners();
      });
      _reviewsSub = firestoreService.watchReviews().listen((list) {
        _reviews = list;
        notifyListeners();
      });
      _resultsSub = firestoreService.watchStudentResults().listen((list) {
        _results = list;
        notifyListeners();
      });
    } catch (_) {
      // Keep current state if stream subscription fails transiently.
    }
  }

  void _disconnectFirestoreStreams() {
    _examsSub?.cancel();
    _batchesSub?.cancel();
    _reviewsSub?.cancel();
    _resultsSub?.cancel();
    _examsSub = null;
    _batchesSub = null;
    _reviewsSub = null;
    _resultsSub = null;
  }

  void setRememberSession(bool value) {
    _rememberSession = value;
    notifyListeners();
  }

  Future<bool> signIn({
    required String email,
    required String password,
  }) async {
    _isLoadingAuth = true;
    _authError = null;
    notifyListeners();
    try {
      final profile = await authService.signInWithEmailAndPassword(
        email: email,
        password: password,
        rememberSession: _rememberSession,
      );
      _currentUser = profile;
      _lastEmail = profile.email;
      await firestoreService.saveUserProfile(profile);
      await _connectFirestoreStreams();
      _currentRoute = AppRoute.home;
      _isLoadingAuth = false;
      notifyListeners();
      return true;
    } on AuthException catch (e) {
      _authError = e.message;
      _isLoadingAuth = false;
      notifyListeners();
      return false;
    }
  }

  Future<bool> registerAccount({
    required String name,
    required String email,
    required String password,
  }) async {
    _isLoadingAuth = true;
    _authError = null;
    notifyListeners();
    try {
      final profile = await authService.createAccountWithEmailAndPassword(
        name: name,
        email: email,
        password: password,
      );
      _currentUser = profile;
      _lastEmail = profile.email;
      await firestoreService.saveUserProfile(profile);
      await _connectFirestoreStreams();
      _currentRoute = AppRoute.home;
      _isLoadingAuth = false;
      notifyListeners();
      return true;
    } on AuthException catch (e) {
      _authError = e.message;
      _isLoadingAuth = false;
      notifyListeners();
      return false;
    }
  }

  Future<String?> sendPasswordReset(String email) async {
    try {
      await authService.sendPasswordResetEmail(email);
      return null;
    } on AuthException catch (e) {
      return e.message;
    }
  }

  Future<void> signOut() async {
    await authService.signOut();
    _disconnectFirestoreStreams();
    _currentUser = null;
    _currentRoute = AppRoute.home;
    _selectedStudentResult = null;
    _exams = [];
    _batches = [];
    _reviews = [];
    _results = [];
    notifyListeners();
  }

  void navigateTo(AppRoute route, {ExamModel? examToEdit}) {
    if (examToEdit != null) {
      _editingExam = examToEdit;
    }
    _currentRoute = route;
    notifyListeners();
  }

  void setRankingLevel(int level) {
    _selectedRankingLevel = level;
    notifyListeners();
  }

  void openStudentResult(StudentResultModel student) {
    _selectedStudentResult = student;
    _currentRoute = AppRoute.studentResult;
    notifyListeners();
  }

  Future<String?> saveExam(ExamModel exam) async {
    final stamped = exam.copyWith(updatedAt: DateTime.now());
    final idx = _exams.indexWhere((e) => e.id == stamped.id);
    if (idx >= 0) {
      _exams = List<ExamModel>.from(_exams)..[idx] = stamped;
    } else {
      _exams = [..._exams, stamped]..sort((a, b) => a.level.compareTo(b.level));
    }
    _editingExam = stamped;
    notifyListeners();
    try {
      await firestoreService.saveExam(stamped);
      return null;
    } catch (e) {
      return 'Alteração mantida localmente, mas houve erro ao salvar no Firestore: $e';
    }
  }

  Future<String?> resolveReviewItem({
    required ReviewItemModel item,
    required String finalAnswer,
  }) async {
    final idx = _reviews.indexWhere((r) => r.id == item.id);
    if (idx >= 0) {
      _reviews = List<ReviewItemModel>.from(_reviews)
        ..[idx] = item.copyWith(resolved: true, finalAnswer: finalAnswer);
    }
    notifyListeners();
    try {
      await firestoreService.resolveReview(
        reviewId: item.id,
        finalAnswer: finalAnswer,
        reviewedBy: _currentUser?.email ?? 'comissao@ommc.edu.br',
      );
      return null;
    } catch (e) {
      return 'Revisão aplicada localmente, mas houve erro ao sincronizar com Firestore: $e';
    }
  }

  /// Runs YOLO26n (`best_custom.tflite`) + OMR reader across all selected sheet
  /// photos, saves the batch, scored student results, and any ambiguous review
  /// items directly to Cloud Firestore.
  Future<({BatchAnalysisReport? report, String? error})> analyzeAndSubmitBatch({
    required String school,
    required int level,
    required List<Uint8List> images,
  }) async {
    if (images.isEmpty) {
      return (
        report: null,
        error: 'Selecione ao menos uma imagem de gabarito para analisar.',
      );
    }

    final nextNumber = _batches.length + 1;
    final code = '#LOT-${nextNumber.toString().padLeft(3, '0')}';

    _isAnalyzingBatch = true;
    _processingBatchCode = code;
    _processingDone = 0;
    _processingTotal = images.length;
    notifyListeners();

    try {
      final report = await yoloService.analyzeBatchImages(
        images,
        onProgress: (done, total) {
          _processingDone = done;
          _processingTotal = total;
          notifyListeners();
        },
      );
      _lastBatchReport = report;

      final totalAmbiguous =
          report.missingAnswerRegionCount + report.totalAmbiguousQuestions;
      final status = report.qrErrorsCount > 0
          ? BatchStatus.qrIlegivel
          : (totalAmbiguous > 0
              ? BatchStatus.pendente
              : BatchStatus.corrigido);
      final accuracy = report.totalImages > 0
          ? (report.validSheets / report.totalImages) * 100.0
          : 0.0;

      final ts = DateTime.now().millisecondsSinceEpoch;
      final newBatch = BatchModel(
        id: 'lot_$ts',
        code: code,
        school: school,
        level: level,
        cardsCount: report.totalImages,
        processedCount: report.totalImages,
        ambiguousCount: totalAmbiguous,
        qrErrorsCount: report.qrErrorsCount,
        accuracyPercent: accuracy,
        status: status,
        createdAt: DateTime.now(),
      );
      _batches = [newBatch, ..._batches];

      final examIdx = _exams.indexWhere((e) => e.level == level);
      final officialKey = examIdx >= 0
          ? _exams[examIdx].officialAnswers
          : const <int, String>{};
      final pointsPerCorrect =
          examIdx >= 0 ? _exams[examIdx].pointsPerCorrect : 1.0;

      final createdReviews = <ReviewItemModel>[];
      final createdResults = <StudentResultModel>[];

      for (var i = 0; i < report.results.length; i++) {
        final omr = report.results[i].omrReading;
        if (omr == null) continue;

        final studentLabel =
            'Estudante ${code.replaceAll('#', '')}-${(i + 1).toString().padLeft(2, '0')}';
        final qrLabel = '#OMMC-${ts.toString().substring(ts.toString().length - 5)}-${i + 1}';

        // Enqueue ambiguous OMR markings for human review
        for (final q in omr.questions) {
          if (q.status == OmrQuestionStatus.ambiguous) {
            final topTwo = q.optionScores.entries.toList()
              ..sort((a, b) => b.value.compareTo(a.value));
            final summary = topTwo
                .take(2)
                .map((e) => '${e.key} (${(e.value * 100).round()}%)')
                .join(' / ');
            createdReviews.add(
              ReviewItemModel(
                id: 'rev_${ts}_${i}_q${q.questionNumber}',
                studentName: studentLabel,
                school: school,
                level: level,
                qrCode: qrLabel,
                batchCode: code,
                questionNumber: q.questionNumber,
                issueType: q.ambiguousLetters.length >= 2
                    ? ReviewIssueType.rasura
                    : ReviewIssueType.emBranco,
                confidencePercent: (q.topConfidence * 100).round(),
                alertLabel: q.ambiguousLetters.length >= 2
                    ? 'Dupla marcação detectada'
                    : 'Marcação fraca / possível em branco',
                yoloDetectionSummary: summary,
                officialAnswer: officialKey[q.questionNumber] ?? '-',
                suggestedAnswer: q.ambiguousLetters.isNotEmpty
                    ? q.ambiguousLetters.first
                    : 'ANULAR',
                cropRows: [
                  BubbleRowCrop(
                    questionNumber: q.questionNumber,
                    markedLetters: q.ambiguousLetters.isNotEmpty
                        ? [q.ambiguousLetters.first]
                        : const [],
                    ambiguousLetters: q.ambiguousLetters.length > 1
                        ? q.ambiguousLetters.sublist(1)
                        : const [],
                    isHighlighted: true,
                  ),
                ],
                createdAt: DateTime.now(),
              ),
            );
          }
        }

        // Save scored student result when official answer key exists
        if (officialKey.isNotEmpty) {
          final graded = omr.gradeAgainst(
            officialKey,
            pointsPerCorrect: pointsPerCorrect,
          );
          createdResults.add(
            StudentResultModel(
              id: 'res_${ts}_$i',
              studentName: studentLabel,
              school: school,
              grade: 'Nível $level',
              level: level,
              qrCode: qrLabel,
              batchCode: code,
              correctCount: graded.correctCount,
              errorCount: graded.errorCount,
              blankCount: graded.blankCount,
              score: graded.score,
              maxScore: graded.maxScore,
              answers: graded.comparisons,
              createdAt: DateTime.now(),
            ),
          );
        }
      }

      if (createdReviews.isNotEmpty) {
        _reviews = [...createdReviews, ..._reviews];
      }
      if (createdResults.isNotEmpty) {
        _results = [...createdResults, ..._results];
      }

      ExamModel? updatedExam;
      if (examIdx >= 0) {
        updatedExam = _exams[examIdx].copyWith(
          readCount: _exams[examIdx].readCount + report.totalImages,
          pendingReviewCount:
              _exams[examIdx].pendingReviewCount + createdReviews.length,
        );
        _exams = List<ExamModel>.from(_exams)..[examIdx] = updatedExam;
      }

      _isAnalyzingBatch = false;
      notifyListeners();

      try {
        if (updatedExam != null) {
          await firestoreService.saveExam(updatedExam);
        }
        await firestoreService.saveBatch(newBatch);
        for (final r in createdReviews) {
          await firestoreService.saveReviewItem(r);
        }
        for (final s in createdResults) {
          await firestoreService.saveStudentResult(s);
        }
        return (report: report, error: null);
      } catch (e) {
        return (
          report: report,
          error:
              'Lote analisado pelo YOLO26n, mas houve erro ao salvar no Firestore: $e',
        );
      }
    } catch (e) {
      _isAnalyzingBatch = false;
      notifyListeners();
      return (
        report: null,
        error: 'Erro ao analisar lote com o modelo TFLite: $e',
      );
    }
  }

  Future<String?> submitNewBatch({
    required String school,
    required int level,
    required int cardsCount,
  }) async {
    final nextNumber = _batches.length + 1;
    final code = '#LOT-${nextNumber.toString().padLeft(3, '0')}';
    final newBatch = BatchModel(
      id: 'lot_${DateTime.now().millisecondsSinceEpoch}',
      code: code,
      school: school,
      level: level,
      cardsCount: cardsCount,
      processedCount: cardsCount,
      ambiguousCount: 0,
      qrErrorsCount: 0,
      accuracyPercent: 100.0,
      status: BatchStatus.corrigido,
      createdAt: DateTime.now(),
    );
    _batches = [newBatch, ..._batches];
    _processingBatchCode = code;
    _processingDone = cardsCount;
    _processingTotal = cardsCount;

    ExamModel? updatedExam;
    final examIdx = _exams.indexWhere((e) => e.level == level);
    if (examIdx >= 0) {
      updatedExam = _exams[examIdx].copyWith(
        readCount: _exams[examIdx].readCount + cardsCount,
      );
      _exams = List<ExamModel>.from(_exams)..[examIdx] = updatedExam;
    }
    notifyListeners();
    try {
      if (updatedExam != null) {
        await firestoreService.saveExam(updatedExam);
      }
      await firestoreService.saveBatch(newBatch);
      return null;
    } catch (e) {
      return 'Lote criado localmente, mas houve erro ao salvar no Firestore: $e';
    }
  }

  Future<String?> associateQrBatch({
    required String batchId,
    required String studentName,
    required String qrCode,
  }) async {
    final idx = _batches.indexWhere((b) => b.id == batchId);
    if (idx >= 0) {
      _batches = List<BatchModel>.from(_batches)
        ..[idx] = _batches[idx].copyWith(
          qrErrorsCount: 0,
          status: BatchStatus.corrigido,
        );
    }
    notifyListeners();
    try {
      await firestoreService.associateQrErrorBatch(
        batchId: batchId,
        studentName: studentName,
        qrCode: qrCode,
      );
      return null;
    } catch (e) {
      return 'Vínculo aplicado localmente, mas houve erro ao salvar no Firestore: $e';
    }
  }

  static String _nameFromEmail(String email) {
    final local = email.split('@').first;
    final parts = local
        .split(RegExp(r'[._-]+'))
        .where((p) => p.isNotEmpty)
        .map((p) => '${p[0].toUpperCase()}${p.substring(1).toLowerCase()}')
        .toList();
    return parts.isEmpty ? 'Comissão OMMC' : parts.join(' ');
  }

  static String _initials(String name) {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'OM';
    if (parts.length == 1) {
      return parts.first
          .substring(0, parts.first.length >= 2 ? 2 : 1)
          .toUpperCase();
    }
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  @override
  void dispose() {
    _authSub?.cancel();
    _disconnectFirestoreStreams();
    yoloService.dispose();
    super.dispose();
  }
}
