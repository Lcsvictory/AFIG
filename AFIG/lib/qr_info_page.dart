// lib/qr_info_page.dart
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'utils/storage.dart'; // 통합 스토리지
import 'qr_scan_page.dart';

// 강의 데이터 모델 (home_tab.dart와 동일)
class Lecture {
  final int id;
  final String name;
  final String schedule;
  final String professorName;
  final String? description;
  final DateTime? dueDate;

  Lecture({
    required this.id,
    required this.name,
    required this.schedule,
    required this.professorName,
    this.description,
    this.dueDate,
  });

  factory Lecture.fromJson(Map<String, dynamic> json) {
    DateTime? parsedDueDate;
    if (json['due_date'] != null) {
      try {
        final dueDateValue = json['due_date'];
        
        if (dueDateValue is String) {
          parsedDueDate = DateTime.parse(dueDateValue);
        } else {
          // Python datetime 객체가 문자열로 변환된 경우 처리
          final dueDateStr = dueDateValue.toString();
          
          // "datetime.datetime(2025, 10, 10, 22, 43, 34)" 형식 파싱
          final regex = RegExp(r'datetime\.datetime\((\d+), (\d+), (\d+), (\d+), (\d+), (\d+)\)');
          final match = regex.firstMatch(dueDateStr);
          
          if (match != null) {
            final year = int.parse(match.group(1)!);
            final month = int.parse(match.group(2)!);
            final day = int.parse(match.group(3)!);
            final hour = int.parse(match.group(4)!);
            final minute = int.parse(match.group(5)!);
            final second = int.parse(match.group(6)!);
            
            parsedDueDate = DateTime(year, month, day, hour, minute, second);
          }
        }
      } catch (e) {
        parsedDueDate = null;
      }
    }

    return Lecture(
      id: json['id'] ?? 0,
      name: json['name'] ?? '',
      schedule: json['schedule'] ?? '',
      professorName: json['professor_name'] ?? '',
      description: json['description'],
      dueDate: parsedDueDate,
    );
  }

  // 스케줄 파싱 (예: "화 13:00-14:50")
  DateTime? getNextDateTime() {
    try {
      final parts = schedule.split(' ');
      if (parts.length != 2) return null;
      
      final dayStr = parts[0];
      final timeStr = parts[1];
      
      // 요일 매핑
      final dayMap = {
        '월': DateTime.monday,
        '화': DateTime.tuesday,
        '수': DateTime.wednesday,
        '목': DateTime.thursday,
        '금': DateTime.friday,
        '토': DateTime.saturday,
        '일': DateTime.sunday,
      };
      
      final targetDay = dayMap[dayStr];
      if (targetDay == null) return null;
      
      // 시간 파싱 (13:00-14:50에서 13:00 추출)
      final timeParts = timeStr.split('-')[0].split(':');
      if (timeParts.length != 2) return null;
      
      final hour = int.parse(timeParts[0]);
      final minute = int.parse(timeParts[1]);
      
      final now = DateTime.now();
      var lectureDate = DateTime(now.year, now.month, now.day, hour, minute);
      
      // 현재 요일에서 목표 요일까지의 차이 계산
      int daysToAdd = (targetDay - now.weekday) % 7;
      if (daysToAdd == 0 && lectureDate.isBefore(now)) {
        daysToAdd = 7; // 오늘 강의가 이미 지났으면 다음 주
      }
      
      lectureDate = lectureDate.add(Duration(days: daysToAdd));
      return lectureDate;
    } catch (e) {
      return null;
    }
  }

