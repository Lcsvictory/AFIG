import 'package:flutter/material.dart';
import 'qr_info_page.dart'; // ✅ 중간 안내 페이지 임포트
import 'my_info_page.dart'; // 내 정보 페이지 임포트 추가
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';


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

  factory Assignment.fromJson(Map<String, dynamic> json) {
    print('Assignment.fromJson 호출: $json');
    
    DateTime? parsedDueDate;
    if (json['due_date'] != null) {
      try {
        final dueDateValue = json['due_date'];
        print('due_date 값: $dueDateValue, 타입: ${dueDateValue.runtimeType}');
        
        if (dueDateValue is String) {
          parsedDueDate = DateTime.parse(dueDateValue);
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
      if (daysToAdd == 0 && lectureDate.isBefore(now)) {
        daysToAdd = 7; // 오늘 강의가 이미 지났으면 다음 주
      }
      
      lectureDate = lectureDate.add(Duration(days: daysToAdd));
      return lectureDate;
    } catch (e) {
      return null;
    }
  }
}

class HomeTab extends StatefulWidget {
  const HomeTab({super.key});

  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> {
  final _storage = const FlutterSecureStorage();
  List<Lecture> _lectures = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadLectures();  // 서버 통신 활성화

  }
  


  // 토큰 갱신
  Future<bool> _refreshToken() async {
    try {
      final refreshToken = await _storage.read(key: 'refresh_token');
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
          await _storage.write(key: 'access_token', value: newAccessToken);
          if (newRefreshToken != null) {
            await _storage.write(key: 'refresh_token', value: newRefreshToken);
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
      final accessToken = await _storage.read(key: 'access_token');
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

  // 다음 강의 찾기
  Lecture? _getNextLecture() {
    print('_getNextLecture 호출. 총 강의 수: ${_lectures.length}');
    if (_lectures.isEmpty) return null;
    
    final now = DateTime.now();
    print('현재 시간: $now');
    
    Lecture? nextLecture;
    DateTime? nextTime;
    
    for (final lecture in _lectures) {
      print('강의 확인: ${lecture.name}, 스케줄: ${lecture.schedule}');
      final lectureTime = lecture.getNextDateTime();
      print('계산된 강의 시간: $lectureTime');
      
      if (lectureTime != null && lectureTime.isAfter(now)) {
        print('${lecture.name}이 다음 강의 후보');
        if (nextTime == null || lectureTime.isBefore(nextTime)) {
          nextLecture = lecture;
          nextTime = lectureTime;
          print('${lecture.name}을 다음 강의로 선택');
        }
      } else {
        print('${lecture.name}은 이미 지났거나 시간 계산 실패');
      }
    }
    
    print('최종 선택된 다음 강의: ${nextLecture?.name ?? '없음'}');
    return nextLecture;
  }

  // 강의 정보 위젯 빌드
  Widget _buildLectureInfo() {
    print('_buildLectureInfo 호출됨. 강의 수: ${_lectures.length}');
    final nextLecture = _getNextLecture();
    print('다음 강의: ${nextLecture?.name ?? '없음'}');
    
    if (nextLecture == null) {
      return const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '다음 강의',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
          SizedBox(height: 8),
          Text(
            '예정된 강의가 없습니다',
            style: TextStyle(
              fontSize: 16,
              color: Colors.black54,
            ),
          ),
        ],
      );
    }

    // 과제 마감일 포맷팅
    String? formattedDueDate;
    if (nextLecture.nearestAssignment?.dueDate != null) {
      final dueDate = nextLecture.nearestAssignment!.dueDate!;
      final now = DateTime.now();
      final difference = dueDate.difference(now);
      
      if (difference.inDays > 0) {
        formattedDueDate = '${difference.inDays}일 후 마감';
      } else if (difference.inHours > 0) {
        formattedDueDate = '${difference.inHours}시간 후 마감';
      } else if (difference.inMinutes > 0) {
        formattedDueDate = '${difference.inMinutes}분 후 마감';
      } else if (difference.isNegative) {
        formattedDueDate = '마감됨';
      } else {
        formattedDueDate = '곧 마감';
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(nextLecture.professorName, style: const TextStyle(fontSize: 15)),
            const Spacer(),
            Text(nextLecture.schedule, style: const TextStyle(fontSize: 15)),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          nextLecture.name,
          style: const TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 17,
          ),
        ),
        const SizedBox(height: 2),
        // 과제 설명
        if (nextLecture.nearestAssignment?.description != null && nextLecture.nearestAssignment!.description.isNotEmpty)
          Text(
            nextLecture.nearestAssignment!.description.length > 30 
                ? '${nextLecture.nearestAssignment!.description.substring(0, 30)}...'
                : nextLecture.nearestAssignment!.description,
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
        // 과제 마감일 표시
        if (formattedDueDate != null) ...[
          const SizedBox(height: 2),
          Text(
            formattedDueDate,
            style: TextStyle(
              fontSize: 13,
              // color: nextLecture.nearestAssignment!.dueDate!.difference(DateTime.now()).inDays <= 1 
              //     ? Colors.red.shade600  // 1일 이하 남으면 빨간색
              //     : Colors.orange.shade700, // 그 외에는 주황색
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final menuItems = [
      '이러닝',
      '종합정보',
      '포털',
      '학생증',
      '학교공지',
      '학과공지',
      '개인정보',
      '성적조회',
      '학점',
      '장학금'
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
                        height: 90,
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
                  // 시간표 카드
                  Expanded(
                    child: Container(
                      padding:
                          const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF3F4F6),
                        borderRadius: BorderRadius.circular(18),
                      ),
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
                ],
              ),
              const SizedBox(height: 18),

              // 식단 카드
              Container(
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
                        children: const [
                          Text(
                            '조식',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 17,
                            ),
                          ),
                          SizedBox(height: 6),
                          Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(
                                  text: '마파두부덮밥\n',
                                  style: TextStyle(
                                      fontWeight: FontWeight.w700, fontSize: 16),
                                ),
                                TextSpan(text: '계란파국\n'),
                                TextSpan(text: '탕수육&후르츠소스\n'),
                                TextSpan(text: '단무지부추무침\n'),
                                TextSpan(text: '배추김치'),
                              ],
                            ),
                            style: TextStyle(fontSize: 15, height: 1.3),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.asset(
                        'assets/meal_sample.jpg',
                        width: 90,
                        height: 90,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) => Container(
                          width: 90,
                          height: 90,
                          color: Colors.grey.shade200,
                          child: const Icon(Icons.restaurant,
                              size: 32, color: Colors.grey),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              // ✅ 메뉴 그리드 (Material + InkWell → 리플 효과 적용)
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
                  return Material(
                    color: const Color(0xFFEAEAEA),
                    borderRadius: BorderRadius.circular(14),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => Scaffold(
                              appBar: AppBar(
                                title: Text(menuItems[idx]),
                              ),
                              body: Center(
                                child: Text(
                                  '${menuItems[idx]} 페이지',
                                  style: const TextStyle(fontSize: 24),
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end, // 하단 정렬
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: Text(
                                menuItems[idx],
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.black87,
                                ),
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
}
