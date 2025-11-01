import 'package:flutter/material.dart';
import 'dart:convert';
// import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'models/timetable_models.dart';
import 'utils/storage.dart';

class AssignmentSubmitPage extends StatefulWidget {
  final Assignment assignment;

  const AssignmentSubmitPage({
    super.key,
    required this.assignment,
  });

  @override
  State<AssignmentSubmitPage> createState() => _AssignmentSubmitPageState();
}

class _AssignmentSubmitPageState extends State<AssignmentSubmitPage> {
  final String _baseUrl = 'http://lcsvictory.cloud:5250';
  final TextEditingController _descriptionController = TextEditingController();
  final List<PlatformFile> _selectedFiles = []; // 새로 선택한 파일
  final List<Map<String, dynamic>> _existingFiles = []; // 서버에 저장된 기존 파일
  final List<String> _filesToDelete = []; // 삭제할 파일 경로
  bool _isLoading = false;

  int _totalFileSize = 0;
  static const int _maxTotalSize = 50 * 1024 * 1024; // 50MB
  static const int _maxDescriptionLength = 200;

  @override
  void initState() {
    super.initState();
    _loadExistingSubmission();
  }

  Future<void> _loadExistingSubmission() async {
    // 수정 모드일 때만 기존 제출 내용 로드
    if (widget.assignment.status == '미제출') return;

    try {
      final accessToken = await secureStorage.read(key: accessTokenKey);
      if (accessToken == null) return;

      // GET /student/assignments/{id}/submission으로 제출 정보 가져오기
      final response = await http.get(
        Uri.parse('$_baseUrl/student/assignments/${widget.assignment.id}/submission'),
        headers: {
          'Authorization': 'Bearer $accessToken',
          'Content-Type': 'application/json',
        },
      ).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = jsonDecode(utf8.decode(response.bodyBytes));
        if (mounted) {
          setState(() {
            // 설명 로드
            _descriptionController.text = data['description'] ?? '';
            
            // 기존 파일 목록 로드
            _existingFiles.clear();
            if (data['files'] != null && data['files'] is List) {
              _existingFiles.addAll(
                (data['files'] as List).map((file) => {
                  'id': file['id'],
                  'filename': file['filename'],
                  'file_url': file['file_url'],
                  'file_path': file['file_path'],
                }).toList(),
              );
            }
          });
          print('기존 제출 내용 로드 완료: ${_existingFiles.length}개 파일');
        }
      }
    } catch (e) {
      print('기존 제출 내용 로드 에러: $e');
    }
  }

  @override
  void dispose() {
    _descriptionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isEditMode = widget.assignment.status != '미제출';

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text(isEditMode ? '과제 수정' : '과제 제출'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildAssignmentInfo(),
                  const SizedBox(height: 24),
                  _buildDescriptionField(),
                  const SizedBox(height: 24),
                  _buildFileUploadSection(),
                  const SizedBox(height: 32),
                  _buildSubmitButton(isEditMode),
                ],
              ),
            ),
    );
  }

  Widget _buildAssignmentInfo() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.assignment.title,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          _buildInfoRow(
            Icons.access_time,
            '마감일: ${widget.assignment.getFormattedDueDate()}',
          ),
          if (widget.assignment.description.isNotEmpty) ...[
            const SizedBox(height: 8),
            _buildInfoRow(
              Icons.description,
              widget.assignment.description,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildInfoRow(IconData icon, String text) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: Colors.grey.shade600),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 13,
              color: Colors.grey.shade700,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDescriptionField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          '제출 설명',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _descriptionController,
          maxLength: _maxDescriptionLength,
          maxLines: 5,
          decoration: InputDecoration(
            hintText: '과제 제출에 대한 설명을 입력하세요 (최대 200자)',
            hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 13),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: Colors.grey.shade300),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: Colors.grey.shade300),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: Colors.blue, width: 2),
            ),
            counterText:
                '${_descriptionController.text.length}/$_maxDescriptionLength',
          ),
          onChanged: (_) => setState(() {}),
        ),
      ],
    );
  }

  Widget _buildFileUploadSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              '파일 첨부',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
            Text(
              '${(_totalFileSize / 1024 / 1024).toStringAsFixed(1)}MB / 50MB',
              style: TextStyle(
                fontSize: 12,
                color: _totalFileSize > _maxTotalSize ? Colors.red : Colors.grey.shade600,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            border: Border.all(color: Colors.grey.shade300),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            children: [
              Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: _pickFiles,
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(8),
                    topRight: Radius.circular(8),
                  ),
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.upload_file, color: Colors.grey.shade600),
                        const SizedBox(width: 8),
                        Text(
                          '파일 선택',
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.grey.shade700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              // 기존 파일 목록 (서버에 저장된 파일)
              if (_existingFiles.isNotEmpty) ...[
                const Divider(height: 1),
                Container(
                  color: Colors.blue.shade50,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: const Row(
                    children: [
                      Icon(Icons.cloud_done, size: 16, color: Colors.blue),
                      SizedBox(width: 8),
                      Text(
                        '기존 제출 파일',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Colors.blue,
                        ),
                      ),
                    ],
                  ),
                ),
                ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: _existingFiles.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final file = _existingFiles[index];
                    final isMarkedForDeletion = _filesToDelete.contains(file['file_path']);
                    
                    return ListTile(
                      dense: true,
                      tileColor: isMarkedForDeletion ? Colors.red.shade50 : null,
                      leading: Icon(
                        Icons.insert_drive_file,
                        size: 20,
                        color: isMarkedForDeletion ? Colors.red : Colors.blue,
                      ),
                      title: Text(
                        file['filename'],
                        style: TextStyle(
                          fontSize: 13,
                          decoration: isMarkedForDeletion ? TextDecoration.lineThrough : null,
                          color: isMarkedForDeletion ? Colors.red : null,
                        ),
                      ),
                      subtitle: Text(
                        isMarkedForDeletion ? '삭제 예정' : '서버에 저장됨',
                        style: TextStyle(
                          fontSize: 11,
                          color: isMarkedForDeletion ? Colors.red : Colors.blue,
                        ),
                      ),
                      trailing: IconButton(
                        icon: Icon(
                          isMarkedForDeletion ? Icons.undo : Icons.delete,
                          size: 18,
                          color: isMarkedForDeletion ? Colors.orange : Colors.red,
                        ),
                        onPressed: () => _toggleFileForDeletion(file['file_path']),
                      ),
                    );
                  },
                ),
              ],
              // 새로 선택한 파일 목록
              if (_selectedFiles.isNotEmpty) ...[
                const Divider(height: 1),
                Container(
                  color: Colors.green.shade50,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: const Row(
                    children: [
                      Icon(Icons.add_circle, size: 16, color: Colors.green),
                      SizedBox(width: 8),
                      Text(
                        '새로 추가할 파일',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Colors.green,
                        ),
                      ),
                    ],
                  ),
                ),
                ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: _selectedFiles.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final file = _selectedFiles[index];
                    return ListTile(
                      dense: true,
                      leading: const Icon(Icons.insert_drive_file, size: 20, color: Colors.green),
                      title: Text(
                        file.name,
                        style: const TextStyle(fontSize: 13),
                      ),
                      subtitle: Text(
                        '${(file.size / 1024).toStringAsFixed(1)} KB',
                        style: const TextStyle(fontSize: 11),
                      ),
                      trailing: IconButton(
                        icon: const Icon(Icons.close, size: 18),
                        onPressed: () => _removeFile(index),
                      ),
                    );
                  },
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSubmitButton(bool isEditMode) {
    return SizedBox(
      width: double.infinity,
      height: 48,
      child: ElevatedButton(
        onPressed: _canSubmit() ? _submitAssignment : null,
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.blue,
          disabledBackgroundColor: Colors.grey.shade300,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
        ),
        child: Text(
          isEditMode ? '수정하기' : '제출하기',
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
      ),
    );
  }

  bool _canSubmit() {
    return _descriptionController.text.trim().isNotEmpty &&
        _totalFileSize <= _maxTotalSize;
  }

  Future<void> _pickFiles() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        allowMultiple: true,
        type: FileType.any,
      );

      if (result == null) return;

      setState(() {
        for (final file in result.files) {
          if (_totalFileSize + file.size <= _maxTotalSize) {
            _selectedFiles.add(file);
            _totalFileSize += file.size;
          } else {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('파일 크기가 50MB를 초과합니다')),
            );
            break;
          }
        }
      });
    } catch (e) {
      print('파일 선택 에러: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('파일 선택 실패: $e')),
      );
    }
  }

  void _removeFile(int index) {
    setState(() {
      _totalFileSize -= _selectedFiles[index].size;
      _selectedFiles.removeAt(index);
    });
  }

  void _toggleFileForDeletion(String filePath) {
    setState(() {
      if (_filesToDelete.contains(filePath)) {
        _filesToDelete.remove(filePath);
      } else {
        _filesToDelete.add(filePath);
      }
    });
    print('삭제 예정 파일: $_filesToDelete');
  }

  Future<void> _submitAssignment() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final accessToken = await secureStorage.read(key: accessTokenKey);
      if (accessToken == null) {
        throw Exception('인증 토큰이 없습니다');
      }

      final isEditMode = widget.assignment.status != '미제출';
      final dio = Dio();
      final formData = FormData();

      // 설명 추가
      formData.fields.add(
        MapEntry('description', _descriptionController.text.trim()),
      );

      // 새로 선택한 파일 추가
      for (final file in _selectedFiles) {
        if (file.path != null) {
          formData.files.add(
            MapEntry(
              'files',
              await MultipartFile.fromFile(
                file.path!,
                filename: file.name,
              ),
            ),
          );
        }
      }

      // 삭제할 파일 목록 추가 (수정 모드일 때만)
      if (isEditMode && _filesToDelete.isNotEmpty) {
        for (final filePath in _filesToDelete) {
          formData.fields.add(
            MapEntry('delete_files', filePath),
          );
        }
        print('삭제할 파일: $_filesToDelete');
      }

      String url;
      String method;

      if (isEditMode) {
        // 수정 모드: GET으로 submission ID를 먼저 가져오기
        final getResponse = await http.get(
          Uri.parse('$_baseUrl/student/assignments/${widget.assignment.id}/submission'),
          headers: {
            'Authorization': 'Bearer $accessToken',
            'Content-Type': 'application/json',
          },
        ).timeout(const Duration(seconds: 10));

        if (getResponse.statusCode != 200) {
          throw Exception('제출 정보를 가져올 수 없습니다');
        }

        final submissionData = jsonDecode(utf8.decode(getResponse.bodyBytes));
        final submissionId = submissionData['submission_id'];
        
        // PUT /student/submissions/{submission.id}
        url = '$_baseUrl/student/submissions/$submissionId';
        method = 'PUT';
        print('과제 수정 요청: $url');
      } else {
        // 신규 제출: POST /student/assignments/{id}/submit
        url = '$_baseUrl/student/assignments/${widget.assignment.id}/submit';
        method = 'POST';
        print('과제 제출 요청: $url');
      }

      final response = await dio.request(
        url,
        data: formData,
        options: Options(
          method: method,
          headers: {'Authorization': 'Bearer $accessToken'},
        ),
      );

      if (mounted) {
        setState(() {
          _isLoading = false;
        });

        if (response.statusCode == 200 || response.statusCode == 201) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(isEditMode ? '과제가 수정되었습니다' : '과제가 제출되었습니다')),
          );
          Navigator.pop(context, true);
        }
      }
    } catch (e) {
      print('과제 제출 에러: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('제출 실패: $e')),
        );
      }
    }
  }
}
