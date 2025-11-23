import 'package:flutter/material.dart';
import 'qr_info_page.dart'; // ✅ 중간 안내 페이지 임포트
import 'my_info_page.dart'; // 내 정보 페이지 임포트 추가
import 'lecture_detail_page.dart'; // 과목 상세 페이지 임포트 추가
import 'school_notice_page.dart'; // 학교 공지 페이지 임포트 추가
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'utils/storage.dart'; // 통합 스토리지
import 'package:url_launcher/url_launcher.dart'; // URL 런처 추가


// 이미 존재하는 사람 아이콘의 onPressed에서 아래 함수 호출:
// onPressed: () => openMyInfoPage(context);
void openMyInfoPage(BuildContext context) {
  Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => const MyInfoPage()),
  );
}

// 과제 데이터 모델
class Assignment {
  final int id;
  final String description;
  final DateTime? dueDate;

  Assignment({
    required this.id,
    required this.description,
    this.dueDate,
  });

  // HTTP 날짜 형식 파싱 (RFC 2822)
  static DateTime? _parseHttpDate(String dateStr) {
    try {
      // "Sun, 02 Nov 2025 23:49:03 GMT" 형식 파싱
      final months = {
        'Jan': 1, 'Feb': 2, 'Mar': 3, 'Apr': 4,
        'May': 5, 'Jun': 6, 'Jul': 7, 'Aug': 8,
        'Sep': 9, 'Oct': 10, 'Nov': 11, 'Dec': 12
      };
      
      // 쉼표와 GMT를 제거하고 공백으로 분할
      final cleaned = dateStr.replaceAll(',', '').replaceAll('GMT', '').trim();
      final parts = cleaned.split(' ');
      
      if (parts.length >= 5) {
        // parts[0] = 요일 (무시)
        final day = int.parse(parts[1]);
        final month = months[parts[2]] ?? 1;
        final year = int.parse(parts[3]);
        
        // 시간 파싱 (HH:MM:SS)
        final timeParts = parts[4].split(':');
        final hour = int.parse(timeParts[0]);
        final minute = int.parse(timeParts[1]);
        final second = int.parse(timeParts[2]);
        
        return DateTime.utc(year, month, day, hour, minute, second);
      }
    } catch (e) {
      print('HTTP 날짜 파싱 실패: $e');
    }
    return null;
  }

  factory Assignment.fromJson(Map<String, dynamic> json) {
    print('Assignment.fromJson 호출: $json');
    
    DateTime? parsedDueDate;
    if (json['due_date'] != null) {
      try {
        final dueDateValue = json['due_date'];
        print('due_date 값: $dueDateValue, 타입: ${dueDateValue.runtimeType}');
        
        if (dueDateValue is String) {
          // ISO 8601 형식 시도
          try {
            parsedDueDate = DateTime.parse(dueDateValue);
          } catch (_) {
            // HTTP 날짜 형식 시도
            parsedDueDate = _parseHttpDate(dueDateValue);
          }
        }
      } catch (e) {
        print('due_date 파싱 에러: $e');
        parsedDueDate = null;
      }
    }

    return Assignment(
      id: json['id'] ?? 0,
      description: json['description'] ?? '',
      dueDate: parsedDueDate,
    );
  }
}

// 식단 데이터 모델
class MealMenu {
  final String date;
  final String day;
  final MealItem? breakfast;
  final MealItem? lunchNormal;
  final MealItem? lunchSpecial;
  final MealItem? lunchFast;

  MealMenu({
    required this.date,
    required this.day,
    this.breakfast,
    this.lunchNormal,
    this.lunchSpecial,
    this.lunchFast,
  });

  factory MealMenu.fromJson(Map<String, dynamic> json) {
    return MealMenu(
      date: json['date'] ?? '',
      day: json['day'] ?? '',
      breakfast: json['breakfast'] != null ? MealItem.fromJson(json['breakfast']) : null,
      lunchNormal: json['lunchNormal'] != null ? MealItem.fromJson(json['lunchNormal']) : null,
      lunchSpecial: json['lunchSpecial'] != null ? MealItem.fromJson(json['lunchSpecial']) : null,
      lunchFast: json['lunchFast'] != null ? MealItem.fromJson(json['lunchFast']) : null,
    );
  }
}