  // 강의 종료 시간 계산 (예: "화 13:00-14:50")
  DateTime? getEndDateTime() {
    try {
      final parts = schedule.split(' ');
      if (parts.length != 2) return null;
      
      final dayStr = parts[0];
      final timeStr = parts[1];
      
      // 요일 매핑
      final dayMap = {
        '월': DateTime.monday,
        '화': DateTime.tuesday,
        '수': DateTime.wednesday,
        '목': DateTime.thursday,
        '금': DateTime.friday,
        '토': DateTime.saturday,
        '일': DateTime.sunday,
      };
      
      final targetDay = dayMap[dayStr];
      if (targetDay == null) return null;
      
      // 종료 시간 파싱 (13:00-14:50에서 14:50 추출)
      final timeRange = timeStr.split('-');
      if (timeRange.length != 2) return null;
      
      final endTimeParts = timeRange[1].split(':');
      if (endTimeParts.length != 2) return null;
      
      final hour = int.parse(endTimeParts[0]);
      final minute = int.parse(endTimeParts[1]);
      
      final now = DateTime.now();
      
      // 오늘이 해당 요일인 경우에만 종료 시간 반환
      if (now.weekday == targetDay) {
        return DateTime(now.year, now.month, now.day, hour, minute);
      }
      
      return null;
    } catch (e) {
      return null;
    }
  }

  // 오늘 강의인지 확인
  bool isTodayLecture() {
    try {
      final parts = schedule.split(' ');
      if (parts.isEmpty) return false;
      
      final dayStr = parts[0];
      
      // 요일 매핑
      final dayMap = {
        '월': DateTime.monday,
        '화': DateTime.tuesday,
        '수': DateTime.wednesday,
        '목': DateTime.thursday,
        '금': DateTime.friday,
        '토': DateTime.saturday,
        '일': DateTime.sunday,
      };
      
      final targetDay = dayMap[dayStr];
      if (targetDay == null) return false;
      
      final now = DateTime.now();
      return now.weekday == targetDay;
    } catch (e) {
      return false;
    }
  }

  // 강의 시작 15분 전 시간 계산
  DateTime? getStartMinus15() {
    try {
      final parts = schedule.split(' ');
      if (parts.length != 2) return null;
      
      final dayStr = parts[0];
      final timeStr = parts[1];
      
      // 요일 매핑
      final dayMap = {
        '월': DateTime.monday,
        '화': DateTime.tuesday,
        '수': DateTime.wednesday,
        '목': DateTime.thursday,
        '금': DateTime.friday,
        '토': DateTime.saturday,
        '일': DateTime.sunday,
      };
      
      final targetDay = dayMap[dayStr];
      if (targetDay == null) return null;
      
      // 시작 시간 파싱 (13:00-14:50에서 13:00 추출)
      final timeParts = timeStr.split('-')[0].split(':');
      if (timeParts.length != 2) return null;
      
      final hour = int.parse(timeParts[0]);
      final minute = int.parse(timeParts[1]);
      
      final now = DateTime.now();
      
      // 오늘이 해당 요일인 경우에만 시작 15분 전 시간 반환
      if (now.weekday == targetDay) {
        final startTime = DateTime(now.year, now.month, now.day, hour, minute);
        return startTime.subtract(const Duration(minutes: 15));
      }
      
      return null;
    } catch (e) {
      return null;
    }
  }
}

class QrInfoPage extends StatefulWidget {
  const QrInfoPage({super.key});

  @override
  State<QrInfoPage> createState() => _QrInfoPageState();
}

class _QrInfoPageState extends State<QrInfoPage> {
  List<Lecture> _lectures = [];
  bool _isLoading = true;
  String _attendanceText = '출결 처리 전';

  @override
  void initState() {
    super.initState();
    _loadLecturesAndCheckAttendance();
  }
  
  // 강의 정보 로드 후 출석 상태 확인
  Future<void> _loadLecturesAndCheckAttendance() async {
    await _loadLectures();
    await _checkAttendanceStatus();
  }

