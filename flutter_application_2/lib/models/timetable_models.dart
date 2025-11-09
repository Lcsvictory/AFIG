// 시간표 및 성적 관련 모델

class Lecture {
  final int lectureId;
  final String subjectCode;
  final String subjectName;
  final String professorNumber;
  final String professorName;
  final String schedule; // "월10-12,화2-3" 형태
  final String classroom;
  final int credits;

  Lecture({
    required this.lectureId,
    required this.subjectCode,
    required this.subjectName,
    required this.professorNumber,
    required this.professorName,
    required this.schedule,
    required this.classroom,
    required this.credits,
  });

  factory Lecture.fromJson(Map<String, dynamic> json) {
    return Lecture(
      lectureId: json['lecture_id'] ?? 0,
      subjectCode: json['subject_code'] ?? '',
      subjectName: json['subject_name'] ?? '',
      professorNumber: json['professor_number'] ?? '',
      professorName: json['professor_name'] ?? '',
      schedule: json['schedule'] ?? '',
      classroom: json['classroom'] ?? '',
      credits: json['credits'] ?? 0,
    );
  }

  // 시간표 블록 위치 계산
  List<TimeBlock> parseSchedule() {
    List<TimeBlock> blocks = [];
    final parts = schedule.split(',');
    
    for (var part in parts) {
      // "월10-12" 형식 처리 (구버전 호환)
      var match = RegExp(r'([월화수목금])(\d+)-(\d+)').firstMatch(part.trim());
      if (match != null) {
        final dayKr = match.group(1)!;
        final startPeriod = int.parse(match.group(2)!);
        final endPeriod = int.parse(match.group(3)!);
        
        blocks.add(TimeBlock(
          dayOfWeek: _getDayIndex(dayKr),
          startHour: startPeriod,
          startMinute: 0,
          endHour: endPeriod,
          endMinute: 50, // 50분 수업 가정
        ));
        continue;
      }
      
      // "월 09:00-11:40" 형식 처리 (정밀 시간)
      match = RegExp(r'([월화수목금])\s+(\d{2}):(\d{2})-(\d{2}):(\d{2})').firstMatch(part.trim());
      if (match != null) {
        final dayKr = match.group(1)!;
        final startHour = int.parse(match.group(2)!);
        final startMinute = int.parse(match.group(3)!);
        final endHour = int.parse(match.group(4)!);
        final endMinute = int.parse(match.group(5)!);
        
        blocks.add(TimeBlock(
          dayOfWeek: _getDayIndex(dayKr),
          startHour: startHour,
          startMinute: startMinute,
          endHour: endHour,
          endMinute: endMinute,
        ));
      }
    }
    
    return blocks;
  }

  int _getDayIndex(String dayKr) {
    switch (dayKr) {
      case '월': return 0;
      case '화': return 1;
      case '수': return 2;
      case '목': return 3;
      case '금': return 4;
      default: return 0;
    }
  }
}

class TimeBlock {
  final int dayOfWeek; // 0=월, 1=화, 2=수, 3=목, 4=금
  final int startHour; // 시작 시
  final int startMinute; // 시작 분
  final int endHour; // 종료 시
  final int endMinute; // 종료 분

  TimeBlock({
    required this.dayOfWeek,
    required this.startHour,
    required this.startMinute,
    required this.endHour,
    required this.endMinute,
  });

  // 구버전 호환을 위한 getter
  int get startPeriod => startHour;
  int get endPeriod => endHour;

  // 시간을 소수점으로 변환 (예: 12:35 → 12.583)
  double get startTime => startHour + (startMinute / 60.0);
  double get endTime => endHour + (endMinute / 60.0);
}

class LectureDetail {
  final LectureInfo lecture;
  final ProfessorInfo professor;
  final List<Assignment> assignments;
  final List<CourseMaterial> materials;

  LectureDetail({
    required this.lecture,
    required this.professor,
    required this.assignments,
    required this.materials,
  });

