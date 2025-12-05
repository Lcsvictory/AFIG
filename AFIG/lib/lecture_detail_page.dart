import 'package:flutter/material.dart';
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'models/timetable_models.dart';
import 'utils/storage.dart';
import 'assignment_submit_page.dart';

class LectureDetailPage extends StatefulWidget {
  final int lectureId;

  const LectureDetailPage({
    super.key,
    required this.lectureId,
  });

  @override
  State<LectureDetailPage> createState() => _LectureDetailPageState();
}

class _LectureDetailPageState extends State<LectureDetailPage> {
  final String _baseUrl = 'http://lcsvictory.cloud:5250';
  LectureDetail? _lectureDetail;
  bool _isLoading = true;
  final Map<int, Submission?> _submissions = {}; // assignment.id -> Submission

  @override
  void initState() {
    super.initState();
    _loadLectureDetail();
  }

  Future<void> _loadLectureDetail() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final accessToken = await secureStorage.read(key: accessTokenKey);
      if (accessToken == null) return;

      final response = await http.get(
        Uri.parse('$_baseUrl/student/lectures/${widget.lectureId}'),
        headers: {
          'Authorization': 'Bearer $accessToken',
          'Content-Type': 'application/json',
        },
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = jsonDecode(utf8.decode(response.bodyBytes));
        final lectureDetail = LectureDetail.fromJson(data);

        if (mounted) {
          setState(() {
            _lectureDetail = lectureDetail;
            _isLoading = false;
          });
          
          // 제출완료된 과제들의 제출 정보 불러오기
          _loadSubmissions(lectureDetail.assignments);
        }
      }
    } catch (e) {
      print('강의 상세 로드 에러: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  // 제출된 과제 정보 불러오기
  Future<void> _loadSubmissions(List<Assignment> assignments) async {
    try {
      final accessToken = await secureStorage.read(key: accessTokenKey);
      if (accessToken == null) return;

      print('=== 제출 정보 로드 시작 ===');
      print('총 과제 수: ${assignments.length}');

      for (var assignment in assignments) {
        print('과제 ID: ${assignment.id}, 제목: ${assignment.title}, 상태: ${assignment.status}');
        
        // 제출 완료된 과제만 불러오기 (status 기준으로 체크)
        if (assignment.status == '제출완료' || assignment.status == '지각제출') {
          try {
            final url = '$_baseUrl/student/assignments/${assignment.id}/submission';
            print('제출 정보 요청: $url');
            
            final response = await http.get(
              Uri.parse(url),
              headers: {
                'Authorization': 'Bearer $accessToken',
                'Content-Type': 'application/json',
              },
            ).timeout(const Duration(seconds: 10));

            print('응답 상태 코드: ${response.statusCode}');

            if (response.statusCode == 200) {
              final data = jsonDecode(utf8.decode(response.bodyBytes));
              print('받은 데이터: $data');
              
              final submission = Submission.fromJson(data);
              print('파싱된 제출 정보 - ID: ${submission.submissionId}, 파일 수: ${submission.files.length}');

              if (mounted) {
                setState(() {
                  _submissions[assignment.id] = submission;
                });
                print('_submissions에 저장 완료: assignment.id=${assignment.id}');
              }
            } else {
              print('제출 정보 조회 실패: ${response.statusCode}');
            }
          } catch (e) {
            print('과제 ${assignment.id} 제출 정보 로드 실패: $e');
            // 개별 과제 로드 실패 시 계속 진행
            continue;
          }
        }
      }
      
      print('=== 제출 정보 로드 완료 ===');
      print('저장된 제출 정보 수: ${_submissions.length}');
      print('_submissions 키: ${_submissions.keys.toList()}');
    } catch (e) {
      print('제출 정보 로드 에러: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Container(
        constraints: const BoxConstraints(maxHeight: 600),
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : _buildContent(),
      ),
    );
  }

  Widget _buildContent() {
    if (_lectureDetail == null) {
      return const Center(child: Text('강의 정보를 불러올 수 없습니다'));
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // 헤더
        Padding(
          padding: const EdgeInsets.all(16.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                '강의 정보',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        // 내용
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildSection('과목정보', _buildLectureInfo()),
                const SizedBox(height: 16),
                _buildSection('교수정보', _buildProfessorInfo()),
                const SizedBox(height: 16),
                _buildSection('과제정보', _buildAssignmentInfo()),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSection(String title, Widget content) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: Colors.black87,
          ),
        ),
        const SizedBox(height: 8),
        content,
      ],
    );
  }

  Widget _buildLectureInfo() {
    final lecture = _lectureDetail!.lecture;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildInfoRow(lecture.subjectName, lecture.schedule),
          const SizedBox(height: 4),
          _buildInfoRow("강의실", lecture.classroom),
          // Text(
          //   lecture.classroom,
          //   style: TextStyle(
          //     fontSize: 13,
          //     color: Colors.grey.shade700,
          //   ),
          // ),
        ],
      ),
    );
  }

  Widget _buildProfessorInfo() {
    final professor = _lectureDetail!.professor;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildInfoRow('교수명', professor.name.isNotEmpty ? professor.name : '-'),
          _buildInfoRow('이메일', professor.email.isNotEmpty ? professor.email : '-'),
          _buildInfoRow('연락처', professor.phone.isNotEmpty ? professor.phone : '-'),
          _buildInfoRow('연구실', professor.office.isNotEmpty ? professor.office : '-'),
        ],
      ),
    );
  }

  Widget _buildAssignmentInfo() {
    if (_lectureDetail!.assignments.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.grey.shade50,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.grey.shade300),
        ),
        child: const Center(
          child: Text(
            '과제 정보가 없습니다.',
            style: TextStyle(
              fontSize: 14,
              color: Colors.black54,
            ),
          ),
        ),
      );
    }

    // 현재 날짜
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    // 과제를 마감일 기준으로 분류
    final futureAssignments = <Assignment>[];
    final pastAssignments = <Assignment>[];

    for (var assignment in _lectureDetail!.assignments) {
      final dueDate = DateTime(
        assignment.dueDate.year,
        assignment.dueDate.month,
        assignment.dueDate.day,
      );
      
      if (dueDate.isBefore(today)) {
        pastAssignments.add(assignment);
      } else {
        futureAssignments.add(assignment);
      }
    }

    // 미래 과제: 제목 가나다순 정렬
    futureAssignments.sort((a, b) => a.title.compareTo(b.title));
    
    // 과거 과제: 오래된 순 정렬 (가장 오래된 것이 왼쪽)
    pastAssignments.sort((a, b) => a.dueDate.compareTo(b.dueDate));

    // 모든 과제가 없으면 "과제 정보가 없습니다" 표시 (슬라이드 불가)
    if (futureAssignments.isEmpty && pastAssignments.isEmpty) {
      return Container(
        height: 300,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.grey.shade50,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.grey.shade300),
        ),
        child: const Center(
          child: Text(
            '과제 정보가 없습니다.',
            style: TextStyle(
              fontSize: 14,
              color: Colors.black54,
            ),
          ),
        ),
      );
    }

    // 모든 과제를 하나의 리스트로 합침 (과거 과제 + 미래 과제)
    final allAssignments = [...pastAssignments, ...futureAssignments];
    
    // 초기 페이지 설정
    // - 미래 과제가 있으면: 미래 과제의 첫 번째 (과거 과제 개수)
    // - 미래 과제가 없고 과거 과제만 있으면: 과거 과제의 마지막
    final initialPage = futureAssignments.isNotEmpty 
        ? pastAssignments.length 
        : allAssignments.length - 1;

    // PageView로 페이지 단위 슬라이드
    return Column(
      children: [
        SizedBox(
          height: 300,
          child: PageView.builder(
            controller: PageController(initialPage: initialPage),
            itemCount: allAssignments.length,
            itemBuilder: (context, index) {
              final assignment = allAssignments[index];
              final isPast = assignment.dueDate.isBefore(today);
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: _buildAssignmentPage(assignment, isPast: isPast),
              );
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (pastAssignments.isNotEmpty) ...[
                Icon(Icons.arrow_back, size: 12, color: Colors.grey.shade600),
                const SizedBox(width: 4),
                Text(
                  '이전 과제',
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.grey.shade600,
                  ),
                ),
                const SizedBox(width: 8),
              ],
              Text(
                '좌우 스와이프',
                style: TextStyle(
                  fontSize: 11,
                  color: Colors.grey.shade600,
                  fontStyle: FontStyle.italic,
                ),
              ),
              if (futureAssignments.length > 1) ...[
                const SizedBox(width: 8),
                Text(
                  '다른 과제',
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.grey.shade600,
                  ),
                ),
                const SizedBox(width: 4),
                Icon(Icons.arrow_forward, size: 12, color: Colors.grey.shade600),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildAssignmentPage(Assignment assignment, {bool isPast = false}) {
    // 참고자료 필터링 (현재 과제의 참고자료만)
    final materials = _lectureDetail!.materials
        .where((m) => m.assignmentId == assignment.id)
        .toList();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isPast ? Colors.grey.shade50 : Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isPast ? Colors.grey.shade400 : Colors.grey.shade300,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 과제 제목과 상태
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  assignment.title,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: isPast ? Colors.grey.shade600 : Colors.black,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              _buildStatusBadge(assignment.status),
            ],
          ),
          const SizedBox(height: 12),
          // 마감일
          Row(
            children: [
              Icon(
                Icons.calendar_today,
                size: 14,
                color: isPast ? Colors.grey.shade500 : Colors.grey.shade600,
              ),
              const SizedBox(width: 6),
              Text(
                '마감일: ${assignment.getFormattedDueDate()}',
                style: TextStyle(
                  fontSize: 13,
                  color: isPast ? Colors.grey.shade500 : Colors.grey.shade700,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // 과제 설명
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '과제 설명',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: isPast ? Colors.grey.shade500 : Colors.grey.shade700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    assignment.description.isNotEmpty 
                        ? assignment.description 
                        : '-',
                    style: TextStyle(
                      fontSize: 12,
                      color: isPast ? Colors.grey.shade500 : Colors.grey.shade700,
                    ),
                  ),
                  // 참고자료 섹션 (있을 경우에만 표시)
                  if (materials.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Text(
                      '참고자료',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: isPast ? Colors.grey.shade500 : Colors.grey.shade700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: isPast ? Colors.grey.shade100 : Colors.blue.shade50,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: isPast ? Colors.grey.shade300 : Colors.blue.shade200,
                        ),
                      ),
                      child: Column(
                        children: materials.map((material) {
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: InkWell(
                              onTap: () => _downloadMaterial(material),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.attach_file,
                                    size: 16,
                                    color: isPast ? Colors.grey.shade400 : Colors.blue.shade700,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      material.filename,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: isPast ? Colors.grey.shade600 : Colors.blue.shade800,
                                        decoration: TextDecoration.underline,
                                      ),
                                    ),
                                  ),
                                  Icon(
                                    Icons.download,
                                    size: 14,
                                    color: isPast ? Colors.grey.shade400 : Colors.blue.shade600,
                                  ),
                                ],
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ],
                  // 내가 제출한 과제 섹션 (제출 완료된 경우에만 표시)
                  if (_submissions.containsKey(assignment.id) && 
                      _submissions[assignment.id] != null) ...[
                    const SizedBox(height: 16),
                    Text(
                      '내가 제출한 과제',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: isPast ? Colors.grey.shade500 : Colors.grey.shade700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    _buildMySubmissionSection(_submissions[assignment.id]!, isPast),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          // 버튼
          Align(
            alignment: Alignment.centerRight,
            child: ElevatedButton(
              onPressed: isPast ? null : () => _navigateToSubmitPage(assignment),
              style: ElevatedButton.styleFrom(
                backgroundColor: assignment.status == '미제출'
                    ? Color(0xFF1565C0)
                    : Colors.grey.shade600,
                disabledBackgroundColor: Colors.grey.shade400,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
              ),
              child: Text(
                isPast 
                    ? '마감됨' 
                    : (assignment.status == '미제출' ? '과제 제출' : '과제 수정'),
                style: const TextStyle(fontSize: 13, color: Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusBadge(String status) {
    Color color;
    switch (status) {
      case '제출완료':
        color = Colors.green;
        break;
      case '지각제출':
        color = Colors.orange;
        break;
      default:
        color = Colors.red;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: color),
      ),
      child: Text(
        status,
        style: TextStyle(
          fontSize: 11,
          color: color,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }


  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                color: Colors.black,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 13,
                color: Colors.black87,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _navigateToSubmitPage(Assignment assignment) async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AssignmentSubmitPage(assignment: assignment),
      ),
    );

    if (result == true) {
      // 제출 성공 시 강의 상세 재로드
      _loadLectureDetail();
    }
  }

  Future<void> _downloadMaterial(CourseMaterial material) async {
    try {
      // Android 저장소 권한 확인 및 요청
      if (Platform.isAndroid) {
        final status = await Permission.storage.status;
        if (!status.isGranted) {
          final result = await Permission.storage.request();
          if (!result.isGranted) {
            // Android 13+ 에서는 미디어 권한도 확인
            final mediaStatus = await Permission.manageExternalStorage.status;
            if (!mediaStatus.isGranted) {
              final mediaResult = await Permission.manageExternalStorage.request();
              if (!mediaResult.isGranted) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('저장소 권한이 필요합니다. 설정에서 권한을 허용해주세요.')),
                  );
                  await openAppSettings();
                }
                return;
              }
            }
          }
        }
      }

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('다운로드 중...')),
      );

      final accessToken = await secureStorage.read(key: accessTokenKey);
      if (accessToken == null) return;

      Directory? directory;
      if (Platform.isAndroid) {
        directory = Directory('/storage/emulated/0/Download');
        if (!await directory.exists()) {
          directory = await getExternalStorageDirectory();
        }
      } else if (Platform.isIOS) {
        directory = await getApplicationDocumentsDirectory();
      }

      if (directory == null) {
        throw Exception('저장 경로를 찾을 수 없습니다');
      }

      final dio = Dio();
      
      // 파일명에서 경로 구분자(\ 또는 /) 제거하고 순수 파일명만 추출
      String safeFilename = material.filename
          .replaceAll('\\', '/')  // Windows 경로 구분자를 Unix 스타일로 변환
          .split('/')              // 경로 분리
          .last;                    // 마지막 부분(순수 파일명)만 추출
      
      final filePath = '${directory.path}/$safeFilename';
      
      final downloadUrl = '$_baseUrl/student/materials/${material.id}/download';
      print('다운로드 시작: $downloadUrl');
      print('Material ID: ${material.id}');
      print('저장 경로: $filePath');

      await dio.download(
        downloadUrl,
        filePath,
        options: Options(
          responseType: ResponseType.bytes,
          headers: {'Authorization': 'Bearer $accessToken'},
        ),
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('다운로드 완료\n위치: ${directory.path}/$safeFilename'),
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } catch (e) {
      print('다운로드 에러: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('다운로드 실패: $e')),
        );
      }
    }
  }

  // 내가 제출한 과제 섹션 UI
  Widget _buildMySubmissionSection(Submission submission, bool isPast) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: isPast ? Colors.grey.shade100 : Colors.green.shade50,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: isPast ? Colors.grey.shade300 : Colors.green.shade300,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 제출 일시
          Row(
            children: [
              Icon(
                Icons.check_circle,
                size: 14,
                color: isPast ? Colors.grey.shade500 : Colors.green.shade700,
              ),
              const SizedBox(width: 6),
              Text(
                '제출 완료: ${_formatSubmittedAt(submission.submittedAt)}',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: isPast ? Colors.grey.shade600 : Colors.green.shade800,
                ),
              ),
            ],
          ),
          // 제출 설명 (있을 경우)
          if (submission.description.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              submission.description,
              style: TextStyle(
                fontSize: 11,
                color: isPast ? Colors.grey.shade600 : Colors.grey.shade700,
              ),
            ),
          ],
          // 제출 파일 목록
          if (submission.files.isNotEmpty) ...[
            const SizedBox(height: 8),
            const Divider(height: 1),
            const SizedBox(height: 8),
            ...submission.files.map((file) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: InkWell(
                  onTap: () => _downloadSubmissionFile(file),
                  child: Row(
                    children: [
                      Icon(
                        Icons.attach_file,
                        size: 16,
                        color: isPast ? Colors.grey.shade400 : Colors.green.shade700,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          file.filename,
                          style: TextStyle(
                            fontSize: 12,
                            color: isPast ? Colors.grey.shade600 : Colors.green.shade800,
                            decoration: TextDecoration.underline,
                          ),
                        ),
                      ),
                      Icon(
                        Icons.download,
                        size: 14,
                        color: isPast ? Colors.grey.shade400 : Colors.green.shade600,
                      ),
                    ],
                  ),
                ),
              );
            }),
          ],
        ],
      ),
    );
  }

  // 제출 일시 포맷팅
  String _formatSubmittedAt(DateTime dateTime) {
    return '${dateTime.year}/${dateTime.month.toString().padLeft(2, '0')}/${dateTime.day.toString().padLeft(2, '0')} '
           '${dateTime.hour.toString().padLeft(2, '0')}:${dateTime.minute.toString().padLeft(2, '0')}';
  }

  // 제출된 파일 다운로드
  Future<void> _downloadSubmissionFile(SubmissionFile file) async {
    try {
      // Android 저장소 권한 확인 및 요청
      if (Platform.isAndroid) {
        final status = await Permission.storage.status;
        if (!status.isGranted) {
          final result = await Permission.storage.request();
          if (!result.isGranted) {
            // Android 13+ 에서는 미디어 권한도 확인
            final mediaStatus = await Permission.manageExternalStorage.status;
            if (!mediaStatus.isGranted) {
              final mediaResult = await Permission.manageExternalStorage.request();
              if (!mediaResult.isGranted) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('저장소 권한이 필요합니다. 설정에서 권한을 허용해주세요.')),
                  );
                  await openAppSettings();
                }
                return;
              }
            }
          }
        }
      }

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('다운로드 중...')),
      );

      final accessToken = await secureStorage.read(key: accessTokenKey);
      if (accessToken == null) return;

      Directory? directory;
      if (Platform.isAndroid) {
        directory = Directory('/storage/emulated/0/Download');
        if (!await directory.exists()) {
          directory = await getExternalStorageDirectory();
        }
      } else if (Platform.isIOS) {
        directory = await getApplicationDocumentsDirectory();
      }

      if (directory == null) {
        throw Exception('저장 경로를 찾을 수 없습니다');
      }

      final dio = Dio();
      
      // 파일명에서 경로 구분자(\ 또는 /) 제거하고 순수 파일명만 추출
      String safeFilename = file.filename
          .replaceAll('\\', '/')  // Windows 경로 구분자를 Unix 스타일로 변환
          .split('/')              // 경로 분리
          .last;                    // 마지막 부분(순수 파일명)만 추출
      
      final filePath = '${directory.path}/$safeFilename';
      
      print('제출 파일 다운로드 시작: ${file.fileUrl}');
      print('저장 경로: $filePath');

      await dio.download(
        file.fileUrl,
        filePath,
        options: Options(
          responseType: ResponseType.bytes,
          headers: {'Authorization': 'Bearer $accessToken'},
        ),
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('다운로드 완료\n위치: ${directory.path}/$safeFilename'),
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } catch (e) {
      print('다운로드 에러: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('다운로드 실패: $e')),
        );
      }
    }
  }
}
