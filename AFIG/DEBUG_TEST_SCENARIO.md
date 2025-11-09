# 🔍 토큰 문제 디버깅 테스트 시나리오

## 문제 상황
- **User A (202311010)** 로그인 → 로그아웃
- **User B (202312001)** 로그인
- **User B**가 채팅방 진입 시 **User A의 블랙리스트 토큰**을 사용

## 예상 원인
1. ❌ FlutterSecureStorage 인스턴스 격리 (이미 수정됨)
2. ❌ const로 인한 컴파일타임 상수 분리 (이미 수정: const 제거)
3. ⚠️ **Storage 캐싱 문제**: Android/iOS 키스토어 캐시
4. ⚠️ **앱 재시작 필요**: Hot reload로는 static 변수 초기화 안됨
5. ⚠️ **삭제 실패**: delete 작업이 비동기로 완료되지 않음

## 테스트 단계

### 1단계: 앱 완전 재시작
```bash
# 앱 제거 후 재설치 (기존 데이터 삭제)
adb uninstall com.example.flutter_application_2
flutter install
```

### 2단계: User A (202311010) 로그인
**예상 로그:**
```
💾 [LOGIN-DEBUG] Storage 인스턴스: 123456789
💾 [LOGIN-DEBUG] 저장 시작 - 사용자: 202311010
💾 [LOGIN-DEBUG] 저장할 토큰 전체: eyJhbGci...exp:1761689644
💾 [LOGIN-DEBUG] 저장 후 읽기 확인: ✅ 일치
✅ 로그인 성공 - 사용자: 202311010, 토큰: eyJhbGci...
```

### 3단계: User A 로그아웃
**예상 로그:**
```
🗑️ [LOGOUT-DEBUG] Storage 인스턴스: 123456789
🔓 로그아웃 시작 - 사용자: 202311010
🗑️ [LOGOUT-DEBUG] 삭제할 토큰: eyJhbGci...exp:1761689644
🗑️ [LOGOUT-DEBUG] 토큰 삭제 시작...
🗑️ [LOGOUT-DEBUG] 삭제 후 읽기: NULL (삭제 성공)
✅ 로그아웃 완료 - 모든 토큰 삭제
```

**⚠️ 만약 삭제 실패 시:**
```
🗑️ [LOGOUT-DEBUG] 삭제 후 읽기: eyJhbGci...exp:1761689644
⚠️ [LOGOUT-DEBUG] 경고: 토큰이 삭제되지 않았습니다!
```

### 4단계: User B (202312001) 로그인
**예상 로그:**
```
💾 [LOGIN-DEBUG] Storage 인스턴스: 123456789 (같은 인스턴스!)
💾 [LOGIN-DEBUG] 저장 시작 - 사용자: 202312001
💾 [LOGIN-DEBUG] 저장할 토큰 전체: eyJhbGci...exp:1761689661
💾 [LOGIN-DEBUG] 저장 후 읽기 확인: ✅ 일치
✅ 로그인 성공 - 사용자: 202312001, 토큰: eyJhbGci...
```

### 5단계: User B 채팅방 진입 (Socket 연결)
**예상 로그 (정상):**
```
📖 [DEBUG] Storage에서 토큰 읽기 시작...
📖 [DEBUG] Storage 인스턴스: 123456789 (같은 인스턴스!)
📖 [DEBUG] 키: access_token
📖 [DEBUG] 읽은 토큰: eyJhbGci...exp:1761689661
📖 [DEBUG] 토큰 전체: eyJhbGci...
📖 [DEBUG] 토큰 페이로드: {"username":"202312001","role":0,"type":"access","exp":1761689661}
🔑 Socket 연결 시도 - 토큰: eyJhbGci...
✅ Socket 연결 성공
```

**예상 로그 (문제 발생 시):**
```
📖 [DEBUG] Storage에서 토큰 읽기 시작...
📖 [DEBUG] Storage 인스턴스: 987654321 (다른 인스턴스!)
📖 [DEBUG] 키: access_token
📖 [DEBUG] 읽은 토큰: eyJhbGci...exp:1761689644 (이전 토큰!)
📖 [DEBUG] 토큰 페이로드: {"username":"202311010","role":0,"type":"access","exp":1761689644}
🔑 Socket 연결 시도 - 토큰: eyJhbGci...
❌ Socket 연결 실패: 블랙리스트 토큰
```

## 핵심 확인 포인트

### ✅ Storage 인스턴스 hashCode
- **모든 로그에서 동일한 hashCode가 나와야 함**
- 다른 hashCode → 여전히 인스턴스 분리 문제

### ✅ 로그아웃 후 토큰 삭제 확인
- `삭제 후 읽기: NULL` → 삭제 성공
- `삭제 후 읽기: eyJ...` → 삭제 실패 (심각한 문제!)

### ✅ 토큰 페이로드 username 확인
- Socket 연결 시 `username`이 현재 로그인한 사용자와 일치해야 함
- `202312001` 로그인 → Socket에서 `202311010` 나오면 문제!

## 추가 디버깅 (문제 지속 시)

### Option 1: FlutterSecureStorage 초기화 옵션 추가
```dart
// lib/utils/storage.dart
final secureStorage = FlutterSecureStorage(
  aOptions: AndroidOptions(
    encryptedSharedPreferences: true,
    resetOnError: true, // 에러 시 자동 초기화
  ),
);
```

### Option 2: 강제 저장소 초기화
```dart
// 로그아웃 시
await secureStorage.deleteAll(); // 모든 키 삭제
```

### Option 3: 직접 키 확인
```dart
// 저장소에 있는 모든 키 확인
final allKeys = await secureStorage.readAll();
print('저장소 전체 내용: $allKeys');
```

## 서버 측 로그 비교
```
📡 소켓 연결 시도: sid=ZnVReQIBIi2NUpMjAAAF
🔑 query에서 토큰 발견: eyJhbGci...exp:1761689644 (클라이언트 전송)
🔍 토큰 검증 시작...
   블랙리스트 확인: True
   ⚠️ 블랙리스트 토큰 사용 시도!
❌ 토큰 블랙리스트: 연결 거부
```

클라이언트 로그와 비교:
- 클라이언트: `exp:1761689661` 전송했다고 로그
- 서버: `exp:1761689644` 받았다고 로그
- **→ 중간에 토큰이 바뀜!**

## 의심 지점

### 1. Socket.IO 클라이언트 캐싱
```dart
// chat_room_page.dart 수정 필요?
_socket = IO.io(_baseUrl, <String, dynamic>{
  'transports': ['websocket'],
  'autoConnect': false,
  'query': {'token': accessToken},  // 매번 새로 읽은 토큰
  'forceNew': true, // 강제로 새 연결
});
```

### 2. HTTP 인터셉터 또는 미들웨어
- 혹시 HTTP 요청을 가로채서 이전 토큰을 주입하는 코드가 있는지?
- Dio 인터셉터? HTTP 클라이언트 미들웨어?

### 3. 네이티브 플랫폼 캐시
- Android Keystore 캐싱
- iOS Keychain 캐싱
- 앱 완전 재설치로 확인 필요!
