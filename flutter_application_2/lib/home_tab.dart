import 'package:flutter/material.dart';
import 'qr_info_page.dart'; // ✅ 중간 안내 페이지 임포트
import 'my_info_page.dart'; // 내 정보 페이지 임포트 추가


// 이미 존재하는 사람 아이콘의 onPressed에서 아래 함수 호출:
// onPressed: () => openMyInfoPage(context);
void openMyInfoPage(BuildContext context) {
  Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => const MyInfoPage()),
  );
}

class HomeTab extends StatelessWidget {
  const HomeTab({super.key});

  @override
  Widget build(BuildContext context) {
    final menuItems = [
      '이러닝',
      '종합정보',
      '포털',
      '학생증',
      '학교공지',
      '학과공지',
      '개인정보',
      '성적조회',
      '학점',
      '장학금'
    ];

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 20),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ✅ QR출석 + 시간표 카드
              Row(
                children: [
                  // QR출석 버튼 (클릭 가능 + 리플 효과)
                  Material(
                    color: const Color(0xFF1565C0),
                    borderRadius: BorderRadius.circular(18),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(18),
                      onTap: () async {
                        // ✅ 안내 페이지로 이동
                        await Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const QrInfoPage()),
                        );
                      },
                      child: const SizedBox(
                        width: 90,
                        height: 90,
                        child: Center(
                          child: Text(
                            'QR\n출석',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 22,
                              height: 1.1,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  // 시간표 카드
                  Expanded(
                    child: Container(
                      padding:
                          const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF3F4F6),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: const [
                          Row(
                            children: [
                              Text('홍길동', style: TextStyle(fontSize: 15)),
                              Spacer(),
                              Text('13:35 ~ 17:15', style: TextStyle(fontSize: 15)),
                            ],
                          ),
                          SizedBox(height: 2),
                          Text(
                            'S/W 프로젝트',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 17,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'ERD, USECASE 그래서 제출하세...',
                            style: TextStyle(
                              fontSize: 14,
                              color: Colors.black54,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),

              // 식단 카드
              Container(
                decoration: BoxDecoration(
                  color: const Color(0xFFF3F4F6),
                  borderRadius: BorderRadius.circular(18),
                ),
                padding: const EdgeInsets.all(14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: const [
                          Text(
                            '조식',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 17,
                            ),
                          ),
                          SizedBox(height: 6),
                          Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(
                                  text: '마파두부덮밥\n',
                                  style: TextStyle(
                                      fontWeight: FontWeight.w700, fontSize: 16),
                                ),
                                TextSpan(text: '계란파국\n'),
                                TextSpan(text: '탕수육&후르츠소스\n'),
                                TextSpan(text: '단무지부추무침\n'),
                                TextSpan(text: '배추김치'),
                              ],
                            ),
                            style: TextStyle(fontSize: 15, height: 1.3),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.asset(
                        'assets/meal_sample.jpg',
                        width: 90,
                        height: 90,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) => Container(
                          width: 90,
                          height: 90,
                          color: Colors.grey.shade200,
                          child: const Icon(Icons.restaurant,
                              size: 32, color: Colors.grey),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              // ✅ 메뉴 그리드 (Material + InkWell → 리플 효과 적용)
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: menuItems.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  mainAxisSpacing: 14,
                  crossAxisSpacing: 14,
                  childAspectRatio: 1.1,
                ),
                itemBuilder: (context, idx) {
                  return Material(
                    color: const Color(0xFFEAEAEA),
                    borderRadius: BorderRadius.circular(14),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => Scaffold(
                              appBar: AppBar(
                                title: Text(menuItems[idx]),
                              ),
                              body: Center(
                                child: Text(
                                  '${menuItems[idx]} 페이지',
                                  style: const TextStyle(fontSize: 24),
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end, // 하단 정렬
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: Text(
                                menuItems[idx],
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.black87,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 18),
            ],
          ),
        ),
      ),
    );
  }
}
