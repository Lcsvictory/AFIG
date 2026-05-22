# AFIG

AFIG는 인하공전 학교 생활과 커뮤니티를 결합한 올인원 앱입니다. 


## 프로젝트 개요

- 플랫폼: Flutter
- 언어: Dart
- 주요 연동: Firebase Cloud Messaging, ~~gemini image API~~(2025.06 ~ 중단)
  
## 주요 기능

- 로그인 및 토큰 갱신
- QR 기반 출석 처리
- 강의 목록, 시간표, 과제, 성적 조회
- 게시판, 댓글, 좋아요, 이미지 업로드
- 채팅방 및 실시간 메시지
- 학교 공지, 식단, 검색
- FCM 푸시 알림 및 알림 히스토리

## 랜딩페이지
<img width="256" height="512" alt="Screenshot_20260522_122217" src="https://github.com/user-attachments/assets/0ab3b2a0-458b-472b-b51e-2912ca7e2e02" />

## 메인페이지
<img width="256" height="512" alt="Screenshot_20260522_122021" src="https://github.com/user-attachments/assets/a4839777-8932-4423-bf2d-f708fe23cb9b" />

QR출석, 식단 확인, 공지사항 확인 등 다양한 기능이 있습니다.

## 시간표페이지
<img width="256" height="512" alt="Screenshot_20260522_123213" src="https://github.com/user-attachments/assets/21c9ae7a-9fad-425e-ad2a-4592d246e9cf" />
<img width="256" height="512" alt="Screenshot_20260522_123150" src="https://github.com/user-attachments/assets/718a7848-dccf-4352-b577-7f98ebd470eb" />

시간표를 확인할 수 있고, 현재 수강한 과목과, 졸업학점까지 몇학점이 필요한지 확인할 수 있습니다. 
과제를 확인하고 제출, 수정도 가능합니다.

## 게시판
<img width="256" height="512" alt="Screenshot_20260522_122031" src="https://github.com/user-attachments/assets/1e16996c-cb46-4164-9649-7df98a0f1405" />
<img width="256" height="512" alt="Screenshot_20260522_122149" src="https://github.com/user-attachments/assets/36543074-c6be-45f8-8b64-0067993fc334" />

사진 첨부, 태그 기능도 지원합니다. 

## 쪽지
<img width="256" height="512" alt="Screenshot_20260522_122035" src="https://github.com/user-attachments/assets/6f2471df-e0fd-4609-b4d6-e56d672d1bab" />

일대일 대화가 가능합니다.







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