  factory LectureDetail.fromJson(Map<String, dynamic> json) {
    return LectureDetail(
      lecture: LectureInfo.fromJson(json['lecture'] ?? {}),
      professor: ProfessorInfo.fromJson(json['professor'] ?? {}),
      assignments: (json['assignments'] as List? ?? [])
          .map((a) => Assignment.fromJson(a))
          .toList(),
      materials: (json['materials'] as List? ?? [])
          .map((m) => CourseMaterial.fromJson(m))
          .toList(),
    );
  }
}

class LectureInfo {
  final String subjectName;
  final String schedule;
  final String classroom;

  LectureInfo({
    required this.subjectName,
    required this.schedule,
    required this.classroom,
  });

  factory LectureInfo.fromJson(Map<String, dynamic> json) {
    return LectureInfo(
      subjectName: json['subject_name'] ?? '',
      schedule: json['schedule'] ?? '',
      classroom: json['classroom'] ?? '',
    );
  }
}

class ProfessorInfo {
  final String name;
  final String email;
  final String phone;
  final String office;

  ProfessorInfo({
    required this.name,
    required this.email,
    required this.phone,
    required this.office,
  });

  factory ProfessorInfo.fromJson(Map<String, dynamic> json) {
    return ProfessorInfo(
      name: json['name'] ?? '',
      email: json['email'] ?? '',
      phone: json['phone'] ?? '',
      office: json['office'] ?? '',
    );
  }
}

class Assignment {
  final int id;
  final String title;
  final String description;
  final DateTime dueDate;
  final DateTime createdAt; // 과제 생성일
  final String status; // "미제출", "제출완료", "지각제출"
  final DateTime? submittedAt;
  final int? submissionId; // 제출 내역 ID (수정 시 사용)

  Assignment({
    required this.id,
    required this.title,
    required this.description,
    required this.dueDate,
    required this.createdAt,
    required this.status,
    this.submittedAt,
    this.submissionId,
  });

  factory Assignment.fromJson(Map<String, dynamic> json) {
    return Assignment(
      id: json['id'] ?? 0,
      title: json['title'] ?? '',
      description: json['description'] ?? '',
      dueDate: json['due_date'] != null
          ? DateTime.parse(json['due_date'])
          : DateTime.now(),
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'])
          : DateTime.now(),
      status: json['status'] ?? '미제출',
      submittedAt: json['submitted_at'] != null
          ? DateTime.parse(json['submitted_at'])
          : null,
      submissionId: json['submission_id'],
    );
  }

  String getFormattedDueDate() {
    return '${dueDate.year}/${dueDate.month.toString().padLeft(2, '0')}/${dueDate.day.toString().padLeft(2, '0')} ${dueDate.hour.toString().padLeft(2, '0')}:${dueDate.minute.toString().padLeft(2, '0')}';
  }
}

class CourseMaterial {
  final String id; // "1_0", "2_0" 형태의 문자열 ID
  final String filename;
  final String fileUrl;
  final DateTime uploadedAt;
  final int? assignmentId; // 과제 ID (과제와 연결된 참고자료인 경우)

  CourseMaterial({
    required this.id,
    required this.filename,
    required this.fileUrl,
    required this.uploadedAt,
    this.assignmentId,
  });

  factory CourseMaterial.fromJson(Map<String, dynamic> json) {
    return CourseMaterial(
      id: json['id']?.toString() ?? '0',
      filename: json['filename'] ?? '',
      fileUrl: json['file_url'] ?? '',
      uploadedAt: json['uploaded_at'] != null
          ? DateTime.parse(json['uploaded_at'])
          : DateTime.now(),
      assignmentId: json['assignment_id'],
    );
  }
}

// 제출된 파일 모델
class SubmissionFile {
  final int id;
  final String filename;
  final String fileUrl;
  final String? filePath; // 삭제 시 필요

  SubmissionFile({
    required this.id,
    required this.filename,
    required this.fileUrl,
    this.filePath,
  });

