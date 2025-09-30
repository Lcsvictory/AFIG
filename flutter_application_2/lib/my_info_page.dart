import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart'; // 토큰 삭제를 위해 추가
import 'package:http/http.dart' as http;                         // 서버 요청을 위해 추가

const String baseUrl = 'http://lcsvictory.cloud:5250';
const String loginEndpoint = '/login';
const String attendanceEndpoint = '/attendance';

final _storage = const FlutterSecureStorage();
final String _accessTokenKey = 'access_token';
final String _refreshTokenKey = 'refresh_token';



class MyInfoPage extends StatelessWidget {
  const MyInfoPage({super.key});




  Future<void> _logout(BuildContext context) async {
    try {
      // 1. 서버에 로그아웃 요청 보내기 (선택적이지만 권장)
      //    서버가 refresh token을 무효화하는 등의 처리를 할 수 있습니다.
      final accessToken = await _storage.read(key: _accessTokenKey);
      final refreshToken = await _storage.read(key: _refreshTokenKey);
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
      await _storage.delete(key: _accessTokenKey);
      await _storage.delete(key: _refreshTokenKey);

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
      body: Stack(
        children: [
          // 추후 사용자 정보 위젯 배치 가능
          Positioned(
            bottom: 40,
            left: 0,
            right: 0,
            child: Center(
              child: FilledButton(
                onPressed: () => _logout(context),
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
      ),
    );
  }
}
