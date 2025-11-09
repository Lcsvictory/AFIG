# 📡 게시판 API 엔드포인트 명세서

## 기본 정보
- **Base URL**: `http://lcsvictory.cloud:5250`
- **인증 방식**: Bearer Token (JWT)
- **Content-Type**: `application/json`

모든 요청 헤더에 다음을 포함해야 합니다:
```json
{
  "Authorization": "Bearer {access_token}",
  "Content-Type": "application/json"
}
```

---

## 1. 게시판 메인

### 1.1 인기글 목록 조회
```
GET /boards/popular
```

**목적**: 최근 7일간 좋아요와 댓글이 많은 인기 게시글 목록을 가져옵니다.

**Query Parameters**:
| 파라미터 | 타입 | 필수 | 기본값 | 설명 |
|---------|------|------|--------|------|
| limit | integer | 선택 | 5 | 가져올 게시글 수 (최대 50) |

**Request Example**:
```http
GET /boards/popular?limit=5
Authorization: Bearer eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...
```

**Response Example** (200 OK):
```json
[
  {
    "id": 123,
    "category": "free",
    "title": "1학기 기계과 족보 공유합니다!!",
    "content": "기계과 1학년 전공책 판매요 거의 새책입니다...",
    "author_id": "2024001",
    "author_name": "익명",
    "author_department": "컴퓨터공학과",
    "created_at": "2025-10-20T14:30:00Z",
    "updated_at": null,
    "view_count": 245,
    "like_count": 92,
    "comment_count": 34,
    "image_urls": ["https://example.com/image1.jpg"],
    "hashtags": ["족보", "기계과"],
    "is_liked_by_me": false,
    "is_mine": false
  }
]
```

---

### 1.2 게시판 카테고리 목록
```
GET /boards
```

**목적**: 모든 게시판 카테고리와 각 카테고리의 최신 게시글 1개를 가져옵니다.

**Query Parameters**: 없음

**Response Example** (200 OK):
```json
{
  "categories": [
    {
      "name": "자유게시판",
      "value": "free",
      "latest_post": {
        "id": 456,
        "title": "오늘 점심 뭐 먹을까요?",
        "created_at": "2025-10-26T11:20:00Z"
      }
    },
    {
      "name": "장터게시판",
      "value": "market",
      "latest_post": {
        "id": 789,
        "title": "아이패드 팝니다",
        "created_at": "2025-10-26T10:15:00Z"
      }
    }
  ]
}
```

---

## 2. 게시글 관리

### 2.1 카테고리별 게시글 목록 조회
```
GET /boards/{category}/posts
```

**목적**: 특정 카테고리의 게시글 목록을 정렬 옵션과 페이지네이션을 적용하여 가져옵니다.

**Path Parameters**:
| 파라미터 | 타입 | 설명 |
|---------|------|------|
| category | string | 게시판 카테고리 (`free`, `market`, `info`, `hobby`) |

**Query Parameters**:
| 파라미터 | 타입 | 필수 | 기본값 | 설명 |
|---------|------|------|--------|------|
| sort | string | 선택 | latest | 정렬 기준 (`latest`, `views`, `comments`, `likes`) |
| page | integer | 선택 | 1 | 페이지 번호 (1부터 시작) |
| limit | integer | 선택 | 20 | 한 페이지당 게시글 수 (최대 100) |

**Request Example**:
```http
GET /boards/free/posts?sort=latest&page=1&limit=20
Authorization: Bearer eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...
```

**Response Example** (200 OK):
```json
[
  {
    "id": 123,
    "category": "free",
    "title": "시험 기간에 공부할 카페 추천해주세요",
    "content": "도서관은 너무 사람 많아서...",
    "author_id": "2024001",
    "author_name": "익명",
    "author_department": null,
    "created_at": "2025-10-26T09:00:00Z",
    "updated_at": null,
    "view_count": 45,
    "like_count": 12,
    "comment_count": 8,
    "image_urls": [],
    "hashtags": ["카페", "시험"],
    "is_liked_by_me": false,
    "is_mine": false
  }
]
```

---

### 2.2 게시글 상세 조회
```
GET /posts/{id}
```

