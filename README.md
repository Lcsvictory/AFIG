# AFIG

AFIG는 인하공업전문대학 학생 생활 기능을 연습용으로 구현한 Flutter 프로젝트입니다.


## 프로젝트 개요

- 플랫폼: Flutter
- 언어: Dart
- 주요 연동: Firebase Cloud Messaging, gemini image API
  
## 주요 기능

- 로그인 및 토큰 갱신
- QR 기반 출석 처리
- 강의 목록, 시간표, 과제, 성적 조회
- 게시판, 댓글, 좋아요, 이미지 업로드
- 채팅방 및 실시간 메시지
- 학교 공지, 식단, 검색
- FCM 푸시 알림 및 알림 히스토리

## 디렉터리 구조

```text
.
├── AFIG/
│   ├── lib/                 # Flutter 앱 소스
│   │   ├── models/          # 화면 간 공유 모델
│   │   ├── screens/         # 독립 화면
│   │   ├── services/        # FCM 등 외부 연동 서비스
│   │   └── utils/           # 저장소, 쿠키, 알림 유틸
│   ├── assets/              # 앱 이미지 리소스
│   ├── android/             # Android 플랫폼 코드
│   ├── ios/                 # iOS 플랫폼 코드
│   ├── web/                 # Web 플랫폼 코드
│   ├── windows/             # Windows 플랫폼 코드
│   ├── linux/               # Linux 플랫폼 코드
│   ├── macos/               # macOS 플랫폼 코드
│   └── test/                # 테스트 코드
└── README.md
```

## 실행 방법

Flutter SDK가 설치되어 있어야 합니다.

```bash
cd AFIG
flutter pub get
flutter run
```

특정 플랫폼으로 실행하려면 다음처럼 실행합니다.

```bash
flutter run -d chrome
flutter run -d windows
flutter run -d android
```

## 테스트 및 점검

```bash
cd AFIG
flutter analyze
flutter test
```

