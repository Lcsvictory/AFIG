import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'utils/storage.dart'; // 통합 스토리지

const String baseUrl = 'http://lcsvictory.cloud:5250';
const String loginEndpoint = '/login';
const String attendanceEndpoint = '/attendance';



class MyInfoPage extends StatefulWidget {
  const MyInfoPage({super.key});

  @override
  State<MyInfoPage> createState() => _MyInfoPageState();
}

class _MyInfoPageState extends State<MyInfoPage> {
  Map<String, dynamic>? _userInfo;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadUserInfo();
  }

  // 사용자 정보 로드
  Future<void> _loadUserInfo() async {
    try {
      final accessToken = await secureStorage.read(key: accessTokenKey);
      if (accessToken == null) return;

      final response = await http.get(
        Uri.parse('$baseUrl/students/me'),
        headers: {
          'Authorization': 'Bearer $accessToken',
          'Content-Type': 'application/json',
        },
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = jsonDecode(utf8.decode(response.bodyBytes));
        if (mounted) {
          setState(() {
            _userInfo = data;
            _isLoading = false;
          });
        }
      }
    } catch (e) {
      print('사용자 정보 로드 에러: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _logout() async {
    try {
      // 1. 서버에 로그아웃 요청 보내기 (선택적이지만 권장)
      //    서버가 refresh token을 무효화하는 등의 처리를 할 수 있습니다.
      print('🗑️ [LOGOUT-DEBUG] Storage 인스턴스: ${secureStorage.hashCode}');
      
      final accessToken = await secureStorage.read(key: accessTokenKey);
      final refreshToken = await secureStorage.read(key: refreshTokenKey);
      final studentNumber = await secureStorage.read(key: studentNumberKey);
      
      print('🔓 로그아웃 시작 - 사용자: $studentNumber');
      print('🗑️ [LOGOUT-DEBUG] 삭제할 토큰: $accessToken');
      
      if (accessToken != null && refreshToken != null) {
        await http.post(
          Uri.parse('$baseUrl/logout'),
          headers: {
            'Authorization': 'Bearer $accessToken', // Authorization 헤더에 access_token
            'Content-Type': 'application/json',
          },
          body: jsonEncode({
            'access_token': accessToken,   // body에도 access_token 포함
            'refresh_token': refreshToken, // body에 refresh_token 포함
          }),
        );
      }
    } catch (e) {
      // 서버 통신 중 오류가 발생해도 클라이언트에서는 로그아웃을 계속 진행합니다.
      debugPrint("로그아웃 요청 실패: $e");
    } finally {
      // 2. 로컬 저장소에 저장된 토큰 모두 삭제
      print('🗑️ [LOGOUT-DEBUG] 토큰 삭제 시작...');
      
      await secureStorage.delete(key: accessTokenKey);
      await secureStorage.delete(key: refreshTokenKey);
      await secureStorage.delete(key: studentNumberKey);
      
      // 삭제 후 확인
      final checkToken = await secureStorage.read(key: accessTokenKey);
      print('🗑️ [LOGOUT-DEBUG] 삭제 후 읽기: ${checkToken ?? "NULL (삭제 성공)"}');
      if (checkToken != null) {
        print('⚠️ [LOGOUT-DEBUG] 경고: 토큰이 삭제되지 않았습니다! $checkToken');
      }
      
      print('✅ 로그아웃 완료 - 모든 토큰 삭제');

      // 3. 로그인 화면으로 이동 (mounted 체크 추가)
      if (context.mounted) {
        Navigator.of(context)
            .pushNamedAndRemoveUntil('/login', (route) => false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('내 정보')),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 프로필 헤더
                  Center(
                        child: Column(
                          children: [
                            const CircleAvatar(
                              radius: 50,
                              backgroundColor: Color(0xFF1565C0),
                              child: Icon(
                                Icons.person,
                                size: 60,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              _userInfo?['name'] ?? '이름 없음',
                              style: const TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _userInfo?['nickname'] ?? '닉네임 없음',
                              style: const TextStyle(
                                fontSize: 16,
                                color: Colors.black54,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 32),
                      
                      // 기본 정보
                      _buildInfoSection('기본 정보', [
                        _buildInfoRow('학번', _userInfo?['student_number']),
                        _buildInfoRow('학과', _userInfo?['major']),
                        _buildInfoRow('학년', '${_userInfo?['grade'] ?? '-'}학년'),
                        _buildInfoRow('학적 상태', _userInfo?['academic_status']),
                        _buildInfoRow('필요 년수', '${_userInfo?['degree_type']}년제'),
                        _buildInfoRow('입학일', _userInfo?['admission_date']),
                      ]),
                      
                      const SizedBox(height: 24),
                      
                      // 연락처 정보
                      _buildInfoSection('연락처 정보', [
                        _buildInfoRow('이메일', _userInfo?['email']),
                        _buildInfoRow('휴대폰', _userInfo?['phone_number']),
                        _buildInfoRow('주소', _userInfo?['address']),
                      ]),
                      
                      const SizedBox(height: 24),
                      
                      // 보호자 정보
                      _buildInfoSection('보호자 정보', [
                        _buildInfoRow('보호자 성명', _userInfo?['parents_name']),
                        _buildInfoRow('보호자 연락처', _userInfo?['parents_phone_number']),
                      ]),
                      
                      const SizedBox(height: 24),
                      
                      // 기타 정보
                      _buildInfoSection('기타 정보', [
                        _buildInfoRow('계좌번호', _userInfo?['account_number']),
                        _buildInfoRow('익명 설정', (_userInfo?['is_anonymous'] == 1 || _userInfo?['is_anonymous'] == true) ? '익명' : '실명'),
                      ]),
                      
                      const SizedBox(height: 40),
                      
                      // 로그아웃 버튼
                      Center(
                        child: FilledButton(
                          onPressed: _logout,
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 16),
                            backgroundColor: const Color(0xFF0A4EB7),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                            textStyle: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          child: const Text('로그아웃'),
                        ),
                      ),
                      
                      const SizedBox(height: 20),
                    ],
                  ),
                ),
    );
  }

  // 정보 섹션 빌더
  Widget _buildInfoSection(String title, List<Widget> children) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Color(0xFF1565C0),
          ),
        ),
        const SizedBox(height: 12),
        Container(
          decoration: BoxDecoration(
            color: const Color(0xFFF3F4F6),
            borderRadius: BorderRadius.circular(12),
          ),
          padding: const EdgeInsets.all(16),
          child: Column(
            children: children,
          ),
        ),
      ],
    );
  }

  // 정보 행 빌더
  Widget _buildInfoRow(String label, dynamic value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 14,
                color: Colors.black54,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value?.toString() ?? '-',
              style: const TextStyle(
                fontSize: 14,
                color: Colors.black87,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