**목적**: 특정 게시글의 상세 정보를 가져옵니다. 조회 시 조회수가 1 증가합니다.

**Path Parameters**:
| 파라미터 | 타입 | 설명 |
|---------|------|------|
| id | integer | 게시글 ID |

**Request Example**:
```http
GET /posts/123
Authorization: Bearer eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...
```

**Response Example** (200 OK):
```json
{
  "id": 123,
  "category": "market",
  "title": "기계과 1학년 전공책 판매합니다",
  "content": "기계과 1학년 전공책 팔아요 거의 새책입니다.\n\n싸게씁니다.\n\n#전공책 #기계과",
  "author_id": "2024002",
  "author_name": "익명",
  "author_department": "기계과",
  "created_at": "2025-10-23T13:35:00Z",
  "updated_at": null,
  "view_count": 156,
  "like_count": 24,
  "comment_count": 9,
  "image_urls": [
    "https://example.com/book1.jpg",
    "https://example.com/book2.jpg"
  ],
  "hashtags": ["전공책", "기계과"],
  "is_liked_by_me": false,
  "is_mine": false
}
```

**Error Response** (404 Not Found):
```json
{
  "message": "게시글을 찾을 수 없습니다."
}
```

---

### 2.3 게시글 작성
```
POST /posts
```

**목적**: 새로운 게시글을 작성합니다.

**Request Body**:
```json
{
  "category": "free",
  "title": "오늘 점심 뭐 먹을까요?",
  "content": "학식이 별로인데 주변에 맛있는 곳 추천해주세요! #맛집 #점심",
  "hashtags": ["맛집", "점심"],
  "image_urls": [
    "https://example.com/uploaded/image1.jpg",
    "https://example.com/uploaded/image2.jpg"
  ]
}
```

**Field 설명**:
| 필드 | 타입 | 필수 | 설명 |
|-----|------|------|------|
| category | string | 필수 | 게시판 카테고리 (`free`, `market`, `info`, `hobby`) |
| title | string | 필수 | 게시글 제목 (최대 200자) |
| content | string | 필수 | 게시글 내용 (최대 5000자) |
| hashtags | string[] | 선택 | 해시태그 목록 (본문에서 자동 추출) |
| image_urls | string[] | 선택 | 이미지 URL 목록 (최대 10개, 먼저 `/posts/images`로 업로드) |

**Request Example**:
```http
POST /posts
Authorization: Bearer eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...
Content-Type: application/json

{
  "category": "free",
  "title": "오늘 점심 뭐 먹을까요?",
  "content": "학식이 별로인데 주변에 맛있는 곳 추천해주세요! #맛집 #점심",
  "hashtags": ["맛집", "점심"],
  "image_urls": []
}
```

**Response Example** (201 Created):
```json
{
  "id": 456,
  "category": "free",
  "title": "오늘 점심 뭐 먹을까요?",
  "content": "학식이 별로인데 주변에 맛있는 곳 추천해주세요! #맛집 #점심",
  "author_id": "2024001",
  "author_name": "익명",
  "author_department": null,
  "created_at": "2025-10-26T12:00:00Z",
  "updated_at": null,
  "view_count": 0,
  "like_count": 0,
  "comment_count": 0,
  "image_urls": [],
  "hashtags": ["맛집", "점심"],
  "is_liked_by_me": false,
  "is_mine": true
}
```

**Error Response** (400 Bad Request):
```json
{
  "message": "제목과 내용은 필수입니다."
}
```

---

### 2.4 게시글 수정
```
PUT /posts/{id}
```

**목적**: 기존 게시글을 수정합니다. 본인이 작성한 게시글만 수정 가능합니다.

**Path Parameters**:
| 파라미터 | 타입 | 설명 |
|---------|------|------|
| id | integer | 수정할 게시글 ID |

**Request Body**:
```json
{
  "category": "free",
  "title": "수정된 제목",
  "content": "수정된 내용 #수정",
  "hashtags": ["수정"],
  "image_urls": ["https://example.com/new_image.jpg"]
}
```