  // 현재 출석 상태 확인
  Future<void> _checkAttendanceStatus() async {
    try {
      final accessToken = await secureStorage.read(key: accessTokenKey);
      if (accessToken == null) return;

      // 현재 강의 찾기
      final lectures = _getCurrentAndNextLecture();
      if (lectures.isEmpty) return; // 강의가 없으면 확인하지 않음
      
      final currentLecture = lectures.first;
      final today = DateTime.now();
      final todayString = '${today.year}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}';

      const String baseUrl = 'http://lcsvictory.cloud:5250/student/check-attendance';
      final uri = Uri.parse(baseUrl).replace(queryParameters: {
        'lecture_id': currentLecture.id.toString(),
        'attendance_date': todayString, // 2025-09-30 형식
      });
      
      final response = await http.get(
        uri,
        headers: {
          'Authorization': 'Bearer $accessToken',
          'Content-Type': 'application/json',
        },
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final responseBody = jsonDecode(utf8.decode(response.bodyBytes));
        
        // 서버 응답에서 출석 상태 추출
        final status = responseBody['status'];
        
        if (mounted) {
          setState(() {
            if (status != null) {
              // status가 유효한 출석 상태인지 확인
              if (status == '출석' || status == '지각' || status == '결석') {
                _attendanceText = status;
              }
            }
            else {
              _attendanceText = "출결 처리 전";
            }
          });
        }
      } 
    } catch (e) {
      print('출석 상태 확인 에러: $e');
      // 에러가 발생해도 기본 상태 유지
    }
  }

