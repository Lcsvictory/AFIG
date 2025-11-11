// import 'package:http/http.dart' as http;
// import 'dart:convert';
// import '../utils/storage.dart';
//
// // 백그라운드 토큰 갱신 서비스
// // workmanager 호환성 문제로 백그라운드 작업은 제거
// // 대신 앱 실행 시 (포그라운드) 토큰 자동 갱신으로 대체
// class BackgroundTokenService {
//   // 초기화 (더미 함수 - 호환성 유지)
//   static Future<void> initialize() async {
//     print('ℹ️ 백그라운드 서비스: 포그라운드 갱신 모드 (앱 실행 시 자동 갱신)');
//     print('ℹ️ 24시간 토큰 + 22시간 이하 남으면 자동 갱신 전략');
//   }
//
//   // 중지 (더미 함수 - 호환성 유지)
//   static Future<void> stop() async {
//     print('ℹ️ 백그라운드 서비스 중지 (실제 백그라운드 작업 없음)');
//   }
//
//   // 즉시 토큰 갱신 (수동 호출용)
//   static Future<bool> refreshNow() async {
//     try {
//       final refreshToken = await secureStorage.read(key: refreshTokenKey);
//       if (refreshToken == null) {
//         print('❌ Refresh Token 없음');
//         return false;
//       }
//
//       const serverUrl = 'http://lcsvictory.cloud:5250/refresh';
//       final response = await http.post(
//         Uri.parse(serverUrl),
//         headers: {'Content-Type': 'application/json'},
//         body: jsonEncode({'refresh_token': refreshToken}),
//       ).timeout(const Duration(seconds: 10));
//
//       if (response.statusCode == 200) {
//         final data = jsonDecode(utf8.decode(response.bodyBytes));
//         final newAccessToken = data['access_token'];
//         final newRefreshToken = data['refresh_token'];
//
//         if (newAccessToken != null) {
//           await secureStorage.write(key: accessTokenKey, value: newAccessToken);
//           if (newRefreshToken != null) {
//             await secureStorage.write(key: refreshTokenKey, value: newRefreshToken);
//           }
//           print('✅ 수동 토큰 갱신 성공');
//           return true;
//         }
//       } else {
//         print('❌ 토큰 갱신 실패: ${response.statusCode}');
//       }
//     } catch (e) {
//       print('❌ 토큰 갱신 에러: $e');
//     }
//     return false;
//   }
// }
