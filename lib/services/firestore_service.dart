import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:ommc_gabaritos/models/ommc_models.dart';

/// Cloud Firestore data repository for OMMC Gabaritos.
///
/// Collections managed:
/// - `users`: commission member profiles
/// - `exams`: exams & official answer keys (Q01..QN)
/// - `batches`: uploaded gabarito photo batches (#LOT-XXX)
/// - `reviews`: ambiguous marking review queue (YOLO26n + OMR detections)
/// - `student_results`: scored student sheets for Ranking & Ver Prova
class FirestoreService {
  FirestoreService({required this.firebaseEnabled});

  final bool firebaseEnabled;

  FirebaseFirestore? get _db =>
      firebaseEnabled ? FirebaseFirestore.instance : null;

  CollectionReference<Map<String, dynamic>> get _usersCol =>
      _db!.collection('users');
  CollectionReference<Map<String, dynamic>> get _examsCol =>
      _db!.collection('exams');
  CollectionReference<Map<String, dynamic>> get _batchesCol =>
      _db!.collection('batches');
  CollectionReference<Map<String, dynamic>> get _reviewsCol =>
      _db!.collection('reviews');
  CollectionReference<Map<String, dynamic>> get _resultsCol =>
      _db!.collection('student_results');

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

  Stream<List<ExamModel>> watchExams() {
    if (!firebaseEnabled || _db == null) {
      return const Stream<List<ExamModel>>.empty();
    }
    return _examsCol.orderBy('level').snapshots().map(
          (snap) =>
              snap.docs.map((d) => ExamModel.fromMap(d.id, d.data())).toList(),
        );
  }

  Stream<List<BatchModel>> watchBatches() {
    if (!firebaseEnabled || _db == null) {
      return const Stream<List<BatchModel>>.empty();
    }
    return _batchesCol.orderBy('code', descending: true).snapshots().map(
          (snap) =>
              snap.docs.map((d) => BatchModel.fromMap(d.id, d.data())).toList(),
        );
  }

  Stream<List<ReviewItemModel>> watchReviews() {
    if (!firebaseEnabled || _db == null) {
      return const Stream<List<ReviewItemModel>>.empty();
    }
    return _reviewsCol.snapshots().map(
          (snap) => snap.docs
              .map((d) => ReviewItemModel.fromMap(d.id, d.data()))
              .toList(),
        );
  }

  Stream<List<StudentResultModel>> watchStudentResults() {
    if (!firebaseEnabled || _db == null) {
      return const Stream<List<StudentResultModel>>.empty();
    }
    return _resultsCol.snapshots().map(
          (snap) => snap.docs
              .map((d) => StudentResultModel.fromMap(d.id, d.data()))
              .toList(),
        );
  }

  /// One-shot fresh fetch used by pull-to-refresh across all screens.
  Future<({
    List<ExamModel> exams,
    List<BatchModel> batches,
    List<ReviewItemModel> reviews,
    List<StudentResultModel> results,
  })> fetchAllFresh() async {
    if (!firebaseEnabled || _db == null) {
      return (
        exams: const <ExamModel>[],
        batches: const <BatchModel>[],
        reviews: const <ReviewItemModel>[],
        results: const <StudentResultModel>[],
      );
    }

    const opts = GetOptions(source: Source.serverAndCache);
    final futures = await Future.wait([
      _examsCol.orderBy('level').get(opts),
      _batchesCol.orderBy('code', descending: true).get(opts),
      _reviewsCol.get(opts),
      _resultsCol.get(opts),
    ]);

    return (
      exams: futures[0]
          .docs
          .map((d) => ExamModel.fromMap(d.id, d.data()))
          .toList(),
      batches: futures[1]
          .docs
          .map((d) => BatchModel.fromMap(d.id, d.data()))
          .toList(),
      reviews: futures[2]
          .docs
          .map((d) => ReviewItemModel.fromMap(d.id, d.data()))
          .toList(),
      results: futures[3]
          .docs
          .map((d) => StudentResultModel.fromMap(d.id, d.data()))
          .toList(),
    );
  }

  Future<void> saveExam(ExamModel exam) async {
    if (!firebaseEnabled || _db == null) return;
    await _examsCol.doc(exam.id).set(exam.toMap(), SetOptions(merge: true));
  }

  Future<void> saveBatch(BatchModel batchModel) async {
    if (!firebaseEnabled || _db == null) return;
    await _batchesCol
        .doc(batchModel.id)
        .set(batchModel.toMap(), SetOptions(merge: true));
  }

  Future<void> saveReviewItem(ReviewItemModel review) async {
    if (!firebaseEnabled || _db == null) return;
    await _reviewsCol
        .doc(review.id)
        .set(review.toMap(), SetOptions(merge: true));
  }

  Future<void> saveStudentResult(StudentResultModel result) async {
    if (!firebaseEnabled || _db == null) return;
    await _resultsCol
        .doc(result.id)
        .set(result.toMap(), SetOptions(merge: true));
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
