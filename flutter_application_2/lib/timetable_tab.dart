import 'package:flutter/material.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'models/timetable_models.dart';
import 'utils/storage.dart';
import 'lecture_detail_page.dart';
import 'graduation_calc_page.dart';

class TimetableTab extends StatefulWidget {
  const TimetableTab({super.key});

  @override
  State<TimetableTab> createState() => _TimetableTabState();
}

class _TimetableTabState extends State<TimetableTab> {
  final String _baseUrl = 'http://lcsvictory.cloud:5250';
  List<Lecture> _lectures = [];
  bool _isLoading = true;
  late int _currentYear;
  late String _currentSemester;
  
  // 학점 정보
  GradeSummary? _gradeSummary;
  bool _isLoadingGrade = false;
  
  // 과제 정보 (lectureId -> 미제출 과제 개수)
  Map<int, int> _pendingAssignmentCounts = {};

  @override
  void initState() {
    super.initState();
    _initializeSemester();
    _loadTimetable();
    _loadGradeSummary();
  }

  // 현재 날짜를 기반으로 학년도와 학기 자동 판단
  void _initializeSemester() {
    final now = DateTime.now();
    _currentYear = now.year;
    
    // 3월~7월: 1학기, 8월~12월: 2학기, 1월~2월: 전년도 2학기
    if (now.month >= 3 && now.month <= 7) {
      _currentSemester = '1';
    } else if (now.month >= 8 && now.month <= 12) {
      _currentSemester = '2';
    } else {
      // 1~2월은 전년도 2학기
      _currentYear = now.year - 1;
      _currentSemester = '2';
    }
  }

  Future<void> _loadTimetable() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final accessToken = await secureStorage.read(key: accessTokenKey);
      if (accessToken == null) {
        if (mounted) {
          Navigator.of(context).pushReplacementNamed('/login');
        }
        return;
      }

