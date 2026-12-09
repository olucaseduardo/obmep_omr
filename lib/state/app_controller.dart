import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:ommc_gabaritos/data/seed_data.dart';
import 'package:ommc_gabaritos/models/ommc_models.dart';
import 'package:ommc_gabaritos/services/auth_service.dart';
import 'package:ommc_gabaritos/services/firestore_service.dart';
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
    _exams = SeedData.initialExams();
    _batches = SeedData.initialBatches();
    _reviews = SeedData.initialReviews();
    _results = SeedData.initialStudentResults();
    _initAuthListener();
  }

  final bool firebaseEnabled;
  final AuthService authService;
  final FirestoreService firestoreService;
  final YoloTfliteService yoloService = YoloTfliteService();

  BatchAnalysisReport? _lastBatchReport;
  bool _isAnalyzingBatch = false;

  UserProfile? _currentUser;
  bool _isLoadingAuth = false;
  String? _authError;
  bool _rememberSession = true;
  String _lastEmail = 'camila.araujo@ifma.edu.br';

  AppRoute _currentRoute = AppRoute.home;
  int _selectedRankingLevel = 2;
  StudentResultModel? _selectedStudentResult;
  ExamModel? _editingExam;

  List<ExamModel> _exams = [];
  List<BatchModel> _batches = [];
  List<ReviewItemModel> _reviews = [];
  List<StudentResultModel> _results = [];

  // Simulated YOLO26n batch processing progress shown in "Estados da aplicação"
  int _processingDone = 18;
  int _processingTotal = 45;
  String _processingBatchCode = '#LOT-049';

  StreamSubscription<dynamic>? _authSub;
  StreamSubscription<List<ExamModel>>? _examsSub;
  StreamSubscription<List<BatchModel>>? _batchesSub;
  StreamSubscription<List<ReviewItemModel>>? _reviewsSub;
  StreamSubscription<List<StudentResultModel>>? _resultsSub;

  // Getters
  UserProfile? get currentUser => _currentUser;
  bool get isAuthenticated => _currentUser != null;
  bool get isLoadingAuth => _isLoadingAuth;
  String? get authError => _authError;
  bool get rememberSession => _rememberSession;
  String get lastEmail => _lastEmail;

  AppRoute get currentRoute => _currentRoute;
  int get selectedRankingLevel => _selectedRankingLevel;
  StudentResultModel? get selectedStudentResult => _selectedStudentResult;
  ExamModel get editingExam =>
      _editingExam ??
      _exams.firstWhere(
        (e) => e.level == 2,
        orElse: () => SeedData.initialExams()[1],
      );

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

  // Aggregate KPIs matching Figma Home screen
  int get totalCorrectedCards =>
      _exams.fold(0, (sum, e) => sum + e.readCount);

  int get totalExpectedCards =>
      _exams.fold(0, (sum, e) => sum + e.expectedCount);

  double get correctedPercent => totalExpectedCards > 0
      ? (totalCorrectedCards / totalExpectedCards) * 100
      : 0;

  /// Total ambiguous count reflects real pending items + seed backlog.
  int get totalAmbiguousCount {
    final resolvedCount = _reviews.where((r) => r.resolved).length;
    final baseCount = _exams.fold(0, (sum, e) => sum + e.pendingReviewCount);
    return (baseCount - resolvedCount).clamp(0, 9999);
  }

  int get rasurasCount {
    final pendingRasuras = pendingReviews
        .where((r) => r.issueType == ReviewIssueType.rasura)
        .length;
    final resolvedRasuras = _reviews
        .where((r) => r.resolved && r.issueType == ReviewIssueType.rasura)
        .length;
    if (pendingReviews.isEmpty) return 0;
    return (11 - resolvedRasuras).clamp(pendingRasuras, 999);
  }

  int get emBrancoCount {
    final pendingBlank = pendingReviews
        .where((r) => r.issueType == ReviewIssueType.emBranco)
        .length;
    final resolvedBlank = _reviews
        .where((r) => r.resolved && r.issueType == ReviewIssueType.emBranco)
        .length;
    if (pendingReviews.isEmpty) return 0;
    return (7 - resolvedBlank).clamp(pendingBlank, 999);
  }

  int get schoolsWithQrRead => 24;
  int get totalSchools => 28;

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

  int totalStudentsForLevel(int level) {
    final exam = _exams.where((e) => e.level == level).firstOrNull;
    return exam?.readCount ?? rankingForLevel(level).length;
  }

  Future<void> _initAuthListener() async {
    _rememberSession = await authService.loadRememberSession();
    final savedEmail = await authService.loadLastEmail();
    if (savedEmail != null && savedEmail.isNotEmpty) {
      _lastEmail = savedEmail;
    }

    if (firebaseEnabled) {
      _authSub = authService.authStateChanges().listen((firebaseUser) async {
        if (firebaseUser != null) {
          final existing = await firestoreService.fetchUserProfile(firebaseUser.uid);
          final name = existing?.name ??
              ((firebaseUser.displayName?.trim().isNotEmpty ?? false)
                  ? firebaseUser.displayName!.trim()
                  : 'Camila Araújo');
          _currentUser = existing ??
              UserProfile(
                uid: firebaseUser.uid,
                name: name,
                email: firebaseUser.email ?? '',
                role: 'Comissão OMMC',
                initials: _initials(name),
              );
          await firestoreService.saveUserProfile(_currentUser!);
          await _connectFirestoreStreams();
          notifyListeners();
        } else {
          _disconnectFirestoreStreams();
          _currentUser = null;
          notifyListeners();
        }
      });
    }
    notifyListeners();
  }

  Future<void> _connectFirestoreStreams() async {
    if (!firebaseEnabled) return;
    _disconnectFirestoreStreams();

    try {
      await firestoreService.seedInitialDataIfEmpty();
      _examsSub = firestoreService.watchExams().listen((list) {
        if (list.isNotEmpty) {
          _exams = list;
          notifyListeners();
        }
      });
      _batchesSub = firestoreService.watchBatches().listen((list) {
        if (list.isNotEmpty) {
          _batches = list;
          notifyListeners();
        }
      });
      _reviewsSub = firestoreService.watchReviews().listen((list) {
        if (list.isNotEmpty) {
          _reviews = list;
          notifyListeners();
        }
      });
      _resultsSub = firestoreService.watchStudentResults().listen((list) {
        if (list.isNotEmpty) {
          _results = list;
          notifyListeners();
        }
      });
    } catch (_) {
      // Retain local seed data if Firestore rules or network fail transiently.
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
    final idx = _exams.indexWhere((e) => e.id == exam.id);
    if (idx >= 0) {
      _exams = List<ExamModel>.from(_exams)..[idx] = exam;
    } else {
      _exams = [..._exams, exam]..sort((a, b) => a.level.compareTo(b.level));
    }
    _editingExam = exam;
    notifyListeners();
    try {
      await firestoreService.saveExam(exam);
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

  /// Runs the bundled YOLO26n TFLite model (`best_custom.tflite`) across all
  /// selected sheet photos in a batch, updating live progress and persisting
  /// the resulting batch summary to Cloud Firestore.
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

    final nextNumber = 49 + _batches.length - 4;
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

      final newBatch = BatchModel(
        id: 'lot_${DateTime.now().millisecondsSinceEpoch}',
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

      ExamModel? updatedExam;
      final examIdx = _exams.indexWhere((e) => e.level == level);
      if (examIdx >= 0) {
        updatedExam = _exams[examIdx].copyWith(
          readCount: _exams[examIdx].readCount + report.totalImages,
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
    final nextNumber = 49 + _batches.length - 4;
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
      accuracyPercent: 98.4,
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

  static String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return 'CA';
    if (parts.length == 1) {
      return parts.first.substring(0, parts.first.length >= 2 ? 2 : 1).toUpperCase();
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
