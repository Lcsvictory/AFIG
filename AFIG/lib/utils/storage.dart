import 'package:flutter_secure_storage/flutter_secure_storage.dart';

// 전역 storage 인스턴스 (앱 전체에서 동일한 인스턴스 사용)
// ⚠️ const 제거: const는 컴파일 타임 상수로 각 import에서 별도 인스턴스 생성 가능
// ✅ 일반 인스턴스 사용: 런타임에 단일 인스턴스 보장
final secureStorage = FlutterSecureStorage();

// Storage 키 상수
const String accessTokenKey = 'access_token';
const String refreshTokenKey = 'refresh_token';
const String studentNumberKey = 'student_number';
const String savedUsernameKey = 'saved_username'; // 자동 로그인용 ID
const String savedPasswordKey = 'saved_password'; // 자동 로그인용 PW
