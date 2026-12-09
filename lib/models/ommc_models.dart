import 'package:cloud_firestore/cloud_firestore.dart';

class UserProfile {
  const UserProfile({
    required this.uid,
    required this.name,
    required this.email,
    required this.role,
    required this.initials,
  });

  final String uid;
  final String name;
  final String email;
  final String role;
  final String initials;

  factory UserProfile.fromMap(String uid, Map<String, dynamic> map) {
    final name = (map['name'] as String?) ?? 'Camila Araújo';
    return UserProfile(
      uid: uid,
      name: name,
      email: (map['email'] as String?) ?? '',
      role: (map['role'] as String?) ?? 'Comissão OMMC',
      initials: (map['initials'] as String?) ?? _computeInitials(name),
    );
  }

  Map<String, dynamic> toMap() => {
        'name': name,
        'email': email,
        'role': role,
        'initials': initials,
      };

  static String _computeInitials(String fullName) {
    final parts = fullName.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return 'OM';
    if (parts.length == 1) return parts.first.substring(0, parts.first.length >= 2 ? 2 : 1).toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }
}

class ExamModel {
  const ExamModel({
    required this.id,
    required this.title,
    required this.level,
    required this.audience,
    required this.applicationDate,
    required this.totalQuestions,
    required this.optionsCount,
    required this.identificationType,
    required this.pointsPerCorrect,
    required this.readCount,
    required this.expectedCount,
    required this.pendingReviewCount,
    required this.officialAnswers,
    this.updatedAt,
  });

  final String id;
  final String title;
  final int level; // 1, 2, or 3
  final String audience;
  final String applicationDate;
  final int totalQuestions;
  final int optionsCount;
  final String identificationType;
  final double pointsPerCorrect;
  final int readCount;
  final int expectedCount;
  final int pendingReviewCount;
  final Map<int, String> officialAnswers;
  final DateTime? updatedAt;

  String get levelLabel => 'Nível $level';

  double get progress => expectedCount > 0 ? (readCount / expectedCount).clamp(0.0, 1.0) : 0.0;