// 식단 항목 모델
class MealItem {
  final String title;
  final String menu;
  final String? image;

  MealItem({
    required this.title,
    required this.menu,
    this.image,
  });

  factory MealItem.fromJson(Map<String, dynamic> json) {
    return MealItem(
      title: json['title'] ?? '',
      menu: json['menu'] ?? '',
      image: json['image'],
    );
  }
}

// 강의 데이터 모델
class Lecture {
  final int id;
  final String name;
  final String schedule;
  final String professorName;
  Assignment? nearestAssignment; // 가장 가까운 과제

  Lecture({
    required this.id,
    required this.name,
    required this.schedule,
    required this.professorName,
    this.nearestAssignment,
  });

  factory Lecture.fromJson(Map<String, dynamic> json) {
    print('Lecture.fromJson 호출: $json');
    
    final lecture = Lecture(
      id: json['id'] ?? 0,
      name: json['name'] ?? '',
      schedule: json['schedule'] ?? '',
      professorName: json['professor_name'] ?? '',
    );
    
    print('생성된 Lecture: ${lecture.name}');
    return lecture;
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
      
      // 음수 처리: 이번 주에 이미 지난 요일이면 다음 주로
      if (daysToAdd < 0) {
        daysToAdd += 7;
      }
      
      // 오늘 강의가 이미 지났으면 다음 주 같은 요일로
      if (daysToAdd == 0 && lectureDate.isBefore(now)) {
        daysToAdd = 7;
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
}

class HomeTab extends StatefulWidget {
  const HomeTab({super.key});

  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> {
  List<Lecture> _lectures = [];
  bool _isLoading = true;
  Lecture? _nextLecture; // 다음 강의 캐시
  
  // 식단 관련 변수
  List<MealMenu> _mealMenus = [];
  bool _isMealLoading = true;
  int _selectedDayIndex = 0; // 선택된 요일 인덱스 (0: 월, 1: 화, 2: 수, 3: 목, 4: 금)

  @override
  void initState() {
    super.initState();
    // 현재 요일로 초기화 (월요일=0, 금요일=4)
    final today = DateTime.now().weekday; // 1(월) ~ 7(일)
    if (today >= 1 && today <= 5) {
      // 평일: 해당 요일 표시
      _selectedDayIndex = today - 1; // 월요일=0
    } else {
      // 주말(토,일): 금요일 표시
      _selectedDayIndex = 0; // 월요일
    }
    _loadLectures();  // 서버 통신 활성화
    _loadMealMenus(); // 식단 정보 로드
  }
  


  // 토큰 갱신
  Future<bool> _refreshToken() async {
    try {
      final refreshToken = await secureStorage.read(key: refreshTokenKey);
      if (refreshToken == null) {
        return false;
      }

      const String serverUrl = 'http://lcsvictory.cloud:5250/refresh';
      final response = await http.post(
        Uri.parse(serverUrl),
        headers: {
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'refresh_token': refreshToken,
        }),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final responseBody = jsonDecode(utf8.decode(response.bodyBytes));
        final String? newAccessToken = responseBody['access_token'];
        final String? newRefreshToken = responseBody['refresh_token'];

        if (newAccessToken != null) {
          await secureStorage.write(key: accessTokenKey, value: newAccessToken);
          if (newRefreshToken != null) {
            await secureStorage.write(key: refreshTokenKey, value: newRefreshToken);
          }
          return true;
        }
      }
      return false;
    } catch (e) {
      return false;
    }
  }

  // 서버에서 강의 정보 가져오기
  Future<void> _loadLectures({bool isRetry = false}) async {
    try {
      final accessToken = await secureStorage.read(key: accessTokenKey);
      if (accessToken == null) {
        // 토큰이 없으면 로그인 화면으로 이동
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
        final rawResponseBody = utf8.decode(response.bodyBytes);
        print('서버 원본 응답: $rawResponseBody');
        
        final List<dynamic> lecturesJson = jsonDecode(rawResponseBody);
        print('파싱된 JSON: $lecturesJson');
        
        final lectures = <Lecture>[];
        for (final json in lecturesJson) {
          try {
            print('개별 강의 JSON: $json');
            final lecture = Lecture.fromJson(json);
            lectures.add(lecture);
            print('파싱된 강의: ${lecture.name}, ${lecture.professorName}, ${lecture.schedule}');
          } catch (e) {
            print('강의 파싱 에러: $e, JSON: $json');
          }
        }
        
        print('총 파싱된 강의 수: ${lectures.length}');
        
        if (mounted) {
          setState(() {
            _lectures = lectures;
            _isLoading = false;
          });
        }

        // 강의 정보를 불러온 후, 각 강의별 과제 정보 요청
        for (final lecture in lectures) {
          await _loadAssignmentsForLecture(lecture, accessToken);
        }
        
        // 과제 정보를 모두 불러온 후 UI 갱신
        if (mounted) {
          setState(() {});
        }
      } else {
        // 토큰이 만료되었을 가능성이 있으므로 토큰 갱신 시도 (재시도가 아닌 경우에만)
        if (!isRetry) {
          final refreshSuccess = await _refreshToken();
          if (refreshSuccess) {
            // 토큰 갱신 성공 시 다시 강의 정보 요청 (재시도 플래그 설정)
            await _loadLectures(isRetry: true);
          } else {
            // 토큰 갱신 실패 시 로그인 화면으로 이동
            if (mounted) {
              Navigator.of(context).pushReplacementNamed('/login');
            }
          }
        } else {
          // 재시도에서도 실패한 경우 로그인 화면으로 이동
          if (mounted) {
            Navigator.of(context).pushReplacementNamed('/login');
          }
        }
      }
    } catch (e) {
      print('강의 데이터 로드 에러: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  // 특정 강의의 과제 정보 가져오기
  Future<void> _loadAssignmentsForLecture(Lecture lecture, String accessToken) async {
    try {
      final serverUrl = 'http://lcsvictory.cloud:5250/assignments?lecture_id=${lecture.id}&include_past=false';
      print('과제 정보 요청: $serverUrl');
      
      final response = await http.get(
        Uri.parse(serverUrl),
        headers: {
          'Authorization': 'Bearer $accessToken',
          'Content-Type': 'application/json',
        },
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final rawResponseBody = utf8.decode(response.bodyBytes);
        print('과제 정보 응답 (강의 ${lecture.name}): $rawResponseBody');
        
        final List<dynamic> assignmentsJson = jsonDecode(rawResponseBody);
        
        if (assignmentsJson.isNotEmpty) {
          // 가장 가까운 과제 찾기 (due_date가 가장 빠른 것)
          Assignment? nearestAssignment;
          DateTime? nearestDate;
          
          for (final json in assignmentsJson) {
            try {
              final assignment = Assignment.fromJson(json);
              if (assignment.dueDate != null) {
                if (nearestDate == null || assignment.dueDate!.isBefore(nearestDate)) {
                  nearestAssignment = assignment;
                  nearestDate = assignment.dueDate;
                }
              } else if (nearestAssignment == null) {
                // dueDate가 없는 과제라도 과제가 없는 것보다는 낫다
                nearestAssignment = assignment;
              }
            } catch (e) {
              print('과제 파싱 에러: $e, JSON: $json');
            }
          }
          
          if (nearestAssignment != null) {
            lecture.nearestAssignment = nearestAssignment;
            print('강의 ${lecture.name}의 가장 가까운 과제: ${nearestAssignment.description}');
          }
        } else {
          print('강의 ${lecture.name}에 과제가 없습니다.');
        }
      } else {
        print('과제 정보 로드 실패 (강의 ${lecture.name}): ${response.statusCode}');
      }
    } catch (e) {
      print('과제 정보 로드 에러 (강의 ${lecture.name}): $e');
    }
  }

  // 식단 정보 가져오기
  Future<void> _loadMealMenus() async {
    print('🍽️ _loadMealMenus 함수 호출됨');
    
    try {
      // 내 서버에서 식단 데이터 가져오기
      final accessToken = await secureStorage.read(key: accessTokenKey);
      
      if (accessToken == null) {
        print('❌ Access Token이 없습니다.');
        if (mounted) {
          setState(() {
            _isMealLoading = false;
          });
        }
        return;
      }
      
      print('✅ Access Token 있음. 식단 API 요청 시작...');

      final response = await http.get(
        Uri.parse('http://lcsvictory.cloud:5250/student/meals'),
        headers: {
          'Authorization': 'Bearer $accessToken',
          'Content-Type': 'application/json',
        },
      ).timeout(const Duration(seconds: 10));

      print('📋 식단 API 응답 상태 코드: ${response.statusCode}');
      print('📋 식단 API 응답 본문 길이: ${response.body.length} bytes');
      
      if (response.statusCode == 200) {
        final responseData = jsonDecode(utf8.decode(response.bodyBytes));
        print('📋 파싱된 응답 데이터: ${responseData.keys}');
        
        if (responseData['success'] == true && responseData['data'] != null) {
          final List<dynamic> data = responseData['data'];
          print('📋 식단 데이터 수: ${data.length}');
          print('📋 첫 번째 데이터: ${data.isNotEmpty ? data[0] : "없음"}');
          
          final menus = data.map((json) => MealMenu.fromJson(json)).toList();
          
          if (mounted) {
            setState(() {
              _mealMenus = menus;
              _isMealLoading = false;
            });
          }
          
          print('✅ 식단 정보 로드 성공: ${menus.length}개');
        } else {
          print('❌ 식단 데이터 형식 오류');
          print('   - success: ${responseData['success']}');
          print('   - data 존재: ${responseData['data'] != null}');
          print('   - message: ${responseData['message']}');
          if (mounted) {
            setState(() {
              _isMealLoading = false;
            });
          }
        }
      } else {
        print('❌ 식단 정보 로드 실패: ${response.statusCode}');
        print('   응답 본문: ${response.body}');
        if (mounted) {
          setState(() {
            _isMealLoading = false;
          });
        }
      }
    } catch (e, stackTrace) {
      print('❌ 식단 정보 로드 에러: $e');
      print('   스택 트레이스: $stackTrace');
      if (mounted) {
        setState(() {
          _isMealLoading = false;
        });
      }
    }
  }

  // 오늘의 강의 찾기
  // 오늘 요일의 다음 강의를 찾는 로직 (강의 종료 전까지 표시)
  Lecture? _getNextLecture() {
    print('_getNextLecture 호출. 총 강의 수: ${_lectures.length}');
    if (_lectures.isEmpty) return null;
    
    final now = DateTime.now();
    print('현재 시간: $now');
    
    Lecture? nextLecture;
    DateTime? nextTime;
    
    for (final lecture in _lectures) {
      print('강의 확인: ${lecture.name}, 스케줄: ${lecture.schedule}');
      
      // 오늘 강의인지 확인
      if (!lecture.isTodayLecture()) {
        print('${lecture.name}은 오늘 강의가 아님');
        continue;
      }
      
      print('${lecture.name}은 오늘 강의임');
      
      final endTime = lecture.getEndDateTime();
      print('계산된 강의 종료 시간: $endTime');
      
      // 강의 종료 시간이 유효하고, 현재 시간이 종료 시간 이전이면 후보로 선택
      if (endTime != null && now.isBefore(endTime)) {
        final lectureTime = lecture.getNextDateTime();
        print('계산된 강의 시작 시간: $lectureTime');
        
        if (lectureTime != null) {
          // 가장 빠른 강의 선택
          if (nextTime == null || lectureTime.isBefore(nextTime)) {
            nextLecture = lecture;
            nextTime = lectureTime;
            print('${lecture.name}을 오늘의 다음 강의로 선택');
          }
        }
      } else {
        print('${lecture.name}은 이미 종료됨');
      }
    }
    
    print('최종 선택된 오늘의 강의: ${nextLecture?.name ?? '없음'}');
    return nextLecture;
  }

  // 강의 정보 위젯 빌드
  Widget _buildLectureInfo() {
    print('_buildLectureInfo 호출됨. 강의 수: ${_lectures.length}');
    _nextLecture = _getNextLecture(); // 클래스 필드에 저장
    print('오늘의 강의: ${_nextLecture?.name ?? '없음'}');
    
    if (_nextLecture == null) {
      return const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '오늘의 강의',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
          SizedBox(height: 8),
          Text(
            '오늘 예정된 강의가 없습니다',
            style: TextStyle(
              fontSize: 16,
              color: Colors.black54,
            ),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(_nextLecture!.professorName, style: const TextStyle(fontSize: 15)),
            const Spacer(),
            Text(_nextLecture!.schedule, style: const TextStyle(fontSize: 15)),
          ],
        ),
        // const SizedBox(height: 1),
        Text(
          _nextLecture!.name,
          style: const TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 17,
          ),
        ),
        const SizedBox(height: 1),
        // 과제 설명
        if (_nextLecture!.nearestAssignment?.description != null && _nextLecture!.nearestAssignment!.description.isNotEmpty)
          Text(
            _nextLecture!.nearestAssignment!.description.length > 30 
                ? '${_nextLecture!.nearestAssignment!.description.substring(0, 30)}...'
                : _nextLecture!.nearestAssignment!.description,
            style: const TextStyle(
              fontSize: 14,
              color: Colors.black54,
            ),
          )
        else
          const Text(
            '과제 없음',
            style: TextStyle(
              fontSize: 14,
              color: Colors.black54,
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    // 메뉴 아이템 정의 (제목, URL, 아이콘)
    final menuItems = [
      {
        'title': '이러닝',
        'url': 'https://cyber.inhatc.ac.kr/',
        'icon': Icons.school,
        'type': 'web', // 외부 브라우저로 열기
      },
      {
        'title': '종합정보',
        'url': 'https://icims.inhatc.ac.kr/intra/login.jsp',
        'icon': Icons.info,
        'type': 'web', // 외부 브라우저로 열기
      },
      {
        'title': '포털',
        'url': 'https://portal.inhatc.ac.kr/',
        'icon': Icons.web,
        'type': 'web', // 외부 브라우저로 열기
      },
      {
        'title': '학교공지',
        'url': null,
        'icon': Icons.announcement,
        'type': 'notice', // 학교 공지 페이지로 이동
      },
    ];

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 20),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ✅ QR출석 + 시간표 카드
              Row(
                children: [
                  // QR출석 버튼 (클릭 가능 + 리플 효과)
                  Material(
                    color: const Color(0xFF1565C0),
                    borderRadius: BorderRadius.circular(18),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(18),
                      onTap: () async {
                        // ✅ 안내 페이지로 이동
                        await Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const QrInfoPage()),
                        );
                      },
                      child: const SizedBox(
                        width: 90,
                        height: 100,
                        child: Center(
                          child: Text(
                            'QR\n출석',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 22,
                              height: 1.1,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  // 시간표 카드 (클릭 가능)
                  Expanded(
                    child: Material(
                      color: const Color(0xFFF3F4F6),
                      borderRadius: BorderRadius.circular(18),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(18),
                        onTap: () {
                          // 오늘의 강의가 있으면 과목 상세 페이지 표시
                          if (_nextLecture != null) {
                            showDialog(
                              context: context,
                              builder: (context) => LectureDetailPage(
                                lectureId: _nextLecture!.id,
                              ),
                            );
                          }
                        },
                        child: SizedBox(
                          height: 100, // QR 출석 버튼과 동일한 높이로 고정
                          child: ClipRect(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                              child: _isLoading
                                  ? const Center(
                                      child: SizedBox(
                                        width: 20,
                                        height: 20,
                                        child: CircularProgressIndicator(strokeWidth: 2),
                                      ),
                                    )
                                  : _buildLectureInfo(),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              // 식단 카드 (슬라이드 가능)
              _isMealLoading
                  ? Container(
                      height: 200,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF3F4F6),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: const Center(
                        child: CircularProgressIndicator(),
                      ),
                    )
                  : _buildMealSlider(),
              const SizedBox(height: 18),

              // ✅ 메뉴 그리드 (실제 기능 버튼)
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: menuItems.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  mainAxisSpacing: 14,
                  crossAxisSpacing: 14,
                  childAspectRatio: 1.1,
                ),
                itemBuilder: (context, idx) {
                  final item = menuItems[idx];
                  return Material(
                    color: const Color(0xFFF3F4F6),
                    borderRadius: BorderRadius.circular(14),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () async {
                        final type = item['type'] as String;
                        
                        if (type == 'web') {
                          // 외부 브라우저로 열기
                          try {
                            final urlString = item['url'] as String?;
                            if (urlString != null) {
                              final Uri url = Uri.parse(urlString);
                              
                              // launchUrl 사용 - LaunchMode를 명시적으로 지정
                              await launchUrl(
                                url,
                                mode: LaunchMode.externalApplication,
                              );
                            }
                          } catch (e) {
                            print('URL 실행 오류: $e');
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('${item['title']}을(를) 열 수 없습니다')),
                              );
                            }
                          }
                        } else if (type == 'notice') {
                          // 학교 공지 페이지로 이동
                          if (context.mounted) {
                            Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => const SchoolNoticePage()),
                            );
                          }
                        } else if (type == 'tab') {
                          // 기타 탭 기능 (미구현)
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('${item['title']} 기능은 준비 중입니다')),
                            );
                          }
                        }
                      },
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              item['icon'] as IconData,
                              size: 32,
                              color: const Color(0xFF1565C0),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              item['title'] as String,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: Colors.black87,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 18),
            ],
          ),
        ),
      ),
    );
  }

  // 식단 슬라이더 빌더
  Widget _buildMealSlider() {
    print('🍽️ _buildMealSlider 호출됨');
    print('   _mealMenus.length: ${_mealMenus.length}');
    
    if (_mealMenus.isEmpty) {
      return Container(
        height: 250,
        decoration: BoxDecoration(
          color: const Color(0xFFF3F4F6),
          borderRadius: BorderRadius.circular(18),
        ),
        child: const Center(
          child: Text('식단 정보가 없습니다.'),
        ),
      );
    }

    // 선택된 요일의 식단 찾기
    final weekDays = ['월', '화', '수', '목', '금'];
    final selectedDay = weekDays[_selectedDayIndex];
    
    // 이번 주 또는 다음 주의 월요일 날짜 계산
    final now = DateTime.now();
    print('🔍 현재 시간: $now');
    print('🔍 현재 weekday: ${now.weekday} (1=월, 7=일)');
    print('🔍 _selectedDayIndex: $_selectedDayIndex');
    
    DateTime monday;
    if (now.weekday >= 6) {
      // 토요일(6) 또는 일요일(7)이면 다음 주 월요일
      final daysUntilNextMonday = 8 - now.weekday; // 토요일: 8-6=2, 일요일: 8-7=1
      monday = now.add(Duration(days: daysUntilNextMonday));
      print('🔍 주말이므로 다음 주 월요일 계산: $monday');
    } else {
      // 평일이면 이번 주 월요일
      monday = now.subtract(Duration(days: now.weekday - 1));
      print('🔍 평일이므로 이번 주 월요일 계산: $monday');
    }
    
    final targetDate = monday.add(Duration(days: _selectedDayIndex));
    print('🔍 최종 targetDate: $targetDate');
    
    final targetDateStr = '${targetDate.year}${targetDate.month.toString().padLeft(2, '0')}${targetDate.day.toString().padLeft(2, '0')}';
    
    print('🔍 선택된 요일: $selectedDay (인덱스: $_selectedDayIndex)');
    print('🔍 변환된 날짜 문자열: $targetDateStr');
    print('🔍 서버에서 받은 날짜들:');
    for (final meal in _mealMenus) {
      print('   - ${meal.date} (${meal.day})');
    }
    
    final selectedMeal = _mealMenus.firstWhere(
      (meal) => meal.date == targetDateStr,
      orElse: () => MealMenu(date: '', day: ''),
    );
    
    print('🔍 선택된 식단: date=${selectedMeal.date}, day=${selectedMeal.day}');
    print('🔍 조식: ${selectedMeal.breakfast != null}');
    print('🔍 중식(일반): ${selectedMeal.lunchNormal != null}');
    print('🔍 중식(특식): ${selectedMeal.lunchSpecial != null}');
    print('🔍 중식(간편식): ${selectedMeal.lunchFast != null}');

    return Column(
      children: [
        // 날짜 선택 (좌우 화살표 + 스와이프)
        GestureDetector(
          onHorizontalDragEnd: (details) {
            if (details.primaryVelocity! > 0) {
              // 오른쪽으로 스와이프 (이전 날짜)
              if (_selectedDayIndex > 0) {
                setState(() {
                  _selectedDayIndex--;
                });
              }
            } else if (details.primaryVelocity! < 0) {
              // 왼쪽으로 스와이프 (다음 날짜)
              if (_selectedDayIndex < 4) {
                setState(() {
                  _selectedDayIndex++;
                });
              }
            }
          },
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // 왼쪽 화살표
              IconButton(
                icon: Icon(
                  Icons.chevron_left,
                  color: _selectedDayIndex > 0 ? const Color(0xFF1565C0) : Colors.grey.shade300,
                ),
                onPressed: _selectedDayIndex > 0
                    ? () {
                        setState(() {
                          _selectedDayIndex--;
                        });
                      }
                    : null,
              ),
              // 날짜 표시
              SizedBox(
                width: 150,
                child: Text(
                  selectedMeal.date.isNotEmpty
                      ? '${targetDate.month}월 ${targetDate.day}일 ($selectedDay)'
                      : '$selectedDay요일',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                  ),
                ),
              ),
              // 오른쪽 화살표
              IconButton(
                icon: Icon(
                  Icons.chevron_right,
                  color: _selectedDayIndex < 4 ? const Color(0xFF1565C0) : Colors.grey.shade300,
                ),
                onPressed: _selectedDayIndex < 4
                    ? () {
                        setState(() {
                          _selectedDayIndex++;
                        });
                      }
                    : null,
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        
        // 날짜 표시
        // Text(
        //   selectedMeal.date.isNotEmpty
        //       ? '${targetDate.month}월 ${targetDate.day}일 ($selectedDay)'
        //       : '$selectedDay요일',
        //   style: const TextStyle(
        //     fontSize: 15,
        //     fontWeight: FontWeight.w600,
        //     color: Colors.black87,
        //   ),
        // ),
        // const SizedBox(height: 8),
        
        // 식단 슬라이더
        if (selectedMeal.date.isEmpty)
          Container(
            height: 180,
            decoration: BoxDecoration(
              color: const Color(0xFFF3F4F6),
              borderRadius: BorderRadius.circular(18),
            ),
            child: const Center(
              child: Text('해당 요일의 식단 정보가 없습니다.'),
            ),
          )
        else
          SizedBox(
            height: 200,
            child: PageView(
              children: [
                // 조식
                if (selectedMeal.breakfast != null)
                  _buildMealCard('조식', selectedMeal.breakfast!),
                // 중식(일반)
                if (selectedMeal.lunchNormal != null)
                  _buildMealCard('중식(일반)', selectedMeal.lunchNormal!),
                // 중식(특식)
                if (selectedMeal.lunchSpecial != null)
                  _buildMealCard('중식(특식)', selectedMeal.lunchSpecial!),
                // 중식(간편식)
                if (selectedMeal.lunchFast != null)
                  _buildMealCard('중식(간편식)', selectedMeal.lunchFast!),
              ],
            ),
          ),
      ],
    );
  }

  // 이미지 팝업 다이얼로그
  void _showImageDialog(String imageUrl, String title) {
    showDialog(
      context: context,
      barrierColor: Colors.black87,
      builder: (BuildContext context) {
        return Stack(
          children: [
            // 전체 화면 이미지
            Center(
              child: InteractiveViewer(
                minScale: 1.0,
                maxScale: 4.0,
                child: Image.network(
                  imageUrl,
                  fit: BoxFit.contain,
                  loadingBuilder: (context, child, loadingProgress) {
                    if (loadingProgress == null) return child;
                    return Center(
                      child: CircularProgressIndicator(
                        value: loadingProgress.expectedTotalBytes != null
                            ? loadingProgress.cumulativeBytesLoaded /
                                loadingProgress.expectedTotalBytes!
                            : null,
                        color: Colors.white,
                      ),
                    );
                  },
                  errorBuilder: (context, error, stackTrace) => const Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.error_outline, size: 48, color: Colors.white),
                        SizedBox(height: 8),
                        Text(
                          '이미지를 불러올 수 없습니다',
                          style: TextStyle(color: Colors.white),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            // X 버튼 (우측 상단)
            Positioned(
              top: 40,
              right: 16,
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.6),
                  shape: BoxShape.circle,
                ),
                child: IconButton(
                  icon: const Icon(Icons.close, color: Colors.white, size: 28),
                  onPressed: () => Navigator.of(context).pop(),
                  padding: const EdgeInsets.all(8),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  // 식단 카드 빌더
  Widget _buildMealCard(String title, MealItem mealItem) {
    // 메뉴를 줄바꿈으로 분할 (\r\n 또는 \n)
    final menuLines = mealItem.menu
        .replaceAll('\r\n', '\n')
        .split('\n')
        .where((line) => line.trim().isNotEmpty)
        .toList();
    
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFF3F4F6),
        borderRadius: BorderRadius.circular(18),
      ),
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 17,
                    color: Color(0xFF1565C0),
                  ),
                ),
                const SizedBox(height: 6),
                Expanded(
                  child: SingleChildScrollView(
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: '${menuLines.isNotEmpty ? menuLines[0] : mealItem.title}\n',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 16,
                            ),
                          ),
                          if (menuLines.length > 1)
                            ...menuLines.skip(1).map(
                              (line) => TextSpan(text: '$line\n'),
                            ),
                        ],
                      ),
                      style: const TextStyle(fontSize: 15, height: 1.3),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          // 이미지 표시
          GestureDetector(
            onTap: mealItem.image != null
                ? () => _showImageDialog(mealItem.image!, title)
                : null,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: mealItem.image != null
                  ? Image.network(
                      mealItem.image!,
                      width: 180,
                      height: 200,
                      fit: BoxFit.cover,
                      loadingBuilder: (context, child, loadingProgress) {
                        if (loadingProgress == null) return child;
                        return Container(
                          width: 180,
                          height: 200,
                          color: Colors.grey.shade200,
                          child: Center(
                            child: CircularProgressIndicator(
                              value: loadingProgress.expectedTotalBytes != null
                                  ? loadingProgress.cumulativeBytesLoaded /
                                      loadingProgress.expectedTotalBytes!
                                  : null,
                              strokeWidth: 2,
                            ),
                          ),
                        );
                      },
                      errorBuilder: (context, error, stackTrace) => Container(
                        width: 120,
                        height: 120,
                        decoration: BoxDecoration(
                          color: Colors.grey.shade200,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(Icons.restaurant, size: 40, color: Colors.grey),
                      ),
                    )
                  : Container(
                      width: 120,
                      height: 120,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade200,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.restaurant, size: 40, color: Colors.grey),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}