      final response = await http.get(
        Uri.parse('$_baseUrl/student/timetable?year=$_currentYear&semester=$_currentSemester'),
        headers: {
          'Authorization': 'Bearer $accessToken',
          'Content-Type': 'application/json',
        },
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = jsonDecode(utf8.decode(response.bodyBytes));
        
        // 서버 응답이 직접 배열로 오는 경우
        List<Lecture> lectures;
        if (data is List) {
          lectures = data.map((l) => Lecture.fromJson(l)).toList();
        } else {
          // 객체로 감싸진 경우
          lectures = (data['lectures'] as List)
              .map((l) => Lecture.fromJson(l))
              .toList();
        }

        if (mounted) {
          setState(() {
            _lectures = lectures;
            _isLoading = false;
          });
          // 시간표 로드 후 과제 정보 로드
          _loadPendingAssignments();
        }
      }
    } catch (e) {
      print('시간표 로드 에러: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  // 각 강의의 미제출 과제 개수 로드
  Future<void> _loadPendingAssignments() async {
    try {
      final accessToken = await secureStorage.read(key: accessTokenKey);
      if (accessToken == null) return;

      print('=== 과제 정보 로드 시작 ===');
      print('강의 수: ${_lectures.length}');

      for (final lecture in _lectures) {
        print('\n강의: ${lecture.subjectName} (ID: ${lecture.lectureId})');
        
        final response = await http.get(
          Uri.parse('$_baseUrl/student/lectures/${lecture.lectureId}/assignments'),
          headers: {
            'Authorization': 'Bearer $accessToken',
            'Content-Type': 'application/json',
          },
        ).timeout(const Duration(seconds: 10));

        print('응답 코드: ${response.statusCode}');

        if (response.statusCode == 200) {
          final data = jsonDecode(utf8.decode(response.bodyBytes));
          print('응답 데이터: $data');
          
          final assignments = (data['assignments'] as List)
              .map((a) => Assignment.fromJson(a))
              .toList();

          print('전체 과제 수: ${assignments.length}');

          // 미래 마감일 + 미제출 과제 개수
          final now = DateTime.now();
          print('현재 시간: $now');
          
          for (final assignment in assignments) {
            print('  - ${assignment.title}: 상태=${assignment.status}, 마감일=${assignment.dueDate}, 마감일 > 현재=${assignment.dueDate.isAfter(now)}');
          }
          
          final pendingCount = assignments.where((a) => 
            a.status == '미제출' && a.dueDate.isAfter(now)
          ).length;

          print('미제출 과제 수: $pendingCount');

          if (mounted) {
            setState(() {
              _pendingAssignmentCounts[lecture.lectureId] = pendingCount;
            });
            print('_pendingAssignmentCounts 업데이트: ${_pendingAssignmentCounts[lecture.lectureId]}');
          }
        }
      }
      
      print('\n=== 최종 _pendingAssignmentCounts ===');
      print(_pendingAssignmentCounts);
    } catch (e) {
      print('과제 정보 로드 에러: $e');
    }
  }

  Future<void> _loadGradeSummary() async {
    setState(() {
      _isLoadingGrade = true;
    });

    try {
      final accessToken = await secureStorage.read(key: accessTokenKey);
      if (accessToken == null) return;

      final response = await http.get(
        Uri.parse('$_baseUrl/student/grades'),
        headers: {
          'Authorization': 'Bearer $accessToken',
          'Content-Type': 'application/json',
        },
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = jsonDecode(utf8.decode(response.bodyBytes));
        final gradeData = GradeData.fromJson(data);

        if (mounted) {
          setState(() {
            _gradeSummary = gradeData.summary;
            _isLoadingGrade = false;
          });
        }
      }
    } catch (e) {
      print('학점 로드 에러: $e');
      if (mounted) {
        setState(() {
          _isLoadingGrade = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: () async {
                await _loadTimetable();
                await _loadGradeSummary();
              },
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                child: Column(
                  children: [
                    _buildTimetable(),
                    _buildGraduationCalcButton(),
                  ],
                ),
              ),
            ),
    );
  }

  // 시간표 그리드
  Widget _buildTimetable() {
    const days = ['월', '화', '수', '목', '금'];
    const startHour = 9;
    const endHour = 19; // 7시(19시)까지
    const totalHours = endHour - startHour;

    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        children: [
          // 헤더 (요일)
          Row(
            children: [
              const SizedBox(width: 40), // 시간 열 너비
                ...days.map((day) => Expanded(
                      child: Container(
                        height: 40,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          border: Border(
                            bottom: BorderSide(color: Colors.grey.shade300),
                          ),
                        ),
                        child: Text(
                          day,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    )),
              ],
            ),
            // 시간표 영역
            SizedBox(
              height: totalHours * 60.0, // 각 시간당 60px
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 시간 표시 열
                  _buildTimeColumn(startHour, endHour),
                  // 각 요일별 강의 표시
                  ...List.generate(5, (dayIndex) {
                    return Expanded(
                      child: _buildDayColumn(dayIndex, startHour, endHour),
                    );
                  }),
                ],
              ),
            ),
          ],
        ),
      );
  }

  // 시간 표시 열
  Widget _buildTimeColumn(int startHour, int endHour) {
    return SizedBox(
      width: 40,
      child: Stack(
        children: List.generate(endHour - startHour, (index) {
          final hour = startHour + index;
          return Positioned(
            top: index * 60.0,
            left: 0,
            right: 0,
            height: 60,
            child: Container(
              alignment: Alignment.topCenter,
              padding: const EdgeInsets.only(top: 4),
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(color: Colors.grey.shade300),
                ),
              ),
              child: Text(
                '$hour',
                style: const TextStyle(
                  fontSize: 12,
                  color: Colors.black54,
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  // 각 요일의 강의 칸
  Widget _buildDayColumn(int dayIndex, int startHour, int endHour) {
    final dayLectures = _lectures.where((lecture) {
      final blocks = lecture.parseSchedule();
      return blocks.any((block) => block.dayOfWeek == dayIndex);
    }).toList();

    return Container(
      decoration: BoxDecoration(
        border: Border(
          left: BorderSide(color: Colors.grey.shade300, width: 0.5),
          right: dayIndex == 4
              ? BorderSide(color: Colors.grey.shade300, width: 0.5)
              : BorderSide.none,
        ),
      ),
      child: Stack(
        children: [
          // 시간 구분선
          ...List.generate(endHour - startHour, (index) {
            return Positioned(
              top: index * 60.0,
              left: 0,
              right: 0,
              child: Container(
                height: 1,
                color: Colors.grey.shade300,
              ),
            );
          }),
          // 강의 블록들
          ...dayLectures.expand((lecture) {
            final blocks = lecture.parseSchedule();
            return blocks
                .where((block) => block.dayOfWeek == dayIndex)
                .map((block) => _buildLectureBlock(lecture, block, startHour, endHour));
          }),
        ],
      ),
    );
  }

  // 강의 블록
  Widget _buildLectureBlock(
    Lecture lecture,
    TimeBlock block,
    int startHour,
    int endHour,
  ) {
    final totalHours = (endHour - startHour).toDouble();
    
    // 시작 위치 계산 (9시 = 0%, 19시 = 100%)
    final startOffset = (block.startTime - startHour) / totalHours;
    final endOffset = (block.endTime - startHour) / totalHours;
    final height = endOffset - startOffset;
    
    // 미제출 과제가 있는지 확인
    final hasPendingAssignment = _pendingAssignmentCounts.containsKey(lecture.lectureId) && 
                                  _pendingAssignmentCounts[lecture.lectureId]! > 0;
    
    print('강의 블록: ${lecture.subjectName} (ID: ${lecture.lectureId}), 미제출 과제: $_pendingAssignmentCounts[${lecture.lectureId}], hasPendingAssignment: $hasPendingAssignment');

    return Positioned(
      top: startOffset * (totalHours * 60.0),
      left: 2,
      right: 2,
      height: height * (totalHours * 60.0),
      child: Material(
        color: Colors.grey.shade600,
        borderRadius: BorderRadius.circular(4),
        child: InkWell(
          onTap: () => _showLectureDetail(lecture),
          borderRadius: BorderRadius.circular(4),
          child: Stack(
            children: [
              // 과목명 텍스트
              Container(
                padding: const EdgeInsets.all(4),
                alignment: Alignment.topCenter,
                child: Text(
                  lecture.subjectName,
                  style: const TextStyle(
                    fontSize: 11,
                    color: Colors.white,
                    fontWeight: FontWeight.w500,
                  ),
                  textAlign: TextAlign.center,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              // 빨간 점 (우측 상단)
              if (hasPendingAssignment)
                Positioned(
                  top: 4,
                  right: 4,
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: Colors.red,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Colors.white,
                        width: 1,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _showLectureDetail(Lecture lecture) {
    showDialog(
      context: context,
      builder: (context) => LectureDetailPage(lectureId: lecture.lectureId),
    );
  }

  // 졸업 학점 계산기 버튼
  Widget _buildGraduationCalcButton() {
    // 로딩 중이거나 데이터가 없으면 로딩 표시
    if (_isLoadingGrade || _gradeSummary == null) {
      return Container(
        color: Colors.grey.shade100,
        padding: const EdgeInsets.all(16),
        child: Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          elevation: 2,
          child: const Padding(
            padding: EdgeInsets.all(16.0),
            child: Center(
              child: CircularProgressIndicator(),
            ),
          ),
        ),
      );
    }

    final summary = _gradeSummary!;
    
    return Container(
      color: Colors.grey.shade100,
      padding: const EdgeInsets.all(16),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        elevation: 2,
        child: InkWell(
          onTap: () {
            showDialog(
              context: context,
              builder: (context) => const GraduationCalcPage(),
            );
          },
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '졸업 학점 계산기',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        _buildCreditInfo(
                          '교양',
                          '${summary.electiveCredits}/${summary.requiredElectiveCredits}',
                        ),
                        const SizedBox(width: 16),
                        _buildCreditInfo(
                          '전공',
                          '${summary.majorCredits}/${summary.requiredMajorCredits}',
                        ),
                      ],
                    ),
                  ],
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '평균 ${summary.overallGPA.toStringAsFixed(1)}',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '총 학점 ${summary.totalCredits} / ${summary.requiredTotalCredits}',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.blue,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCreditInfo(String label, String value) {
    return Row(
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            color: Colors.black54,
          ),
        ),
        const SizedBox(width: 4),
        Text(
          value,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}