**Request Example**:
```http
PUT /posts/456
Authorization: Bearer eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...
Content-Type: application/json

{
  "title": "오늘 저녁 뭐 먹을까요? (수정)",
  "content": "점심은 먹었고 저녁 추천해주세요! #맛집 #저녁",
  "hashtags": ["맛집", "저녁"],
  "image_urls": []
}
```

**Response Example** (200 OK):
```json
{
  "id": 456,
  "category": "free",
  "title": "오늘 저녁 뭐 먹을까요? (수정)",
  "content": "점심은 먹었고 저녁 추천해주세요! #맛집 #저녁",
  "updated_at": "2025-10-26T14:30:00Z",
  ...
}
```

**Error Response** (403 Forbidden):
```json
{
  "message": "본인이 작성한 게시글만 수정할 수 있습니다."
}
```

---

### 2.5 게시글 삭제
```
DELETE /posts/{id}
```

**목적**: 게시글을 삭제합니다. 본인이 작성한 게시글만 삭제 가능합니다.

**Path Parameters**:
| 파라미터 | 타입 | 설명 |
|---------|------|------|
| id | integer | 삭제할 게시글 ID |

**Request Example**:
```http
DELETE /posts/456
Authorization: Bearer eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...
```

**Response Example** (200 OK):
```json
{
  "message": "게시글이 삭제되었습니다."
}
```

**Error Response** (403 Forbidden):
```json
{
  "message": "본인이 작성한 게시글만 삭제할 수 있습니다."
}
```

---

### 2.6 게시글 좋아요 토글
```
POST /posts/{id}/like
```

**목적**: 게시글에 좋아요를 추가하거나 제거합니다. 이미 좋아요를 눌렀으면 취소, 누르지 않았으면 추가합니다.

**Path Parameters**:
| 파라미터 | 타입 | 설명 |
|---------|------|------|
| id | integer | 게시글 ID |

**Request Example**:
```http
POST /posts/123/like
Authorization: Bearer eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...
```

**Response Example** (200 OK):
```json
{
  "is_liked": true,
  "like_count": 25
}
```

---

### 2.7 이미지 업로드
```
POST /posts/images
```

**목적**: 게시글에 첨부할 이미지를 업로드합니다. 게시글 작성 전에 이미지를 먼저 업로드하고, 반환된 URL을 게시글 작성 시 사용합니다.

**Content-Type**: `multipart/form-data`

**Request Body** (Multipart Form):
| 필드 | 타입 | 설명 |
|-----|------|------|
| image | file | 업로드할 이미지 파일 (jpg, png, gif 등) |

**제약사항**:
- 최대 파일 크기: 3MB
- 허용 형식: jpg, jpeg, png, gif, webp
- 한 번에 1개 파일만 업로드 가능 (여러 개는 반복 호출)

**Request Example**:
```http
POST /posts/images
Authorization: Bearer eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...
Content-Type: multipart/form-data; boundary=----WebKitFormBoundary

------WebKitFormBoundary
Content-Disposition: form-data; name="image"; filename="photo.jpg"
Content-Type: image/jpeg

[binary data]
------WebKitFormBoundary--
```

**Response Example** (200 OK):
```json
{
  "url": "https://example.com/uploads/posts/2025/10/26/abc123def456.jpg",
  "filename": "abc123def456.jpg",
  "size": 2048576
}
```

**Error Response** (400 Bad Request):
```json
{
  "message": "파일 크기는 3MB 이하여야 합니다."
}
```

---

## 3. 댓글 관리

### 3.1 댓글 목록 조회
```
GET /posts/{id}/comments
```

**목적**: 특정 게시글의 모든 댓글과 대댓글을 가져옵니다. 댓글은 2단계 구조로 반환됩니다.

**Path Parameters**:
| 파라미터 | 타입 | 설명 |
|---------|------|------|
| id | integer | 게시글 ID |

**Request Example**:
```http
GET /posts/123/comments
Authorization: Bearer eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...
```

