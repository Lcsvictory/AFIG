// 이 부분 수정 금지
import 'package:flutter/material.dart';
import 'home_tab.dart'; // 메인화면 분리
import 'board_tab.dart'; // 게시판 탭 추가
import 'chat_tab.dart'; // 채팅 탭 추가
import 'timetable_tab.dart'; // 시간표 탭 추가
import 'dart:convert'; // JSON 인코딩/디코딩을 위해 필요
import 'package:http/http.dart' as http; // HTTP 통신
import 'my_info_page.dart';
import 'search_page.dart';
import 'utils/storage.dart'; // 통합 스토리지
import 'splash_screen.dart'; // 스플래시 화면 추가
import 'services/background_token_service.dart'; // 백그라운드 서비스


const String baseUrl = 'http://lcsvictory.cloud:5250';
const String loginEndpoint = '/login';
const String attendanceEndpoint = '/attendance';

// 이 부분 수정 금지
void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const InhatcAttendanceApp());
}

class InhatcAttendanceApp extends StatelessWidget {
  const InhatcAttendanceApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ALL for 인공',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1565C0)),
        useMaterial3: true,
        textTheme: const TextTheme(
          headlineLarge: TextStyle(fontWeight: FontWeight.w700),
          titleLarge: TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      debugShowCheckedModeBanner: false,
      initialRoute: '/',
      routes: {
        '/': (_) => const SplashScreen(), // 스플래시 화면을 초기 화면으로
        '/login': (_) => const LoginScreen(),
        '/home': (_) => const HomeScreen(),
      },
    );
  }
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _idController = TextEditingController();
  final _pwdController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _obscure = true;
  bool _isLoading = false; // 로딩 상태를 관리할 변수

  @override
  void dispose() {
    _idController.dispose();
    _pwdController.dispose();
    super.dispose();
  }

  // 백엔드 서버와 통신하는 로그인 함수
  Future<void> _onLogin() async {
    // 폼 유효성 검사
    if (_idController.text.trim().isEmpty) {
      _showErrorDialog('아이디를 입력하세요.');
      return;
    }

    if (_pwdController.text.isEmpty) {
      _showErrorDialog('비밀번호를 입력하세요.');
      return;
    }

    // 로딩 상태 시작
    if (mounted) {
      setState(() {
        _isLoading = true;
      });
    }

    // 이 부분 수정 금지
    const String serverUrl = baseUrl + loginEndpoint;
    // 이 부분 수정 금지
    try {
      // 서버에 POST 요청 보내기
      final response = await http.post(
        Uri.parse(serverUrl),
        headers: {
          'Content-Type': 'application/json; charset=UTF-8',
        },
        body: jsonEncode({
          'username': _idController.text, // 서버에서 받는 key가 'studentId'인 경우
          'password': _pwdController.text,
        }),
      ).timeout(const Duration(seconds: 10)); // 10초 타임아웃 설정
      // 응답 상태 코드 확인
      if (response.statusCode == 200) {
        final responseBody = jsonDecode(utf8.decode(response.bodyBytes));
        final String? accessToken = responseBody['access_token'];
        final String? refreshToken = responseBody['refresh_token'];

        if (accessToken != null && refreshToken != null) {
          print('💾 [LOGIN-DEBUG] Storage 인스턴스: ${secureStorage.hashCode}');
          print('💾 [LOGIN-DEBUG] 저장 시작 - 사용자: ${_idController.text}');
          print('💾 [LOGIN-DEBUG] 저장할 토큰 전체: $accessToken');
          
          await secureStorage.write(key: accessTokenKey, value: accessToken);
          await secureStorage.write(key: refreshTokenKey, value: refreshToken);
          await secureStorage.write(key: studentNumberKey, value: _idController.text); // 학번도 저장
          
          // 🔐 자동 로그인용 ID/PW 저장
          await secureStorage.write(key: savedUsernameKey, value: _idController.text);
          await secureStorage.write(key: savedPasswordKey, value: _pwdController.text);
          print('🔐 자동 로그인 정보 저장 완료');
          
          // 저장 후 바로 읽어서 확인
          final savedToken = await secureStorage.read(key: accessTokenKey);
          print('💾 [LOGIN-DEBUG] 저장 후 읽기 확인: ${savedToken == accessToken ? "✅ 일치" : "❌ 불일치"}');
          if (savedToken != accessToken) {
            print('⚠️ [LOGIN-DEBUG] 저장된 토큰: $savedToken');
            print('⚠️ [LOGIN-DEBUG] 원본 토큰: $accessToken');
          }
          
          print('✅ 로그인 성공 - 사용자: ${_idController.text}, 토큰: ${accessToken.substring(0, 30)}...');
          
          // 백그라운드 토큰 갱신 서비스 시작
          await BackgroundTokenService.initialize();
          
          if (mounted){
            Navigator.of(context).pushReplacementNamed('/home');
          }
        } else {
          _showErrorDialog('로그인에 실패했습니다: 서버로부터 유효한 응답을 받지 못했습니다.');
        }
      } else {
        // 로그인 실패 (예: 401 Unauthorized)
        final errorBody = jsonDecode(utf8.decode(response.bodyBytes));
        final errorMessage = errorBody['message'] ?? '아이디 또는 비밀번호가 올바르지 않습니다.';
        _showErrorDialog(errorMessage);
      }
    } catch (e) {
      // 네트워크 오류, 타임아웃 등 예외 발생 시
      _showErrorDialog('로그인 중 오류가 발생했습니다. 네트워크 연결을 확인해주세요.\n\n오류: ${e.runtimeType}');
    } finally {
      // 요청 완료 후 로딩 상태 해제
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  // 사용자에게 에러를 보여주는 다이얼로그 함수
  void _showErrorDialog(String message) {
    if (mounted) {
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('로그인 실패'),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('확인'),
            ),
          ],
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final width = media.size.width;
    final height = media.size.height;
    final basePadding = width > 480 ? 48.0 : 24.0;

    const designHeight = 860.0;
    const designWidth  = 412.0;

    return Scaffold(
      body: LayoutBuilder(
        builder: (context, constraints) {
          final safeTop = media.padding.top;
          final viewInsets = media.viewInsets.bottom;
          final usableHeight = constraints.maxHeight - safeTop - viewInsets;

          final scaleH = (usableHeight / designHeight).clamp(0.78, 1.20);
          final rawTopSpacing = (155.0 * scaleH).clamp(70.0, 190.0);
          final rawGapSpacing = (68.0 * scaleH).clamp(40.0, 120.0);

          var topSpacing = (rawTopSpacing - 14).clamp(50.0, 170.0);
          var gapSpacing = rawGapSpacing;

          final shift = topSpacing * 0.30;
          topSpacing -= shift;
          gapSpacing += shift;

          final horizontalShift = (width * 0.02).clamp(6.0, 18.0);

          final logoSection = ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Padding(
              padding: EdgeInsets.only(left: horizontalShift),
              child: _LogoAndTitleSection(
                scale: ((width / designWidth).clamp(0.85, 1.15) *
                    (height / designHeight).clamp(0.85, 1.10))
                    .clamp(0.85, 1.15),
              ),
            ),
          );

          final formCard = ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 320),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: (basePadding * 0.8).clamp(16.0, 32.0),
                vertical: basePadding,
              ),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextFormField(
                      controller: _idController,
                      decoration: const InputDecoration(
                        labelText: '아이디',
                        border: OutlineInputBorder(),
                      ),
                      validator: (v) => (v == null || v.isEmpty) ? '아이디를 입력하세요' : null,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _pwdController,
                      obscureText: _obscure,
                      decoration: InputDecoration(
                        labelText: '비밀번호',
                        border: const OutlineInputBorder(),
                        suffixIcon: IconButton(
                          icon: Icon(_obscure ? Icons.visibility_off : Icons.visibility),
                          onPressed: () => setState(() => _obscure = !_obscure),
                        ),
                      ),
                      validator: (v) => (v == null || v.isEmpty) ? '비밀번호를 입력하세요' : null,
                    ),
                    const SizedBox(height: 10),
                    // Align(
                    //   alignment: Alignment.centerRight,
                    //   child: TextButton(
                    //     onPressed: () {},
                    //     child: const Text('비밀번호 재설정'),
                    //   ),
                    // ),
                    const SizedBox(height: 8),

                    // --- [수정된 부분] 로그인 버튼 ---
                    SizedBox(
                      height: 48,
                      child: FilledButton(
                        onPressed: _isLoading ? null : _onLogin, // 로딩 중일 때 비활성화
                        child: _isLoading
                            ? const SizedBox( // 로딩 중일 때 인디케이터 표시
                          height: 24,
                          width: 24,
                          child: CircularProgressIndicator(
                            strokeWidth: 3,
                            color: Colors.white,
                          ),
                        )
                            : const Text('로그인'), // 평상시
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
          // ... 기존 build 메서드의 하단 부분 (변경 없음)
          // 넓은 화면(태블릿/가로) – 좌우 배치
          if (constraints.maxWidth >= 820) {
            final sideGap = (constraints.maxWidth * 0.06).clamp(60.0, 160.0);
            return Padding(
              padding: EdgeInsets.only(
                top: (usableHeight * 0.10).clamp(40.0, 140.0) + safeTop - 10,
                bottom: viewInsets,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Flexible(
                    child: Align(
                      alignment: Alignment.topRight,
                      child: Padding(
                        padding: EdgeInsets.only(right: sideGap / 2, left: horizontalShift),
                        child: logoSection,
                      ),
                    ),
                  ),
                  SizedBox(width: sideGap),
                  Flexible(
                    child: Align(
                      alignment: Alignment.topLeft,
                      child: formCard,
                    ),
                  ),
                ],
              ),
            );
          }

          // 일반(모바일 세로) – 세로 스크롤 방식
          return SingleChildScrollView(
            padding: EdgeInsets.only(
              top: safeTop,
              bottom: 24 + viewInsets,
            ),
            child: Column(
              children: [
                SizedBox(height: topSpacing),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: basePadding),
                  child: logoSection,
                ),
                SizedBox(height: gapSpacing),
                Center(child: formCard),
              ],
            ),
          );
        },
      ),
    );
  }
}


