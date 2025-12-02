import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'utils/storage.dart'; // 통합 스토리지
// import 'services/background_token_service.dart'; // 백그라운드 서비스
// import 'services/fcm_service.dart'; // FCM 서비스
import 'screens/notification_settings_screen.dart'; // 알림 설정 화면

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
  bool _isEditMode = false;
  
  // 편집용 컨트롤러
  final TextEditingController _nicknameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _addressController = TextEditingController();
  final TextEditingController _parentsNameController = TextEditingController();
  final TextEditingController _parentsPhoneController = TextEditingController();
  final TextEditingController _accountNumberController = TextEditingController();
  int? _isAnonymous;

  @override
  void initState() {
    super.initState();
    _loadUserInfo();
  }

  @override
  void dispose() {
    _nicknameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    _parentsNameController.dispose();
    _parentsPhoneController.dispose();
    _accountNumberController.dispose();
    super.dispose();
  }

  // 전화번호 포맷팅 함수 (010-1234-5678)
  String _formatPhoneNumber(String? phone) {
    if (phone == null || phone.isEmpty) return '-';
    
    // 숫자만 추출
    String numbers = phone.replaceAll(RegExp(r'[^0-9]'), '');
    
    // 11자리 전화번호인 경우 (010-1234-5678)
    if (numbers.length == 11) {
      return '${numbers.substring(0, 3)}-${numbers.substring(3, 7)}-${numbers.substring(7)}';
    }
    // 10자리 전화번호인 경우 (02-1234-5678)
    else if (numbers.length == 10) {
      return '${numbers.substring(0, 2)}-${numbers.substring(2, 6)}-${numbers.substring(6)}';
    }
    // 9자리 이하인 경우 (지역번호 포함 일반 전화)
    else if (numbers.length == 9) {
      return '${numbers.substring(0, 2)}-${numbers.substring(2, 5)}-${numbers.substring(5)}';
    }
    
    // 그 외의 경우 원본 반환
    return phone;
  }

  // 편집 모드 시작
  void _startEditMode() {
    if (_userInfo != null) {
      setState(() {
        _isEditMode = true;
        _nicknameController.text = _userInfo?['nickname'] ?? '';
        _emailController.text = _userInfo?['email'] ?? '';
        _phoneController.text = _userInfo?['phone_number'] ?? '';
        _addressController.text = _userInfo?['address'] ?? '';
        _parentsNameController.text = _userInfo?['parents_name'] ?? '';
        _parentsPhoneController.text = _userInfo?['parents_phone_number'] ?? '';
        _accountNumberController.text = _userInfo?['account_number'] ?? '';
        _isAnonymous = _userInfo?['is_anonymous'] == 1 || _userInfo?['is_anonymous'] == true ? 1 : 0;
      });
    }
  }

  // 편집 취소
  void _cancelEdit() {
    setState(() {
      _isEditMode = false;
    });
  }

  // 정보 저장
  Future<void> _saveUserInfo() async {
    try {
      final accessToken = await secureStorage.read(key: accessTokenKey);
      if (accessToken == null) return;

      final response = await http.put(
        Uri.parse('$baseUrl/students/me'),
        headers: {
          'Authorization': 'Bearer $accessToken',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'nickname': _nicknameController.text,
          'email': _emailController.text,
          'phone_number': _phoneController.text,
          'address': _addressController.text,
          'parents_name': _parentsNameController.text,
          'parents_phone_number': _parentsPhoneController.text,
          'account_number': _accountNumberController.text,
          'is_anonymous': _isAnonymous,
        }),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('정보가 수정되었습니다.')),
          );
          setState(() {
            _isEditMode = false;
          });
          await _loadUserInfo();
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('정보 수정에 실패했습니다.')),
          );
        }
      }
    } catch (e) {
      print('정보 수정 에러: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('네트워크 오류가 발생했습니다.')),
        );
      }
    }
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
        
        // 디버그: 서버 응답 확인
        print('📋 서버 응답 데이터: $data');
        print('📋 학과 필드 확인 - department: ${data['department']}, major: ${data['major']}');
        
        // department 필드가 없으면 major 필드 사용 (하위 호환성)
        if (data['department'] == null && data['major'] != null) {
          data['department'] = data['major'];
        }
        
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
      final deviceToken = await secureStorage.read(key: 'fcm_token'); // FCM 토큰
      
      print('🔓 로그아웃 시작 - 사용자: $studentNumber');
      print('🗑️ [LOGOUT-DEBUG] 삭제할 토큰: $accessToken');
      print('🗑️ [LOGOUT-DEBUG] FCM 토큰: ${deviceToken != null ? '${deviceToken.substring(0, 20)}...' : 'NULL'}');
      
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
            'device_token': deviceToken,   // FCM 토큰 (서버에서 fcm_tokens 테이블에서 삭제)
          }),
        );
      }
    } catch (e) {
      // 서버 통신 중 오류가 발생해도 클라이언트에서는 로그아웃을 계속 진행합니다.
      debugPrint("로그아웃 요청 실패: $e");
    } finally {
      // 2. 백그라운드 토큰 갱신 서비스 중지
      // await BackgroundTokenService.stop();
      
      // 3. 로컬 저장소에 저장된 모든 정보 삭제
      print('🗑️ [LOGOUT-DEBUG] 토큰 및 로그인 정보 삭제 시작...');
      
      await secureStorage.delete(key: accessTokenKey);
      await secureStorage.delete(key: refreshTokenKey);
      await secureStorage.delete(key: studentNumberKey);
      await secureStorage.delete(key: savedUsernameKey);
      await secureStorage.delete(key: savedPasswordKey);
      await secureStorage.delete(key: 'fcm_token'); // FCM 토큰도 삭제
      
      // 삭제 후 확인
      final checkToken = await secureStorage.read(key: accessTokenKey);
      print('🗑️ [LOGOUT-DEBUG] 삭제 후 읽기: ${checkToken ?? "NULL (삭제 성공)"}');
      if (checkToken != null) {
        print('⚠️ [LOGOUT-DEBUG] 경고: 토큰이 삭제되지 않았습니다! $checkToken');
      }
      
      print('✅ 로그아웃 완료 - 모든 토큰 및 로그인 정보 삭제');

      // 4. 로그인 화면으로 이동 (mounted 체크 추가)
      if (context.mounted) {
        Navigator.of(context)
            .pushNamedAndRemoveUntil('/login', (route) => false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditMode ? '내 정보 수정' : '내 정보'),
        actions: _isEditMode
            ? [
                TextButton(
                  onPressed: _cancelEdit,
                  child: const Text(
                    '취소',
                    style: TextStyle(color: Colors.black),
                  ),
                ),
                TextButton(
                  onPressed: _saveUserInfo,
                  child: const Text(
                    '저장',
                    style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold),
                  ),
                ),
              ]
            : null,
      ),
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
                            // 닉네임 편집 가능
                            _isEditMode
                                ? Container(
                                    width: 200,
                                    child: TextField(
                                      controller: _nicknameController,
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        fontSize: 16,
                                        color: Colors.black87,
                                      ),
                                      decoration: const InputDecoration(
                                        isDense: true,
                                        contentPadding: EdgeInsets.symmetric(vertical: 8, horizontal: 12),
                                        border: OutlineInputBorder(),
                                        hintText: '닉네임',
                                      ),
                                    ),
                                  )
                                : Text(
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
                        _buildInfoRow('학번', _userInfo?['student_number'], isEditable: false),
                        _buildInfoRow('학과', _userInfo?['department'], isEditable: false),
                        _buildInfoRow('학년', '${_userInfo?['grade'] ?? '-'}학년', isEditable: false),
                        _buildInfoRow('학적 상태', _userInfo?['academic_status'], isEditable: false),
                        _buildInfoRow('필요 년수', '${_userInfo?['degree_type']}년제', isEditable: false),
                        _buildInfoRow('입학일', _userInfo?['admission_date'], isEditable: false),
                      ]),
                      
                      const SizedBox(height: 24),
                      
                      // 연락처 정보
                      _buildInfoSection('연락처 정보', [
                        _buildInfoRow('이메일', _userInfo?['email'], 
                          isEditable: true, controller: _emailController),
                        _buildInfoRow('휴대폰', _formatPhoneNumber(_userInfo?['phone_number']), 
                          isEditable: true, controller: _phoneController, isPhone: true),
                        _buildInfoRow('주소', _userInfo?['address'], 
                          isEditable: true, controller: _addressController),
                      ]),
                      
                      const SizedBox(height: 24),
                      
                      // 보호자 정보
                      _buildInfoSection('보호자 정보', [
                        _buildInfoRow('보호자 성명', _userInfo?['parents_name'], 
                          isEditable: true, controller: _parentsNameController),
                        _buildInfoRow('보호자 연락처', _formatPhoneNumber(_userInfo?['parents_phone_number']), 
                          isEditable: true, controller: _parentsPhoneController, isPhone: true),
                      ]),
                      
                      const SizedBox(height: 24),
                      
                      // 기타 정보
                      _buildInfoSection('기타 정보', [
                        _buildInfoRow('계좌번호', _userInfo?['account_number'], 
                          isEditable: true, controller: _accountNumberController),
                        _buildAnonymousRow(),
                      ]),
                      
                      const SizedBox(height: 40),
                      
                      // 수정 버튼 (편집 모드가 아닐 때만 표시)
                      if (!_isEditMode) ...[
                        Center(
                          child: OutlinedButton(
                            onPressed: _startEditMode,
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 16),
                              side: const BorderSide(color: Color(0xFF0A4EB7), width: 2),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                              textStyle: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            child: const Text(
                              '내 정보 수정',
                              style: TextStyle(color: Color(0xFF0A4EB7)),
                            ),
                          ),
                        ),
                        
                        const SizedBox(height: 16),

                        // 알림 설정 버튼
                        Center(
                          child: OutlinedButton.icon(
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => const NotificationSettingsScreen(),
                                ),
                              );
                            },
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 16),
                              side: const BorderSide(color: Color(0xFF0A4EB7), width: 2),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                              textStyle: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            icon: const Icon(Icons.notifications, color: Color(0xFF0A4EB7)),
                            label: const Text(
                              '알림 설정',
                              style: TextStyle(color: Color(0xFF0A4EB7)),
                            ),
                          ),
                        ),
                        
                        const SizedBox(height: 16),

                        // 로그아웃 버튼
                        Center(
                          child: SizedBox(
                            width: double.infinity,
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
                        ),
                      ],
                      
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
  Widget _buildInfoRow(String label, dynamic value, {
    bool isEditable = false,
    TextEditingController? controller,
    bool isPhone = false,
  }) {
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
            child: _isEditMode && isEditable && controller != null
                ? TextField(
                    controller: controller,
                    style: const TextStyle(
                      fontSize: 14,
                      color: Colors.black87,
                    ),
                    keyboardType: isPhone ? TextInputType.phone : TextInputType.text,
                    decoration: const InputDecoration(
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(vertical: 8, horizontal: 12),
                      border: OutlineInputBorder(),
                    ),
                  )
                : Text(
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

  // 익명 설정 행 빌더
  Widget _buildAnonymousRow() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(
            width: 100,
            child: Text(
              '익명 설정',
              style: TextStyle(
                fontSize: 14,
                color: Colors.black54,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Expanded(
            child: _isEditMode
                ? Row(
                    children: [
                      Expanded(
                        child: InkWell(
                          onTap: () => setState(() => _isAnonymous = 0),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
                            decoration: BoxDecoration(
                              border: Border.all(
                                color: _isAnonymous == 0 ? const Color(0xFF0A4EB7) : Colors.grey,
                                width: _isAnonymous == 0 ? 2 : 1,
                              ),
                              borderRadius: BorderRadius.circular(8),
                              color: _isAnonymous == 0 ? const Color(0xFF0A4EB7).withOpacity(0.1) : null,
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  _isAnonymous == 0 ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                                  color: _isAnonymous == 0 ? const Color(0xFF0A4EB7) : Colors.grey,
                                  size: 20,
                                ),
                                const SizedBox(width: 8),
                                const Text('실명'),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: InkWell(
                          onTap: () => setState(() => _isAnonymous = 1),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
                            decoration: BoxDecoration(
                              border: Border.all(
                                color: _isAnonymous == 1 ? const Color(0xFF0A4EB7) : Colors.grey,
                                width: _isAnonymous == 1 ? 2 : 1,
                              ),
                              borderRadius: BorderRadius.circular(8),
                              color: _isAnonymous == 1 ? const Color(0xFF0A4EB7).withOpacity(0.1) : null,
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  _isAnonymous == 1 ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                                  color: _isAnonymous == 1 ? const Color(0xFF0A4EB7) : Colors.grey,
                                  size: 20,
                                ),
                                const SizedBox(width: 8),
                                const Text('익명'),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  )
                : Text(
                    (_userInfo?['is_anonymous'] == 1 || _userInfo?['is_anonymous'] == true) ? '익명' : '실명',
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