**Response Example** (200 OK):
```json
[
  {
    "id": 1,
    "post_id": 123,
    "parent_comment_id": null,
    "author_id": "2024003",
    "author_name": "익명",
    "author_department": null,
    "content": "제가 살게요!",
    "created_at": "2025-10-23T14:20:00Z",
    "updated_at": null,
    "like_count": 5,
    "is_deleted": false,
    "is_liked_by_me": false,
    "is_mine": false,
    "replies": [
      {
        "id": 2,
        "post_id": 123,
        "parent_comment_id": 1,
        "author_id": "2024002",
        "author_name": "익명",
        "author_department": null,
        "content": "연락 주세요!",
        "created_at": "2025-10-23T14:25:00Z",
        "updated_at": null,
        "like_count": 2,
        "is_deleted": false,
        "is_liked_by_me": false,
        "is_mine": true,
        "replies": []
      }
    ]
  },
  {
    "id": 3,
    "post_id": 123,
    "parent_comment_id": null,
    "author_id": "2024004",
    "author_name": "익명",
    "author_department": null,
    "content": "삭제된 댓글입니다.",
    "created_at": "2025-10-23T15:00:00Z",
    "updated_at": null,
    "like_count": 0,
    "is_deleted": true,
    "is_liked_by_me": false,
    "is_mine": false,
    "replies": [
      {
        "id": 4,
        "post_id": 123,
        "parent_comment_id": 3,
        "author_id": "2024005",
        "author_name": "익명",
        "author_department": null,
        "content": "대댓글은 유지됩니다",
        "created_at": "2025-10-23T15:10:00Z",
        "updated_at": null,
        "like_count": 1,
        "is_deleted": false,
        "is_liked_by_me": false,
        "is_mine": false,
        "replies": []
      }
    ]
  }
]
```

---

### 3.2 댓글 작성
```
POST /posts/{id}/comments
```

**목적**: 게시글에 새로운 댓글 또는 대댓글을 작성합니다.

**Path Parameters**:
| 파라미터 | 타입 | 설명 |
|---------|------|------|
| id | integer | 게시글 ID |

**Request Body**:
```json
{
  "content": "좋은 정보 감사합니다!",
  "parent_comment_id": null
}
```

**Field 설명**:
| 필드 | 타입 | 필수 | 설명 |
|-----|------|------|------|
| content | string | 필수 | 댓글 내용 (최대 500자) |
| parent_comment_id | integer | 선택 | 대댓글인 경우 부모 댓글 ID (null이면 일반 댓글) |

**Request Example** (댓글):
```http
POST /posts/123/comments
Authorization: Bearer eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...
Content-Type: application/json

{
  "content": "좋은 정보 감사합니다!",
  "parent_comment_id": null
}
```

**Request Example** (대댓글):
```http
POST /posts/123/comments
Authorization: Bearer eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...
Content-Type: application/json

{
  "content": "저도 동감합니다!",
  "parent_comment_id": 1
}
```

**Response Example** (201 Created):
```json
{
  "id": 5,
  "post_id": 123,
  "parent_comment_id": null,
  "author_id": "2024001",
  "author_name": "익명",
  "author_department": null,
  "content": "좋은 정보 감사합니다!",
  "created_at": "2025-10-26T16:00:00Z",
  "updated_at": null,
  "like_count": 0,
  "is_deleted": false,
  "is_liked_by_me": false,
  "is_mine": true,
  "replies": []
}
```

**알림 발송**:
- `parent_comment_id`가 null인 경우: 게시글 작성자에게 알림 발송
- `parent_comment_id`가 있는 경우: 부모 댓글 작성자에게 알림 발송

---

### 3.3 댓글 수정
```
PUT /comments/{id}
```

**목적**: 작성한 댓글을 수정합니다. 본인이 작성한 댓글만 수정 가능합니다.

**Path Parameters**:
| 파라미터 | 타입 | 설명 |
|---------|------|------|
| id | integer | 댓글 ID |

**Request Body**:
```json
{
  "content": "수정된 댓글 내용입니다."
}
```

**Request Example**:
```http
PUT /comments/5
Authorization: Bearer eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...
Content-Type: application/json

{
  "content": "수정된 댓글 내용입니다."
}
```

**Response Example** (200 OK):
```json
{
  "id": 5,
  "content": "수정된 댓글 내용입니다.",
  "updated_at": "2025-10-26T16:30:00Z",
  ...
}
```

