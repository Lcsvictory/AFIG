import 'package:flutter/material.dart';
import 'models/board_models.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';

class PostCreatePage extends StatefulWidget {
  final BoardCategory category;
  final Post? post; // 수정 시 전달

  const PostCreatePage({
    super.key,
    required this.category,
    this.post,
  });

  @override
  State<PostCreatePage> createState() => _PostCreatePageState();
}

class _PostCreatePageState extends State<PostCreatePage> {
  final _storage = const FlutterSecureStorage();
  final _titleController = TextEditingController();
  final _contentController = TextEditingController();
  final _picker = ImagePicker();
  
  List<File> _selectedImages = [];
  List<String> _existingImageUrls = []; // 기존 이미지 URL
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    if (widget.post != null) {
      // 수정 모드
      _titleController.text = widget.post!.title;
      _contentController.text = widget.post!.content;
      _existingImageUrls = List.from(widget.post!.imageUrls); // 기존 이미지 복사
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _contentController.dispose();
    super.dispose();
  }

  // 이미지 선택
  Future<void> _pickImages() async {
    final totalImages = _existingImageUrls.length + _selectedImages.length;
    if (totalImages >= 10) {
      _showError('이미지는 최대 10장까지 첨부할 수 있습니다.');
      return;
    }

    try {
      final pickedFiles = await _picker.pickMultiImage();
      
      for (var pickedFile in pickedFiles) {
        final currentTotal = _existingImageUrls.length + _selectedImages.length;
        if (currentTotal >= 10) {
          _showError('이미지는 최대 10장까지 첨부할 수 있습니다.');
          break;
        }

        final file = File(pickedFile.path);
        final fileSize = await file.length();
        
        // 3MB = 3 * 1024 * 1024 bytes
        if (fileSize > 3 * 1024 * 1024) {
          _showError('각 이미지는 3MB 이하여야 합니다.');
          continue;
        }

        _selectedImages.add(file);
      }

      setState(() {});
    } catch (e) {
      print('이미지 선택 에러: $e');
    }
  }

  // 신규 이미지 제거
  void _removeImage(int index) {
    setState(() {
      _selectedImages.removeAt(index);
    });
  }

  // 기존 이미지 제거
  void _removeExistingImage(int index) {
    setState(() {
      _existingImageUrls.removeAt(index);
    });
  }

