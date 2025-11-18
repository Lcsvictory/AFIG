import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'utils/storage.dart';
// import 'services/background_token_service.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _checkAuthAndNavigate();
  }

  // 토큰 확인 및 화면 이동
  Future<void> _checkAuthAndNavigate() async {
    try {
      // 최소 1초는 스플래시 화면 표시 (UX)
      await Future.delayed(const Duration(seconds: 1));

      // 저장된 토큰 확인
      final accessToken = await secureStorage.read(key: accessTokenKey);
      final refreshToken = await secureStorage.read(key: refreshTokenKey);

      if (accessToken != null && refreshToken != null) {
        print('✅ 저장된 토큰 발견 - 자동 로그인');
        
        // 토큰 유효성 간단 체크
        final isValid = _isTokenValid(accessToken);
        
        if (isValid) {
          print('✅ Access Token 유효 - 홈 화면 이동');
          
          // 백그라운드 토큰 갱신 서비스 시작
          // await BackgroundTokenService.initialize();
          
          if (mounted) {
            Navigator.of(context).pushReplacementNamed('/home');
          }
        } else {
          print('⚠️ Access Token 만료 - Refresh Token으로 갱신 시도');
          
          // Access Token 만료 시 Refresh Token으로 갱신
          final refreshSuccess = await _refreshAccessToken(refreshToken);
          
          if (refreshSuccess) {
            print('✅ 토큰 갱신 성공 - 홈 화면 이동');
            
            // 백그라운드 토큰 갱신 서비스 시작
            // await BackgroundTokenService.initialize();
            
            if (mounted) {
              Navigator.of(context).pushReplacementNamed('/home');
            }
          } else {
            print('❌ Refresh Token 갱신 실패 - 저장된 ID/PW로 재로그인 시도');
            
            // Refresh Token도 만료된 경우, 저장된 ID/PW로 자동 재로그인
            final autoLoginSuccess = await _tryAutoLogin();
            
            if (autoLoginSuccess) {
              print('✅ 자동 재로그인 성공 - 홈 화면 이동');
              
              // 백그라운드 토큰 갱신 서비스 시작
              // await BackgroundTokenService.initialize();
              
              if (mounted) {
                Navigator.of(context).pushReplacementNamed('/home');
              }
            } else {
              print('❌ 자동 재로그인 실패 - 로그인 화면 이동');
              _navigateToLogin();
            }
          }
        }
      } else {
        print('ℹ️ 저장된 토큰 없음 - 로그인 화면 이동');
        _navigateToLogin();
      }
    } catch (e) {
      print('❌ 토큰 확인 중 에러: $e');
      _navigateToLogin();
    }
  }

  // 토큰 유효성 체크 (만료 시간 확인)
  bool _isTokenValid(String accessToken) {
    try {
      final parts = accessToken.split('.');
      if (parts.length == 3) {
        final payload = parts[1];
        
        // Base64 디코딩 (패딩 추가)
        String normalized = payload.replaceAll('-', '+').replaceAll('_', '/');
        while (normalized.length % 4 != 0) {
          normalized += '=';
        }
        
        final decoded = jsonDecode(utf8.decode(base64Decode(normalized)));
        final exp = decoded['exp'] as int;
        final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
        
        final remainingTime = exp - now;
        final remainingHours = remainingTime / 3600;
        
        print('🔍 토큰 남은 시간: ${remainingHours.toStringAsFixed(1)}시간 (${remainingTime}초)');
        
        // ⚡ 22시간 이하 남았으면 갱신 (24시간 토큰 기준, 안전 마진 2시간)
        if (remainingTime > 79200) { // 22시간 = 79,200초
          print('✅ 토큰 충분히 유효 (22시간 이상 남음)');
          return true;
        } else {
          print('⏰ 토큰 갱신 필요 (22시간 미만 남음)');
          return false;
        }
      }
    } catch (e) {
      print('❌ 토큰 파싱 실패: $e');
    }
    return false;
  }

  // 저장된 ID/PW로 자동 재로그인
  Future<bool> _tryAutoLogin() async {
    try {
      // 저장된 ID/PW 확인
      final savedUsername = await secureStorage.read(key: savedUsernameKey);
      final savedPassword = await secureStorage.read(key: savedPasswordKey);

      if (savedUsername == null || savedPassword == null) {
        print('ℹ️ 저장된 로그인 정보 없음');
        return false;
      }

      print('🔐 저장된 로그인 정보 발견 - 자동 재로그인 시도');
      print('📧 사용자: $savedUsername');

      // 서버에 로그인 요청
      const serverUrl = 'http://lcsvictory.cloud:5250/login';
      final response = await http.post(
        Uri.parse(serverUrl),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'username': savedUsername,
          'password': savedPassword,
        }),
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = jsonDecode(utf8.decode(response.bodyBytes));
        final accessToken = data['access_token'];
        final refreshToken = data['refresh_token'];

        if (accessToken != null && refreshToken != null) {
          // 새 토큰 저장
          await secureStorage.write(key: accessTokenKey, value: accessToken);
          await secureStorage.write(key: refreshTokenKey, value: refreshToken);
          await secureStorage.write(key: studentNumberKey, value: savedUsername);
          
          print('✅ 자동 재로그인 성공 - 새 토큰 발급');
          return true;
        }
      } else {
        print('❌ 자동 재로그인 실패: ${response.statusCode}');
        // 로그인 실패 시 저장된 정보 삭제 (비밀번호 변경 등)
        await secureStorage.delete(key: savedUsernameKey);
        await secureStorage.delete(key: savedPasswordKey);
        print('🗑️ 저장된 로그인 정보 삭제 (재로그인 실패)');
      }
    } catch (e) {
      print('❌ 자동 재로그인 에러: $e');
    }
    return false;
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

  // 로그인 화면으로 이동
  void _navigateToLogin() {
    if (mounted) {
      Navigator.of(context).pushReplacementNamed('/login');
    }
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final logoSize = 80.0;
    final gap = (width * 0).clamp(10.0, 22.0);
    final dividerWidthFactor = 
        width < 360 ? 0.83 : width < 420 ? 0.85 : width < 480 ? 0.87 : 0.89;

    return Scaffold(
      backgroundColor: Colors.white,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // 로고 + 타이틀 섹션 (로그인 화면과 동일)
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // 로고
                  Padding(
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
                  
                  // 타이틀 + 구분선 + 서브타이틀
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // ALL for 인공
                        Padding(
                          padding: const EdgeInsets.only(left: 10, bottom: 0),
                          child: Text.rich(
                            TextSpan(
                              text: 'ALL for ',
                              style: const TextStyle(
                                fontSize: 28,
                                fontWeight: FontWeight.w800,
                                color: Colors.black,
                              ),
                              children: const [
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
                        ),
                        
                        // 회색 구분선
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
                        
                        // Inha Technical College
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            'Inha Technical College',
                            textAlign: TextAlign.left,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.onSurfaceVariant,
                              fontSize: 17,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              
              const SizedBox(height: 60),
              
              // 로딩 인디케이터
              const CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF1565C0)),
              ),
              const SizedBox(height: 20),
              
              // 로딩 텍스트
              const Text(
                '로그인 확인 중...',
                style: TextStyle(
                  fontSize: 14,
                  color: Colors.black54,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