  factory SubmissionFile.fromJson(Map<String, dynamic> json) {
    return SubmissionFile(
      id: json['id'] ?? 0,
      filename: json['filename'] ?? '',
      fileUrl: json['file_url'] ?? '',
      filePath: json['file_path'],
    );
  }
}

// 제출 정보 모델
class Submission {
  final int submissionId;
  final String description;
  final List<SubmissionFile> files;
  final DateTime submittedAt;
  final String status;

  Submission({
    required this.submissionId,
    required this.description,
    required this.files,
    required this.submittedAt,
    required this.status,
  });

  factory Submission.fromJson(Map<String, dynamic> json) {
    List<SubmissionFile> fileList = [];
    if (json['files'] != null) {
      fileList = (json['files'] as List)
          .map((file) => SubmissionFile.fromJson(file))
          .toList();
    }

    return Submission(
      submissionId: json['submission_id'] ?? 0,
      description: json['description'] ?? '',
      files: fileList,
      submittedAt: json['submitted_at'] != null
          ? DateTime.parse(json['submitted_at'])
          : DateTime.now(),
      status: json['status'] ?? '미제출',
    );
  }
}

// 성적 관련 모델
class GradeData {
  final List<SemesterGrade> semesters;
  final GradeSummary totalSummary;

  GradeData({
    required this.semesters,
    required this.totalSummary,
  });

  // summary getter 추가
  GradeSummary get summary => totalSummary;
  
  // 전체 취득학점 (모든 학기의 이수학점 합계)
  double get totalEarnedCredits {
    return semesters.fold(0.0, (sum, semester) => sum + semester.completedCredits);
  }
  
  // 전체 신청학점 (모든 학기의 신청학점 합계)
  double get totalAppliedCredits {
    return semesters.fold(0.0, (sum, semester) => sum + semester.totalCredits);
  }
  
  // 전체 백분율: P/NP 과목을 제외한 전체 평균 백분율
  double get totalPercentage {
    // 모든 학기의 모든 과목 중 백분율이 있는 것만 추출
    final allCoursesWithPercentile = semesters
        .expand((semester) => semester.courses)
        .where((course) => course.percentile != null)
        .toList();
    
    if (allCoursesWithPercentile.isEmpty) return 0.0;
    
    final sumPercentile = allCoursesWithPercentile
        .fold(0.0, (sum, course) => sum + course.percentile!);
    
    return sumPercentile / allCoursesWithPercentile.length;
  }

  factory GradeData.fromJson(Map<String, dynamic> json) {
    return GradeData(
      semesters: (json['semesters'] as List? ?? [])
          .map((s) => SemesterGrade.fromJson(s))
          .toList(),
      totalSummary: GradeSummary.fromJson(json['total_summary'] ?? {}),
    );
  }
}

class SemesterGrade {
  final int year;
  final String semester;
  final List<Course> courses;
  final CourseSummary summary;

  SemesterGrade({
    required this.year,
    required this.semester,
    required this.courses,
    required this.summary,
  });

  // gpa getter 추가
  double get gpa => summary.gpa;
  
  // 학기 요약 정보 getter 추가
  double get totalCredits => summary.totalCredits; // 신청 학점
  
  // 이수 학점: 성적이 부여된 과목만 계산 (P/NP 과목 중 NP는 제외)
  double get completedCredits {
    return courses
        .where((course) => 
            course.grade.isNotEmpty && 
            course.grade != 'NP' && 
            course.grade != 'F')
        .fold(0.0, (sum, course) => sum + course.credits);
  }
  
  // 백분율: P/NP 과목을 제외하고 재계산
  double get percentage {
    final gradesWithPercentile = courses
        .where((course) => course.percentile != null)
        .toList();
    
    if (gradesWithPercentile.isEmpty) return 0.0;
    
    final sumPercentile = gradesWithPercentile
        .fold(0.0, (sum, course) => sum + course.percentile!);
    
    return sumPercentile / gradesWithPercentile.length;
  }