---

### 3.4 댓글 삭제
```
DELETE /comments/{id}
```

**목적**: 댓글을 삭제합니다. 본인이 작성한 댓글만 삭제 가능합니다.

**Path Parameters**:
| 파라미터 | 타입 | 설명 |
|---------|------|------|
| id | integer | 댓글 ID |

**삭제 로직**:
1. **대댓글이 있는 경우**: 
   - 댓글 내용을 "삭제된 댓글입니다."로 변경
   - `is_deleted` 플래그를 `true`로 설정
   - 대댓글은 그대로 유지
2. **대댓글이 없는 경우**:
   - 댓글을 완전히 삭제

**Request Example**:
```http
DELETE /comments/5
Authorization: Bearer eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...
```

**Response Example** (200 OK):
```json
{
  "message": "댓글이 삭제되었습니다.",
  "is_soft_deleted": true
}
```

**Field 설명**:
- `is_soft_deleted`: `true`이면 내용만 변경(대댓글 있음), `false`이면 완전 삭제

---

### 3.5 댓글 좋아요 토글
```
POST /comments/{id}/like
```

**목적**: 댓글에 좋아요를 추가하거나 제거합니다.

**Path Parameters**:
| 파라미터 | 타입 | 설명 |
|---------|------|------|
| id | integer | 댓글 ID |

**Request Example**:
```http
POST /comments/5/like
Authorization: Bearer eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...
```

**Response Example** (200 OK):
```json
{
  "is_liked": true,
  "like_count": 6
}
```

---

## 4. 검색

### 4.1 통합 검색
```
GET /search
```

**목적**: 제목, 내용, 작성자, 해시태그를 통합 검색합니다.

**Query Parameters**:
| 파라미터 | 타입 | 필수 | 설명 |
|---------|------|------|------|
| q | string | 필수 | 검색어 (최소 2자) |
| category | string | 선택 | 특정 카테고리로 필터링 (`free`, `market`, `info`, `hobby`) |
| page | integer | 선택 | 페이지 번호 (기본값: 1) |
| limit | integer | 선택 | 결과 수 (기본값: 20, 최대 100) |

**검색 범위**:
- 게시글 제목
- 게시글 내용
- 작성자 이름
- 해시태그

**Request Example**:
```http
GET /search?q=맛집&category=free&page=1&limit=20
Authorization: Bearer eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...
```

**Response Example** (200 OK):
```json
{
  "query": "맛집",
  "total": 15,
  "page": 1,
  "limit": 20,
  "results": [
    {
      "id": 456,
      "category": "free",
      "title": "학교 근처 맛집 추천",
      "content": "학교 앞 맛집 리스트 공유합니다 #맛집 #추천",
      "author_id": "2024001",
      "author_name": "익명",
      "author_department": null,
      "created_at": "2025-10-26T12:00:00Z",
      "view_count": 89,
      "like_count": 23,
      "comment_count": 12,
      "image_urls": ["https://example.com/food.jpg"],
      "hashtags": ["맛집", "추천"],
      "is_liked_by_me": false,
      "is_mine": false
    }
  ]
}
```

---

## 5. 에러 응답

### 공통 에러 코드

| 상태 코드 | 설명 | 예시 |
|----------|------|------|
| 400 | Bad Request | 잘못된 요청 파라미터 |
| 401 | Unauthorized | 인증 토큰이 없거나 만료됨 |
| 403 | Forbidden | 권한 없음 (본인 게시글/댓글만 수정/삭제 가능) |
| 404 | Not Found | 리소스를 찾을 수 없음 |
| 413 | Payload Too Large | 파일 크기 초과 (3MB 이상) |
| 429 | Too Many Requests | 요청 횟수 제한 초과 |
| 500 | Internal Server Error | 서버 내부 오류 |

### 에러 응답 형식

```json
{
  "message": "에러 메시지",
  "error_code": "ERROR_CODE",
  "details": {
    "field": "오류 발생 필드",
    "reason": "상세 이유"
  }
}
```

**Example** (401 Unauthorized):
```json
{
  "message": "인증 토큰이 만료되었습니다.",
  "error_code": "TOKEN_EXPIRED"
}
```

