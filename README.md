# AFIG

AFIG는 인하공업전문대학 학생 생활 기능을 연습용으로 구현한 Flutter 프로젝트입니다.

이 저장소의 목적은 실제 배포용 완성 앱을 만드는 것보다, 모바일 앱 구조와 API 연동 흐름을 단계적으로 학습하는 것입니다. 따라서 기능을 추가할 때는 작은 단위로 변경하고, 변경한 이유와 검증 방법을 함께 남기는 것을 기준으로 합니다.

## 프로젝트 개요

- 플랫폼: Flutter
- 언어: Dart
- 앱 위치: `AFIG/`
- 주요 연동: REST API, Firebase Cloud Messaging, 로컬 알림, 보안 저장소
- API 기본 주소: `http://lcsvictory.cloud:5250`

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

## API 설계 원칙

이 프로젝트는 RESTful API 사용을 기준으로 합니다.

- 리소스는 명사형 경로로 표현합니다.
- 조회는 `GET`, 생성은 `POST`, 전체 교체는 `PUT`, 일부 수정은 `PATCH`, 삭제는 `DELETE`를 사용합니다.
- 로그인, 토큰 갱신처럼 행위성이 강한 API는 기존 백엔드 명세를 따르되, 새 API를 설계할 때는 리소스 중심으로 정리합니다.
- API 문서는 `AFIG/API_ENDPOINTS.md`와 기능별 문서를 기준으로 관리합니다.

## 개발 규칙

- 한 번에 큰 구조 변경을 하지 않습니다.
- 기능 하나를 추가할 때 변경 범위, 변경 이유, 검증 방법을 함께 정리합니다.
- UI, API 호출, 상태 저장 책임을 가능한 한 분리합니다.
- 아직 필요하지 않은 추상화는 만들지 않습니다.
- 공개 저장소에 올리기 전 민감 정보와 빌드 산출물을 확인합니다.

## GitHub 업로드 전 확인 사항

현재 저장소에는 과거 Git 내부 파일로 보이는 `AFIG/AFIG/` 경로가 추적된 상태입니다. 이 디렉터리는 일반 소스 코드가 아니므로 GitHub에 올리기 전에 Git 추적 대상에서 제거하는 것을 권장합니다.

또한 Firebase 설정 파일인 `google-services.json`은 프로젝트 식별 정보를 포함합니다. 공개 저장소로 올릴 경우 실제 파일을 제거하고 예시 파일 또는 설정 가이드로 대체하는 방식을 권장합니다.