  factory SemesterGrade.fromJson(Map<String, dynamic> json) {
    return SemesterGrade(
      year: json['year'] ?? 0,
      semester: json['semester'] ?? '',
      courses: (json['courses'] as List? ?? [])
          .map((c) => Course.fromJson(c))
          .toList(),
      summary: CourseSummary.fromJson(json['summary'] ?? {}),
    );
  }
}

class Course {
  final String subjectName;
  final String subjectType; // "전공", "교양"
  final int credits;
  final String grade; // "A+", "P", "F" 등
  final double? gradePoint;
  final double? percentile; // 백분율 필드 추가

  Course({
    required this.subjectName,
    required this.subjectType,
    required this.credits,
    required this.grade,
    this.gradePoint,
    this.percentile,
  });

  // isElective getter 추가 (교양 여부)
  bool get isElective => subjectType == '교양';

  factory Course.fromJson(Map<String, dynamic> json) {
    return Course(
      subjectName: json['subject_name'] ?? '',
      subjectType: json['subject_type'] ?? '교양',
      credits: json['credits'] ?? 0,
      grade: json['grade'] ?? '',
      gradePoint: json['grade_point'] != null 
          ? (json['grade_point'] as num).toDouble() 
          : null,
      percentile: json['percentile'] != null
          ? (json['percentile'] as num).toDouble()
          : null,
    );
  }
}

class CourseSummary {
  final double totalCredits;
  final double earnedCredits;
  final double percentage;
  final double gpa;

  CourseSummary({
    required this.totalCredits,
    required this.earnedCredits,
    required this.percentage,
    required this.gpa,
  });

  factory CourseSummary.fromJson(Map<String, dynamic> json) {
    return CourseSummary(
      totalCredits: (json['total_credits'] as num?)?.toDouble() ?? 0.0,
      earnedCredits: (json['earned_credits'] as num?)?.toDouble() ?? 0.0,
      percentage: (json['percentage'] as num?)?.toDouble() ?? 0.0,
      gpa: (json['gpa'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class GradeSummary {
  final int majorCredits;
  final int generalCredits;
  final int totalCredits;
  final int requiredCredits;
  final int requiredMajor;
  final int requiredGeneral;
  final double overallGpa;
  final String degreeType; // "2년제", "3년제"

  GradeSummary({
    required this.majorCredits,
    required this.generalCredits,
    required this.totalCredits,
    required this.requiredCredits,
    required this.requiredMajor,
    required this.requiredGeneral,
    required this.overallGpa,
    required this.degreeType,
  });

  // 졸업 학점 계산기에서 사용하는 getter들
  int get electiveCredits => generalCredits; // 교양 학점
  int get requiredElectiveCredits => requiredGeneral; // 필요한 교양 학점
  int get requiredMajorCredits => requiredMajor; // 필요한 전공 학점
  int get requiredTotalCredits => requiredCredits; // 필요한 총 학점
  double get overallGPA => overallGpa; // 전체 평점 (대문자 표기)
  double get percentage => (totalCredits / requiredTotalCredits * 100); // 백분율
  bool get isGraduationReady => 
      electiveCredits >= requiredElectiveCredits &&
      majorCredits >= requiredMajorCredits &&
      totalCredits >= requiredTotalCredits;

  factory GradeSummary.fromJson(Map<String, dynamic> json) {
    return GradeSummary(
      majorCredits: json['major_credits'] ?? 0,
      generalCredits: json['general_credits'] ?? 0,
      totalCredits: json['total_credits'] ?? 0,
      requiredCredits: json['required_credits'] ?? 0,
      requiredMajor: json['required_major'] ?? 0,
      requiredGeneral: json['required_general'] ?? 0,
      overallGpa: (json['overall_gpa'] as num?)?.toDouble() ?? 0.0,
      degreeType: json['degree_type'] ?? '3년제',
    );
  }
}