**Example** (403 Forbidden):
```json
{
  "message": "본인이 작성한 게시글만 수정할 수 있습니다.",
  "error_code": "PERMISSION_DENIED"
}
```

**Example** (413 Payload Too Large):
```json
{
  "message": "파일 크기는 3MB 이하여야 합니다.",
  "error_code": "FILE_TOO_LARGE",
  "details": {
    "max_size": 3145728,
    "uploaded_size": 5242880
  }
}
```

---

## 6. 데이터 제약사항

### 게시글
- 제목: 1~200자
- 내용: 1~5000자
- 이미지: 최대 10개, 각 3MB 이하
- 해시태그: 최대 20개

### 댓글
- 내용: 1~500자
- 댓글 깊이: 최대 2단계 (댓글 → 대댓글)

### 파일 업로드
- 허용 형식: jpg, jpeg, png, gif, webp
- 최대 크기: 3MB (3,145,728 bytes)
- 파일명: UUID로 자동 생성

---

## 7. 정렬 옵션 상세

### `sort` 파라미터

| 값 | 설명 | 정렬 기준 |
|----|------|----------|
| latest | 최신순 | `created_at DESC` |
| views | 조회순 | `view_count DESC, created_at DESC` |
| comments | 댓글순 | `comment_count DESC, created_at DESC` |
| likes | 좋아요순 | `like_count DESC, created_at DESC` |

---

## 8. 알림 시스템

### 알림 발송 조건

1. **댓글 작성 시**:
   - 수신자: 게시글 작성자
   - 조건: 댓글 작성자 ≠ 게시글 작성자
   - 메시지: "{작성자}님이 게시글에 댓글을 남겼습니다."

2. **대댓글 작성 시**:
   - 수신자: 부모 댓글 작성자
   - 조건: 대댓글 작성자 ≠ 부모 댓글 작성자
   - 메시지: "{작성자}님이 댓글에 답글을 남겼습니다."

### 알림 엔드포인트 (추후 구현)

```
GET /notifications          # 알림 목록
POST /notifications/{id}/read  # 알림 읽음 처리
```

---

## 9. 페이지네이션

### 응답 형식

```json
{
  "total": 150,
  "page": 1,
  "limit": 20,
  "total_pages": 8,
  "has_next": true,
  "has_prev": false,
  "data": [...]
}
```

**Field 설명**:
- `total`: 전체 항목 수
- `page`: 현재 페이지
- `limit`: 페이지당 항목 수
- `total_pages`: 전체 페이지 수
- `has_next`: 다음 페이지 존재 여부
- `has_prev`: 이전 페이지 존재 여부
- `data`: 실제 데이터

---

## 10. 보안 고려사항

### JWT 토큰
- Access Token: 1시간 유효
- Refresh Token: 7일 유효
- 토큰 갱신: `/refresh` 엔드포인트 사용

### 권한 검증
- 게시글/댓글 수정/삭제: 작성자 본인만 가능
- 모든 요청은 JWT 토큰 필수

### 파일 업로드 보안
- 파일 타입 검증 (MIME type + 확장자)
- 파일 크기 제한 (3MB)
- 파일명 UUID 변환 (보안)

---

## 11. 테스트 가이드

### Postman/Insomnia 테스트 순서

1. **로그인**
   ```
   POST /login
   Body: {"username": "학번", "password": "비밀번호"}
   → access_token 저장
   ```

2. **인기글 조회**
   ```
   GET /boards/popular?limit=5
   Header: Authorization: Bearer {access_token}
   ```

3. **게시글 작성**
   ```
   POST /posts
   Header: Authorization: Bearer {access_token}
   Body: {"category": "free", "title": "테스트", "content": "테스트 #태그"}
   ```

4. **댓글 작성**
   ```
   POST /posts/{post_id}/comments
   Header: Authorization: Bearer {access_token}
   Body: {"content": "댓글 테스트"}
   ```

---

이 문서는 게시판 기능의 모든 API 엔드포인트를 상세히 설명합니다. 
백엔드 개발 시 이 명세서를 참고하여 구현해주세요! 🚀