  // 게시글 작성/수정
  Future<void> _submitPost() async {
    final title = _titleController.text.trim();
    final content = _contentController.text.trim();

    if (title.isEmpty) {
      _showError('제목을 입력하세요.');
      return;
    }

    if (content.isEmpty) {
      _showError('내용을 입력하세요.');
      return;
    }

    setState(() {
      _isSubmitting = true;
    });

    try {
      final accessToken = await _storage.read(key: 'access_token');
      if (accessToken == null) {
        if (mounted) {
          Navigator.of(context).pushReplacementNamed('/login');
        }
        return;
      }

      // 해시태그 추출
      final hashtags = Post.extractHashtags(content);

      // 먼저 새 이미지 업로드
      List<String> newImageUrls = [];
      if (_selectedImages.isNotEmpty) {
        newImageUrls = await _uploadImages(accessToken);
      }

      // 기존 이미지 + 새 이미지 결합
      final allImageUrls = [..._existingImageUrls, ...newImageUrls];

      // 게시글 작성/수정
      final serverUrl = widget.post == null
          ? 'http://lcsvictory.cloud:5250/posts'
          : 'http://lcsvictory.cloud:5250/posts/${widget.post!.id}';
      
      final method = widget.post == null ? 'POST' : 'PUT';
      
      final request = http.Request(method, Uri.parse(serverUrl))
        ..headers.addAll({
          'Authorization': 'Bearer $accessToken',
          'Content-Type': 'application/json',
        })
        ..body = jsonEncode({
          'category': widget.category.value,
          'title': title,
          'content': content,
          'hashtags': hashtags,
          'image_urls': allImageUrls,
        });

      final streamedResponse = await request.send().timeout(const Duration(seconds: 30));
      final response = await http.Response.fromStream(streamedResponse);

      if (response.statusCode == 200 || response.statusCode == 201) {
        if (mounted) {
          Navigator.pop(context, true); // 작성 성공
        }
      } else {
        _showError('게시글 ${widget.post == null ? "작성" : "수정"}에 실패했습니다.');
      }
    } catch (e) {
      print('게시글 작성 에러: $e');
      _showError('네트워크 오류가 발생했습니다.');
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  // 이미지 업로드
  Future<List<String>> _uploadImages(String accessToken) async {
    List<String> imageUrls = [];

    for (var imageFile in _selectedImages) {
      try {
        final serverUrl = 'http://lcsvictory.cloud:5250/posts/images';
        var request = http.MultipartRequest('POST', Uri.parse(serverUrl))
          ..headers['Authorization'] = 'Bearer $accessToken'
          ..files.add(await http.MultipartFile.fromPath('image', imageFile.path));

        final streamedResponse = await request.send().timeout(const Duration(seconds: 30));
        final response = await http.Response.fromStream(streamedResponse);

        if (response.statusCode == 200 || response.statusCode == 201) {
          final json = jsonDecode(response.body);
          imageUrls.add(json['url']);
        }
      } catch (e) {
        print('이미지 업로드 에러: $e');
      }
    }

    return imageUrls;
  }

  // 에러 표시
  void _showError(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.post == null ? '글 작성' : '글 수정'),
        actions: [
          TextButton(
            onPressed: _isSubmitting ? null : _submitPost,
            child: _isSubmitting
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('완료'),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 카테고리 표시
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.blue.shade50,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                widget.category.displayName,
                style: TextStyle(
                  color: Colors.blue.shade700,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(height: 16),

            // 제목
            TextField(
              controller: _titleController,
              decoration: const InputDecoration(
                hintText: '제목을 입력하세요',
                border: OutlineInputBorder(),
              ),
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 16),

            // 내용
            TextField(
              controller: _contentController,
              decoration: const InputDecoration(
                hintText: '내용을 입력하세요\n\n#해시태그를 사용할 수 있습니다',
                border: OutlineInputBorder(),
              ),
              maxLines: 15,
              style: const TextStyle(fontSize: 16),
            ),
            const SizedBox(height: 16),

            // 이미지 첨부 버튼
            ElevatedButton.icon(
              onPressed: _pickImages,
              icon: const Icon(Icons.add_photo_alternate),
              label: Text('이미지 추가 (${_existingImageUrls.length + _selectedImages.length}/10)'),
            ),
            const SizedBox(height: 16),

            // 기존 이미지 목록 (수정 모드일 때만)
            if (_existingImageUrls.isNotEmpty) ...[
              const Text(
                '기존 이미지',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              _buildExistingImageList(),
              const SizedBox(height: 16),
            ],

            // 새로 선택된 이미지 목록
            if (_selectedImages.isNotEmpty) ...[
              const Text(
                '새로 추가된 이미지',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              _buildImageList(),
              const SizedBox(height: 16),
            ],

            // 안내 문구
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '📌 작성 안내',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  SizedBox(height: 8),
                  Text(
                    '• 이미지는 최대 10장, 각 3MB 이하',
                    style: TextStyle(fontSize: 13),
                  ),
                  Text(
                    '• #해시태그로 태그 추가 가능',
                    style: TextStyle(fontSize: 13),
                  ),
                  Text(
                    '• 타인에게 불쾌감을 주는 내용은 삼가주세요',
                    style: TextStyle(fontSize: 13),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // 기존 이미지 목록
  Widget _buildExistingImageList() {
    return SizedBox(
      height: 120,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: _existingImageUrls.length,
        itemBuilder: (context, index) {
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Stack(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.network(
                    _existingImageUrls[index],
                    width: 120,
                    height: 120,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) {
                      return Container(
                        width: 120,
                        height: 120,
                        color: Colors.grey[300],
                        child: const Icon(Icons.error),
                      );
                    },
                    loadingBuilder: (context, child, loadingProgress) {
                      if (loadingProgress == null) return child;
                      return Container(
                        width: 120,
                        height: 120,
                        color: Colors.grey[300],
                        child: Center(
                          child: CircularProgressIndicator(
                            value: loadingProgress.expectedTotalBytes != null
                                ? loadingProgress.cumulativeBytesLoaded /
                                    loadingProgress.expectedTotalBytes!
                                : null,
                          ),
                        ),
                      );
                    },
                  ),
                ),
                Positioned(
                  top: 4,
                  right: 4,
                  child: GestureDetector(
                    onTap: () => _removeExistingImage(index),
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: const BoxDecoration(
                        color: Colors.black54,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.close,
                        color: Colors.white,
                        size: 18,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  // 새로 선택된 이미지 목록
  Widget _buildImageList() {
    return SizedBox(
      height: 120,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: _selectedImages.length,
        itemBuilder: (context, index) {
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Stack(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.file(
                    _selectedImages[index],
                    width: 120,
                    height: 120,
                    fit: BoxFit.cover,
                  ),
                ),
                Positioned(
                  top: 4,
                  right: 4,
                  child: GestureDetector(
                    onTap: () => _removeImage(index),
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: const BoxDecoration(
                        color: Colors.black54,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.close,
                        color: Colors.white,
                        size: 18,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