// 메인화면(HomeScreen)에서 HomeTab만 외부 파일에서 사용
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    // 앱 생명주기 관찰자 등록
    WidgetsBinding.instance.addObserver(this);
    // 최초 진입 시 토큰 확인
    _checkAndRefreshToken();
  }

  @override
  void dispose() {
    // 앱 생명주기 관찰자 제거
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // 앱이 포그라운드로 돌아올 때 호출
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    
    if (state == AppLifecycleState.resumed) {
      print('📱 앱 포그라운드 진입 - 토큰 확인');
      _checkAndRefreshToken();
    }
  }

  // 토큰 확인 및 필요시 갱신
  Future<void> _checkAndRefreshToken() async {
    try {
      final accessToken = await secureStorage.read(key: accessTokenKey);
      if (accessToken == null) {
        print('⚠️ Access Token 없음');
        return;
      }

      // 토큰 만료 시간 확인
      final parts = accessToken.split('.');
      if (parts.length == 3) {
        final payload = parts[1];
        String normalized = payload.replaceAll('-', '+').replaceAll('_', '/');
        while (normalized.length % 4 != 0) {
          normalized += '=';
        }

        final decoded = jsonDecode(utf8.decode(base64Decode(normalized)));
        final exp = decoded['exp'] as int;
        final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
        final remainingTime = exp - now;
        final remainingHours = remainingTime / 3600;

        print('🔍 [포그라운드] 토큰 남은 시간: ${remainingHours.toStringAsFixed(1)}시간');

        // 22시간 이하 남았으면 갱신
        if (remainingTime <= 79200) { // 22시간 = 79,200초
          print('🔄 [포그라운드] 토큰 갱신 시작 (22시간 미만 남음)');
          
          final refreshToken = await secureStorage.read(key: refreshTokenKey);
          if (refreshToken != null) {
            final success = await _refreshAccessToken(refreshToken);
            if (success) {
              print('✅ [포그라운드] 토큰 갱신 성공');
            } else {
              print('❌ [포그라운드] 토큰 갱신 실패');
            }
          }
        } else {
          print('✅ [포그라운드] 토큰 충분히 유효 (갱신 불필요)');
        }
      }
    } catch (e) {
      print('❌ [포그라운드] 토큰 확인 에러: $e');
    }
  }

  // Refresh Token으로 Access Token 갱신
  Future<bool> _refreshAccessToken(String refreshToken) async {
    try {
      const serverUrl = 'http://lcsvictory.cloud:5250/refresh';
      final response = await http.post(
        Uri.parse(serverUrl),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'refresh_token': refreshToken}),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = jsonDecode(utf8.decode(response.bodyBytes));
        final newAccessToken = data['access_token'];
        final newRefreshToken = data['refresh_token'];

        if (newAccessToken != null) {
          await secureStorage.write(key: accessTokenKey, value: newAccessToken);
          if (newRefreshToken != null) {
            await secureStorage.write(key: refreshTokenKey, value: newRefreshToken);
          }
          return true;
        }
      }
    } catch (e) {
      print('❌ 토큰 갱신 에러: $e');
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      const HomeTab(), // 외부 파일에서 import
      const TimetableTab(), // 시간표 탭
      const BoardTab(), // 게시판 탭
      const ChatTab(), // 채팅 탭
    ];

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        toolbarHeight: 64,
        titleSpacing: 0,
        title: Padding(
          padding: const EdgeInsets.only(left: 32), // ← 오른쪽으로 이동
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              ClipOval(
                child: Image.asset(
                  'assets/inha_logo.png',
                  width: 36,
                  height: 36,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) => Container(
                    width: 36,
                    height: 36,
                    color: Colors.grey.shade200,
                    child: const Icon(Icons.school, size: 22, color: Colors.grey),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              RichText(
                text: const TextSpan(
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: Colors.black,
                    letterSpacing: 0,
                  ),
                  children: [
                    TextSpan(text: 'ALL for '),
                    TextSpan(
                      text: '인공',
                      style: TextStyle(color: Color(0xFF1565C0)),
                    ),
                  ],
                ),
              ),
              const Spacer(),

              // 시간표 탭(인덱스 1)일 때만 연필 아이콘 표시
              if (_currentIndex == 1)
                IconButton(
                  icon: const Icon(Icons.edit_outlined, color: Colors.black87, size: 26),
                  onPressed: () {
                    // TODO: 학기 변경 기능
                  },
                  splashRadius: 22,
                ),
              // 게시판 탭(인덱스 2)일 때만 검색 아이콘 표시
              if (_currentIndex == 2)
                IconButton(
                  icon: const Icon(Icons.search, color: Colors.black87, size: 26),
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const SearchPage()),
                    );
                  },
                  splashRadius: 22,
                ),
              IconButton(
                icon: const Icon(Icons.person, color: Colors.black87, size: 26),
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const MyInfoPage()),
                  );
                },
                splashRadius: 22,
              ),
              const SizedBox(width: 6),
            ],
          ),
        ),
        centerTitle: false,
      ),
      body: pages[_currentIndex],
      bottomNavigationBar: BottomNavigationBar(
        type: BottomNavigationBarType.fixed,
        currentIndex: _currentIndex,
        selectedItemColor: const Color(0xFF1565C0), // 선택된 탭: 파란색
        unselectedItemColor: Colors.grey, // 선택되지 않은 탭: 회색
        backgroundColor: const Color(0xFFF3F4F6),
        showSelectedLabels: true,
        showUnselectedLabels: true,
        selectedFontSize: 13,
        unselectedFontSize: 12,
        items: [
          BottomNavigationBarItem(
            icon: Icon(_currentIndex == 0 ? Icons.home : Icons.home_outlined),
            label: '홈',
          ),
          BottomNavigationBarItem(
            icon: Icon(_currentIndex == 1 ? Icons.grid_on : Icons.grid_on_outlined),
            label: '시간표',
          ),
          BottomNavigationBarItem(
            icon: Icon(_currentIndex == 2 ? Icons.edit_note : Icons.edit_note_outlined),
            label: '게시판',
          ),
          BottomNavigationBarItem(
            icon: Icon(_currentIndex == 3 ? Icons.chat_bubble : Icons.chat_bubble_outline),
            label: '채팅',
          ),
        ],
        onTap: (idx) {
          setState(() {
            _currentIndex = idx;
          });
        },
      ),
    );
  }
}