  ExamModel copyWith({
    String? id,
    String? title,
    int? level,
    String? audience,
    String? applicationDate,
    int? totalQuestions,
    int? optionsCount,
    String? identificationType,
    double? pointsPerCorrect,
    int? readCount,
    int? expectedCount,
    int? pendingReviewCount,
    Map<int, String>? officialAnswers,
    DateTime? updatedAt,
  }) {
    return ExamModel(
      id: id ?? this.id,
      title: title ?? this.title,
      level: level ?? this.level,
      audience: audience ?? this.audience,
      applicationDate: applicationDate ?? this.applicationDate,
      totalQuestions: totalQuestions ?? this.totalQuestions,
      optionsCount: optionsCount ?? this.optionsCount,
      identificationType: identificationType ?? this.identificationType,
      pointsPerCorrect: pointsPerCorrect ?? this.pointsPerCorrect,
      readCount: readCount ?? this.readCount,
      expectedCount: expectedCount ?? this.expectedCount,
      pendingReviewCount: pendingReviewCount ?? this.pendingReviewCount,
      officialAnswers: officialAnswers ?? this.officialAnswers,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toMap() => {
        'title': title,
        'level': level,
        'audience': audience,
        'applicationDate': applicationDate,
        'totalQuestions': totalQuestions,
        'optionsCount': optionsCount,
        'identificationType': identificationType,
        'pointsPerCorrect': pointsPerCorrect,
        'readCount': readCount,
        'expectedCount': expectedCount,
        'pendingReviewCount': pendingReviewCount,
        'officialAnswers': officialAnswers.map((k, v) => MapEntry(k.toString(), v)),
        'updatedAt': FieldValue.serverTimestamp(),
      };

  factory ExamModel.fromMap(String id, Map<String, dynamic> map) {
    final rawAnswers = (map['officialAnswers'] as Map<String, dynamic>?) ?? {};
    final parsedAnswers = <int, String>{};
    for (final entry in rawAnswers.entries) {
      final key = int.tryParse(entry.key);
      if (key != null && entry.value is String) {
        parsedAnswers[key] = entry.value as String;
      }
    }
    final ts = map['updatedAt'];
    return ExamModel(
      id: id,
      title: (map['title'] as String?) ?? '',
      level: (map['level'] as num?)?.toInt() ?? 1,
      audience: (map['audience'] as String?) ?? '',
      applicationDate: (map['applicationDate'] as String?) ?? '22/08/2026',
      totalQuestions: (map['totalQuestions'] as num?)?.toInt() ?? 20,
      optionsCount: (map['optionsCount'] as num?)?.toInt() ?? 5,
      identificationType: (map['identificationType'] as String?) ?? 'QR Code por estudante',
      pointsPerCorrect: (map['pointsPerCorrect'] as num?)?.toDouble() ?? 1.0,
      readCount: (map['readCount'] as num?)?.toInt() ?? 0,
      expectedCount: (map['expectedCount'] as num?)?.toInt() ?? 400,
      pendingReviewCount: (map['pendingReviewCount'] as num?)?.toInt() ?? 0,
      officialAnswers: parsedAnswers,
      updatedAt: ts is Timestamp ? ts.toDate() : null,
    );
  }
}

enum BatchStatus { pendente, corrigido, qrIlegivel, processando }

class BatchModel {
  const BatchModel({
    required this.id,
    required this.code,
    required this.school,
    required this.level,
    required this.cardsCount,
    required this.processedCount,
    required this.ambiguousCount,
    required this.qrErrorsCount,
    required this.accuracyPercent,
    required this.status,
    this.createdAt,
  });

  final String id;
  final String code;
  final String school;
  final int level;
  final int cardsCount;
  final int processedCount;
  final int ambiguousCount;
  final int qrErrorsCount;
  final double accuracyPercent;
  final BatchStatus status;
  final DateTime? createdAt;

  String get schoolAndLevel => '$school — Nível $level';

  String get statusLabel => switch (status) {
        BatchStatus.pendente => 'Pendente',
        BatchStatus.corrigido => 'Corrigido',
        BatchStatus.qrIlegivel => 'QR ilegível',
        BatchStatus.processando => 'Processando',
      };

  String get actionLabel => switch (status) {
        BatchStatus.pendente => 'Revisar',
        BatchStatus.corrigido => 'Detalhes',
        BatchStatus.qrIlegivel => 'Associar',
        BatchStatus.processando => 'Acompanhar',
      };

  BatchModel copyWith({
    String? id,
    String? code,
    String? school,
    int? level,
    int? cardsCount,
    int? processedCount,
    int? ambiguousCount,
    int? qrErrorsCount,
    double? accuracyPercent,
    BatchStatus? status,
    DateTime? createdAt,
  }) {
    return BatchModel(
      id: id ?? this.id,
      code: code ?? this.code,
      school: school ?? this.school,
      level: level ?? this.level,
      cardsCount: cardsCount ?? this.cardsCount,
      processedCount: processedCount ?? this.processedCount,
      ambiguousCount: ambiguousCount ?? this.ambiguousCount,
      qrErrorsCount: qrErrorsCount ?? this.qrErrorsCount,
      accuracyPercent: accuracyPercent ?? this.accuracyPercent,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toMap() => {
        'code': code,
        'school': school,
        'level': level,
        'cardsCount': cardsCount,
        'processedCount': processedCount,
        'ambiguousCount': ambiguousCount,
        'qrErrorsCount': qrErrorsCount,
        'accuracyPercent': accuracyPercent,
        'status': status.name,
        'createdAt': FieldValue.serverTimestamp(),
      };

  factory BatchModel.fromMap(String id, Map<String, dynamic> map) {
    final statusName = (map['status'] as String?) ?? 'pendente';
    final status = BatchStatus.values.firstWhere(
      (s) => s.name == statusName,
      orElse: () => BatchStatus.pendente,
    );
    final ts = map['createdAt'];
    return BatchModel(
      id: id,
      code: (map['code'] as String?) ?? '#LOT-000',
      school: (map['school'] as String?) ?? '',
      level: (map['level'] as num?)?.toInt() ?? 1,
      cardsCount: (map['cardsCount'] as num?)?.toInt() ?? 0,
      processedCount: (map['processedCount'] as num?)?.toInt() ?? 0,
      ambiguousCount: (map['ambiguousCount'] as num?)?.toInt() ?? 0,
      qrErrorsCount: (map['qrErrorsCount'] as num?)?.toInt() ?? 0,
      accuracyPercent: (map['accuracyPercent'] as num?)?.toDouble() ?? 0.0,
      status: status,
      createdAt: ts is Timestamp ? ts.toDate() : null,
    );
  }
}

enum ReviewIssueType { rasura, emBranco }

class BubbleRowCrop {
  const BubbleRowCrop({
    required this.questionNumber,
    required this.markedLetters,
    this.ambiguousLetters = const [],
    this.isHighlighted = false,
  });

  final int questionNumber;
  final List<String> markedLetters;
  final List<String> ambiguousLetters;
  final bool isHighlighted;

  Map<String, dynamic> toMap() => {
        'questionNumber': questionNumber,
        'markedLetters': markedLetters,
        'ambiguousLetters': ambiguousLetters,
        'isHighlighted': isHighlighted,
      };

  factory BubbleRowCrop.fromMap(Map<String, dynamic> map) {
    return BubbleRowCrop(
      questionNumber: (map['questionNumber'] as num?)?.toInt() ?? 1,
      markedLetters: List<String>.from((map['markedLetters'] as List?) ?? const []),
      ambiguousLetters: List<String>.from((map['ambiguousLetters'] as List?) ?? const []),
      isHighlighted: (map['isHighlighted'] as bool?) ?? false,
    );
  }
}

class ReviewItemModel {
  const ReviewItemModel({
    required this.id,
    required this.studentName,
    required this.school,
    required this.level,
    required this.qrCode,
    required this.batchCode,
    required this.questionNumber,
    required this.issueType,
    required this.confidencePercent,
    required this.alertLabel,
    required this.yoloDetectionSummary,
    required this.officialAnswer,
    required this.suggestedAnswer,
    required this.cropRows,
    this.resolved = false,
    this.finalAnswer,
    this.createdAt,
  });

  final String id;
  final String studentName;
  final String school;
  final int level;
  final String qrCode;
  final String batchCode;
  final int questionNumber;
  final ReviewIssueType issueType;
  final int confidencePercent;
  final String alertLabel;
  final String yoloDetectionSummary;
  final String officialAnswer;
  final String suggestedAnswer;
  final List<BubbleRowCrop> cropRows;
  final bool resolved;
  final String? finalAnswer;
  final DateTime? createdAt;

  String get formattedQuestion => 'Q${questionNumber.toString().padLeft(2, '0')}';

  String get issueLabel => issueType == ReviewIssueType.rasura ? 'Rasura' : 'Em branco';

  ReviewItemModel copyWith({
    bool? resolved,
    String? finalAnswer,
  }) {
    return ReviewItemModel(
      id: id,
      studentName: studentName,
      school: school,
      level: level,
      qrCode: qrCode,
      batchCode: batchCode,
      questionNumber: questionNumber,
      issueType: issueType,
      confidencePercent: confidencePercent,
      alertLabel: alertLabel,
      yoloDetectionSummary: yoloDetectionSummary,
      officialAnswer: officialAnswer,
      suggestedAnswer: suggestedAnswer,
      cropRows: cropRows,
      resolved: resolved ?? this.resolved,
      finalAnswer: finalAnswer ?? this.finalAnswer,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toMap() => {
        'studentName': studentName,
        'school': school,
        'level': level,
        'qrCode': qrCode,
        'batchCode': batchCode,
        'questionNumber': questionNumber,
        'issueType': issueType.name,
        'confidencePercent': confidencePercent,
        'alertLabel': alertLabel,
        'yoloDetectionSummary': yoloDetectionSummary,
        'officialAnswer': officialAnswer,
        'suggestedAnswer': suggestedAnswer,
        'cropRows': cropRows.map((r) => r.toMap()).toList(),
        'resolved': resolved,
        'finalAnswer': finalAnswer,
        'createdAt': createdAt != null
            ? Timestamp.fromDate(createdAt!)
            : FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      };

  factory ReviewItemModel.fromMap(String id, Map<String, dynamic> map) {
    final typeName = (map['issueType'] as String?) ?? 'rasura';
    final rawRows = (map['cropRows'] as List?) ?? const [];
    final ts = map['createdAt'] ?? map['updatedAt'];
    return ReviewItemModel(
      id: id,
      studentName: (map['studentName'] as String?) ?? '',
      school: (map['school'] as String?) ?? '',
      level: (map['level'] as num?)?.toInt() ?? 2,
      qrCode: (map['qrCode'] as String?) ?? '',
      batchCode: (map['batchCode'] as String?) ?? '',
      questionNumber: (map['questionNumber'] as num?)?.toInt() ?? 1,
      issueType: typeName == 'emBranco' ? ReviewIssueType.emBranco : ReviewIssueType.rasura,
      confidencePercent: (map['confidencePercent'] as num?)?.toInt() ?? 0,
      alertLabel: (map['alertLabel'] as String?) ?? 'Dupla marcação detectada',
      yoloDetectionSummary: (map['yoloDetectionSummary'] as String?) ?? '',
      officialAnswer: (map['officialAnswer'] as String?) ?? 'A',
      suggestedAnswer: (map['suggestedAnswer'] as String?) ?? 'A',
      cropRows: rawRows
          .whereType<Map<String, dynamic>>()
          .map(BubbleRowCrop.fromMap)
          .toList(),
      resolved: (map['resolved'] as bool?) ?? false,
      finalAnswer: map['finalAnswer'] as String?,
      createdAt: ts is Timestamp ? ts.toDate() : null,
    );
  }
}

class QuestionComparison {
  const QuestionComparison({
    required this.questionNumber,
    required this.marked,
    required this.official,
  });

  final int questionNumber;
  final String marked; // 'A'..'E' or '-' for blank
  final String official;

  bool get isCorrect => marked == official;
  bool get isBlank => marked == '-' || marked.isEmpty;
  String get formattedNumber => 'Q${questionNumber.toString().padLeft(2, '0')}';

  Map<String, dynamic> toMap() => {
        'questionNumber': questionNumber,
        'marked': marked,
        'official': official,
      };

  factory QuestionComparison.fromMap(Map<String, dynamic> map) {
    return QuestionComparison(
      questionNumber: (map['questionNumber'] as num?)?.toInt() ?? 1,
      marked: (map['marked'] as String?) ?? '-',
      official: (map['official'] as String?) ?? 'A',
    );
  }
}

class StudentResultModel {
  const StudentResultModel({
    required this.id,
    required this.studentName,
    required this.school,
    required this.grade,
    required this.level,
    required this.qrCode,
    required this.batchCode,
    required this.correctCount,
    required this.errorCount,
    required this.blankCount,
    required this.score,
    required this.maxScore,
    required this.answers,
    this.createdAt,
  });

  final String id;
  final String studentName;
  final String school;
  final String grade;
  final int level;
  final String qrCode;
  final String batchCode;
  final int correctCount;
  final int errorCount;
  final int blankCount;
  final double score;
  final int maxScore;
  final List<QuestionComparison> answers;
  final DateTime? createdAt;

  double get accuracyPercent => maxScore > 0 ? (correctCount / maxScore) * 100.0 : 0.0;

  String get formattedScore => score.toStringAsFixed(1).replaceAll('.', ',');
  String get formattedAccuracy => '${accuracyPercent.toStringAsFixed(1).replaceAll('.', ',')}%';

  Map<String, dynamic> toMap() => {
        'studentName': studentName,
        'school': school,
        'grade': grade,
        'level': level,
        'qrCode': qrCode,
        'batchCode': batchCode,
        'correctCount': correctCount,
        'errorCount': errorCount,
        'blankCount': blankCount,
        'score': score,
        'maxScore': maxScore,
        'answers': answers.map((a) => a.toMap()).toList(),
        'createdAt': createdAt != null
            ? Timestamp.fromDate(createdAt!)
            : FieldValue.serverTimestamp(),
      };

  factory StudentResultModel.fromMap(String id, Map<String, dynamic> map) {
    final rawAnswers = (map['answers'] as List?) ?? const [];
    final ts = map['createdAt'];
    return StudentResultModel(
      id: id,
      studentName: (map['studentName'] as String?) ?? '',
      school: (map['school'] as String?) ?? '',
      grade: (map['grade'] as String?) ?? '',
      level: (map['level'] as num?)?.toInt() ?? 2,
      qrCode: (map['qrCode'] as String?) ?? '',
      batchCode: (map['batchCode'] as String?) ?? '',
      correctCount: (map['correctCount'] as num?)?.toInt() ?? 0,
      errorCount: (map['errorCount'] as num?)?.toInt() ?? 0,
      blankCount: (map['blankCount'] as num?)?.toInt() ?? 0,
      score: (map['score'] as num?)?.toDouble() ?? 0.0,
      maxScore: (map['maxScore'] as num?)?.toInt() ?? 20,
      answers: rawAnswers
          .whereType<Map<String, dynamic>>()
          .map(QuestionComparison.fromMap)
          .toList(),
      createdAt: ts is Timestamp ? ts.toDate() : null,
    );
  }
}
