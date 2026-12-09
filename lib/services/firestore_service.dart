import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:ommc_gabaritos/data/seed_data.dart';
import 'package:ommc_gabaritos/models/ommc_models.dart';

/// Cloud Firestore data repository for OMMC Gabaritos.
///
/// Collections managed:
/// - `users`: commission member profiles
/// - `exams`: exams & official answer keys (Q01..QN)
/// - `batches`: uploaded gabarito photo batches (#LOT-XXX)
/// - `reviews`: ambiguous marking review queue (YOLO26n detections)
/// - `student_results`: scored student sheets for Ranking & Ver Prova
class FirestoreService {
  FirestoreService({required this.firebaseEnabled});

  final bool firebaseEnabled;

  FirebaseFirestore? get _db => firebaseEnabled ? FirebaseFirestore.instance : null;

  CollectionReference<Map<String, dynamic>> get _usersCol => _db!.collection('users');
  CollectionReference<Map<String, dynamic>> get _examsCol => _db!.collection('exams');
  CollectionReference<Map<String, dynamic>> get _batchesCol => _db!.collection('batches');
  CollectionReference<Map<String, dynamic>> get _reviewsCol => _db!.collection('reviews');
  CollectionReference<Map<String, dynamic>> get _resultsCol => _db!.collection('student_results');

  Future<void> saveUserProfile(UserProfile profile) async {
    if (!firebaseEnabled || _db == null) return;
    await _usersCol.doc(profile.uid).set(
      {
        ...profile.toMap(),
        'updatedAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );
  }

  Future<UserProfile?> fetchUserProfile(String uid) async {
    if (!firebaseEnabled || _db == null) return null;
    final snap = await _usersCol.doc(uid).get();
    if (!snap.exists || snap.data() == null) return null;
    return UserProfile.fromMap(uid, snap.data()!);
  }

  /// Ensures the OMMC 2026 Caxias collections have initial records on first login.
  Future<void> seedInitialDataIfEmpty() async {
    if (!firebaseEnabled || _db == null) return;

    final existingExams = await _examsCol.limit(1).get();
    if (existingExams.docs.isNotEmpty) return;

    final batch = _db!.batch();
    for (final exam in SeedData.initialExams()) {
      batch.set(_examsCol.doc(exam.id), exam.toMap());
    }
    for (final b in SeedData.initialBatches()) {
      batch.set(_batchesCol.doc(b.id), b.toMap());
    }
    for (final r in SeedData.initialReviews()) {
      batch.set(_reviewsCol.doc(r.id), r.toMap());
    }
    for (final s in SeedData.initialStudentResults()) {
      batch.set(_resultsCol.doc(s.id), s.toMap());
    }
    await batch.commit();
  }

  Stream<List<ExamModel>> watchExams() {
    if (!firebaseEnabled || _db == null) {
      return const Stream<List<ExamModel>>.empty();
    }
    return _examsCol.orderBy('level').snapshots().map(
          (snap) => snap.docs.map((d) => ExamModel.fromMap(d.id, d.data())).toList(),
        );
  }

  Stream<List<BatchModel>> watchBatches() {
    if (!firebaseEnabled || _db == null) {
      return const Stream<List<BatchModel>>.empty();
    }
    return _batchesCol.orderBy('code', descending: true).snapshots().map(
          (snap) => snap.docs.map((d) => BatchModel.fromMap(d.id, d.data())).toList(),
        );
  }

  Stream<List<ReviewItemModel>> watchReviews() {
    if (!firebaseEnabled || _db == null) {
      return const Stream<List<ReviewItemModel>>.empty();
    }
    return _reviewsCol.snapshots().map(
          (snap) => snap.docs.map((d) => ReviewItemModel.fromMap(d.id, d.data())).toList(),
        );
  }

  Stream<List<StudentResultModel>> watchStudentResults() {
    if (!firebaseEnabled || _db == null) {
      return const Stream<List<StudentResultModel>>.empty();
    }
    return _resultsCol.snapshots().map(
          (snap) => snap.docs.map((d) => StudentResultModel.fromMap(d.id, d.data())).toList(),
        );
  }

  Future<void> saveExam(ExamModel exam) async {
    if (!firebaseEnabled || _db == null) return;
    await _examsCol.doc(exam.id).set(exam.toMap(), SetOptions(merge: true));
  }

  Future<void> saveBatch(BatchModel batchModel) async {
    if (!firebaseEnabled || _db == null) return;
    await _batchesCol.doc(batchModel.id).set(batchModel.toMap(), SetOptions(merge: true));
  }

  Future<void> resolveReview({
    required String reviewId,
    required String finalAnswer,
    required String reviewedBy,
  }) async {
    if (!firebaseEnabled || _db == null) return;
    await _reviewsCol.doc(reviewId).update({
      'resolved': true,
      'finalAnswer': finalAnswer,
      'reviewedBy': reviewedBy,
      'reviewedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> associateQrErrorBatch({
    required String batchId,
    required String studentName,
    required String qrCode,
  }) async {
    if (!firebaseEnabled || _db == null) return;
    await _batchesCol.doc(batchId).update({
      'qrErrorsCount': 0,
      'status': BatchStatus.corrigido.name,
      'manualAssociation': {
        'studentName': studentName,
        'qrCode': qrCode,
        'associatedAt': FieldValue.serverTimestamp(),
      },
    });
  }
}