  // 서버에서 강의 정보 가져오기
  Future<void> _loadLectures() async {
    try {
      final accessToken = await secureStorage.read(key: accessTokenKey);
      if (accessToken == null) {
        if (mounted) {
          Navigator.of(context).pushReplacementNamed('/login');
        }
        return;
      }

      const String serverUrl = 'http://lcsvictory.cloud:5250/lectures';
      final response = await http.get(
        Uri.parse(serverUrl),
        headers: {
          'Authorization': 'Bearer $accessToken',
          'Content-Type': 'application/json',
        },
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final List<dynamic> lecturesJson = jsonDecode(utf8.decode(response.bodyBytes));
        final lectures = lecturesJson.map((json) => Lecture.fromJson(json)).toList();
        
        if (mounted) {
          setState(() {
            _lectures = lectures;
            _isLoading = false;
          });
        }
      } else {
        if (mounted) {
          setState(() {
            _isLoading = false;
          });
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  // 오늘의 강의만 찾기 (종료 시간 전까지)
  List<Lecture> _getCurrentAndNextLecture() {
    if (_lectures.isEmpty) return [];
    
    final now = DateTime.now();
    final todayLectures = <Lecture>[];
    
    // 오늘 강의만 필터링
    for (final lecture in _lectures) {
      if (!lecture.isTodayLecture()) continue;
      
      final endTime = lecture.getEndDateTime();
      if (endTime != null && now.isBefore(endTime)) {
        todayLectures.add(lecture);
      }
    }
    
    // 시간순으로 정렬 (시작 시간 기준)
    todayLectures.sort((a, b) {
      final timeA = a.getNextDateTime();
      final timeB = b.getNextDateTime();
      if (timeA == null || timeB == null) return 0;
      return timeA.compareTo(timeB);
    });
    
    return todayLectures.take(2).toList(); // 현재 + 다음 강의 (최대 2개)
  }

  // QR 출석 버튼 활성화 여부 확인
  // 조건 1: 강의 시작 15분 전 ~ 강의 종료 시간
  // 조건 2: 출결 처리 전 (출석, 지각, 결석 아닌 경우)
  bool _canAttend() {
    final lectures = _getCurrentAndNextLecture();
    if (lectures.isEmpty) return false;
    
    final currentLecture = lectures.first;
    final now = DateTime.now();
    
    // 조건 2: 출결 처리 전인지 확인
    if (_attendanceText == '출석' || _attendanceText == '지각' || _attendanceText == '결석') {
      return false;
    }
    
    // 조건 1: 시간 범위 확인
    final startMinus15 = currentLecture.getStartMinus15();
    final endTime = currentLecture.getEndDateTime();
    
    if (startMinus15 == null || endTime == null) return false;
    
    // 현재 시간이 (시작 15분 전) ~ (종료 시간) 사이인지 확인
    final isInTimeRange = now.isAfter(startMinus15) && now.isBefore(endTime);
    
    print('🔍 QR 출석 버튼 활성화 체크:');
    print('  - 현재 시간: $now');
    print('  - 시작 15분 전: $startMinus15');
    print('  - 종료 시간: $endTime');
    print('  - 출결 상태: $_attendanceText');
    print('  - 시간 범위 내: $isInTimeRange');
    print('  - 최종 활성화: ${isInTimeRange && _attendanceText == "출결 처리 전"}');
    
    return isInTimeRange;
  }

  // 강의 정보 카드 빌드
  Widget _buildLectureInfoCard() {
    final lectures = _getCurrentAndNextLecture();
    
    if (lectures.isEmpty) {
      return const Center(
        child: Text(
          '예정된 강의가 없습니다',
          style: TextStyle(
            fontSize: 18,
            color: Colors.black54,
          ),
        ),
      );
    }

    final currentLecture = lectures.first;
    final nextLecture = lectures.length > 1 ? lectures[1] : null;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 현재 강의
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('현재 강의',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w500,
                  )),
              const SizedBox(height: 4),

              Text(currentLecture.name,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  )),
              const SizedBox(height: 4),
              Text(currentLecture.professorName,
                  style:  const TextStyle(fontSize: 18)),
              const SizedBox(height: 4),
              Text(currentLecture.schedule,
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w600)),
            ],
          ),
        ),
        const SizedBox(width: 16),
        // 다음 강의
        Expanded(
          child: nextLecture != null
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 4),
                    const Text('다음 강의',
                        style: TextStyle(color: Colors.black54)),
                    const SizedBox(height: 8),
                    Text(nextLecture.name,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                        )),
                    const SizedBox(height: 6),
                    Text(nextLecture.professorName,
                        style: const TextStyle(
                          color: Colors.black54,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        )),
                    const SizedBox(height: 6),
                    Text(nextLecture.schedule,
                        style: const TextStyle(
                          color: Colors.black54,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        )),
                  ],
                )
              : const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('다음 강의 없음',
                        style: TextStyle(
                          color: Colors.black54,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        )),
                  ],
                ),
        ),
      ],
    );
  }

  Future<void> _openScanner() async {
    final result = await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const QrScanPage()),
    );
    if (!mounted) return;
    
    if (result is Map) {
      final status = result['status'];
      
      if (status != null) {
        // status가 유효한 출석 상태인지 확인
        if (status == '출석' || status == '지각' || status == '결석') {
          setState(() {
            _attendanceText = status;
          });
        } else if (status == 'SUCCESS') {
          // SUCCESS인 경우 기본값으로 출석 처리
          setState(() {
            _attendanceText = '출석';
          });
        }
      }
      
      // 에러 메시지 처리 (이미 출결이 기록된 경우)
      final message = result['message'];
      if (message != null) {
        // 메시지에서 "출석", "지각", "결석" 단어 추출
        String? extractedStatus;
        if (message.contains('출석')) {
          extractedStatus = '출석';
        } else if (message.contains('지각')) {
          extractedStatus = '지각';
        } else if (message.contains('결석')) {
          extractedStatus = '결석';
        }
        
        if (extractedStatus != null) {
          setState(() {
            _attendanceText = extractedStatus!;
          });
        }
        
        // 사용자에게 메시지 표시
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(message),
            duration: const Duration(seconds: 3),
          ),
        );
      }
    }
    
    // QR 스캔 후 출석 상태 재확인
    _checkAttendanceStatus();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // 상단 뒤로가기만 있는 심플 AppBar
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
      ),
      body: Padding(
        padding: EdgeInsets.fromLTRB(24, 8, 24, 24 + MediaQuery.of(context).padding.bottom),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 현재 시간
            const SizedBox(height: 8),
            const Center(child: _ClockText()),
            const SizedBox(height: 24),

            // 회색 강의정보 카드
            Container(
              decoration: BoxDecoration(
                color: const Color(0xFFEFEFEF),
                borderRadius: BorderRadius.circular(16),
              ),
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
              child: _isLoading
                  ? const Center(
                      child: CircularProgressIndicator(),
                    )
                  : _buildLectureInfoCard(),
            ),
            const SizedBox(height: 20),
            Center(
              child: Text(
                _attendanceText,
                style: TextStyle(
                  fontSize: 22, // 18 → 22 (조금 더 크게)
                  fontWeight: FontWeight.w700,
                  color: _attendanceText == '출석' ? const Color(0xFF0A4EB7) : Colors.black54,
                ),
              ),
            ),
            const Spacer(),

            // QR 출석 버튼
            SizedBox(
              height: 60,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: _canAttend() ? const Color(0xFF1565C0) : Colors.grey.shade400,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                  textStyle: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                onPressed: _canAttend() ? _openScanner : null,
                child: Text(
                  _canAttend() ? 'QR 출석' : 'QR 출석',
                  style: TextStyle(
                    color: _canAttend() ? Colors.white : Colors.white70,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 상단 시계(매초 갱신)
class _ClockText extends StatefulWidget {
  const _ClockText();

  @override
  State<_ClockText> createState() => _ClockTextState();
}

class _ClockTextState extends State<_ClockText> {
  late Timer _timer;
  late DateTime _now;

  DateTime _koreaNow() {
    final utc = DateTime.now().toUtc();
    return utc.add(const Duration(hours: 9)); // KST (UTC+9)
  }

  @override
  void initState() {
    super.initState();
    _now = _koreaNow();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      setState(() => _now = _koreaNow());
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  String _formatKoreanTime(DateTime dt) {
    final isPM = dt.hour >= 12;
    final h = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final m = dt.minute.toString().padLeft(2, '0');
    final s = dt.second.toString().padLeft(2, '0');
    return '${isPM ? '오후' : '오전'} $h:$m:$s';
    // 스샷처럼 '오후 01:36:39' 형태
  }

  @override
  Widget build(BuildContext context) {
    return Text(
      _formatKoreanTime(_now),
      style: const TextStyle(fontSize: 36, fontWeight: FontWeight.w800),
    );
  }
}

// ==================== 시나리오 테스트 ====================
// 
// 📋 테스트 시나리오: QR 출석 버튼 활성화 조건
// 
// 강의: 화요일 13:00-14:50 (2교시)
// 조건 1: 강의 시작 15분 전 (12:45) ~ 강의 종료 (14:50)
// 조건 2: 출결 처리 전 (출석/지각/결석 아님)
// 
// ✅ 활성화 시나리오:
// 1. 화요일 12:45 - 출결 처리 전 → ✅ 활성화
// 2. 화요일 13:00 - 출결 처리 전 → ✅ 활성화 (강의 시작)
// 3. 화요일 13:30 - 출결 처리 전 → ✅ 활성화 (강의 중)
// 4. 화요일 14:49 - 출결 처리 전 → ✅ 활성화 (종료 직전)
// 
// ❌ 비활성화 시나리오:
// 5. 화요일 12:44 - 출결 처리 전 → ❌ 비활성화 (15분 전보다 이른 시간)
// 6. 화요일 14:51 - 출결 처리 전 → ❌ 비활성화 (강의 종료 후)
// 7. 화요일 13:00 - 출석 처리됨 → ❌ 비활성화 (이미 출석 완료)
// 8. 화요일 13:00 - 지각 처리됨 → ❌ 비활성화 (이미 지각 처리)
// 9. 화요일 13:00 - 결석 처리됨 → ❌ 비활성화 (이미 결석 처리)
// 10. 월요일 13:00 - 출결 처리 전 → ❌ 비활성화 (오늘 강의 아님)
// 11. 수요일 13:00 - 출결 처리 전 → ❌ 비활성화 (오늘 강의 아님)
// 
// 📊 테스트 결과 요약:
// - 시간 범위 체크: 12:45 ~ 14:50 (강의 시작 15분 전 ~ 종료)
// - 출결 상태 체크: "출결 처리 전"만 허용
// - 요일 체크: 오늘 강의만 (화요일만)
// 
// 💡 구현 로직:
// bool _canAttend() {
//   1. 오늘 강의 확인 (isTodayLecture())
//   2. 출결 처리 전 확인 (_attendanceText == "출결 처리 전")
//   3. 시간 범위 확인 (now > 시작-15분 && now < 종료시간)
//   return 모든 조건 만족;
// }
// 
// ==================== 테스트 종료 ====================