class _AllForInGongText extends StatelessWidget {
  const _AllForInGongText();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 10, bottom: 0), // bottom: 0 → 2, 회색선에 더 밀착
      child: Text.rich(
        TextSpan(
          text: 'ALL for ',
          style: const TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w800,
            color: Colors.black,
          ),
          children: [
            TextSpan(
              text: '인공',
              style: TextStyle(
                color: Color(0xFF1565C0),
              ),
            ),
          ],
        ),
        textAlign: TextAlign.left,
      ),
    );
  }
}

// (Removed unused _GrayDivider widget – it was never referenced)
class _InhaCollegeText extends StatelessWidget {
  const _InhaCollegeText();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 2), // top: 6 → 2, 회색선에 더 밀착
      child: Text(
        'Inha Technical College',
        textAlign: TextAlign.left,
        style: TextStyle(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
          fontSize: 17,
        ),
      ),
    );
  }
}

class _LogoAndTitleSection extends StatelessWidget {
  const _LogoAndTitleSection({this.scale = 1.0});
  final double scale;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final logoSize = (80.0 * scale).clamp(80.0, 90.0);
    final gap = (width * 0).clamp(10.0, 22.0);
    final dividerWidthFactor =
        width < 360 ? 0.83 : width < 420 ? 0.85 : width < 480 ? 0.87 : 0.89;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
       Padding( // 로고만 살짝 오른쪽 이동
         padding: const EdgeInsets.only(left: 8),
         child: ClipOval(
           child: Image.asset(
             'assets/inha_logo.png',
             width: logoSize,
             height: logoSize,
             fit: BoxFit.cover,
             errorBuilder: (_, __, ___) => FlutterLogo(size: logoSize * 0.6),
           ),
         ),
       ),
        SizedBox(width: gap),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _AllForInGongText(),
              Align(
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: dividerWidthFactor,
                  child: Container(
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    height: 1,
                    color: const Color(0xFFBDBDBD),
                  ),
                ),
              ),
              const _InhaCollegeText(),
            ],
          ),
        ),
      ],
    );
  }
}