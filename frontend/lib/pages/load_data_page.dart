import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/data_service.dart';
import '../theme.dart';

class LoadDataPage extends StatefulWidget {
  final VoidCallback? onImportSuccess;

  const LoadDataPage({super.key, this.onImportSuccess});

  @override
  State<LoadDataPage> createState() => _LoadDataPageState();
}

class _LoadDataPageState extends State<LoadDataPage> {
  bool _isUploading = false;
  String? _fileName;
  String? _statusMessage;
  bool _isSuccess = false;
  bool _clearExisting = false;

  Future<void> _pickAndUpload() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['csv'],
      withData: true,
    );

    if (result == null || result.files.isEmpty) return;

    final file = result.files.first;
    if (file.bytes == null) {
      _setStatus('Could not read file bytes', success: false);
      return;
    }

    setState(() {
      _isUploading = true;
      _fileName = file.name;
      _statusMessage = 'Uploading ${file.name}...';
      _isSuccess = false;
    });

    try {
      final response = await DataService.uploadCsv(
        file.name,
        file.bytes!,
        clearExisting: _clearExisting,
      );
      _setStatus(
        'Import successful: ${response['filename']}',
        success: true,
      );
      widget.onImportSuccess?.call();
    } catch (e) {
      _setStatus('Error: $e', success: false);
    } finally {
      setState(() {
        _isUploading = false;
      });
    }
  }

  Future<void> _downloadTemplate() async {
    final uri = Uri.parse('${DataService.baseUrl}/api/download-template');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      _setStatus('Could not open template URL', success: false);
    }
  }

  void _setStatus(String message, {required bool success}) {
    setState(() {
      _statusMessage = message;
      _isSuccess = success;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: success ? Colors.green : Colors.red,
        duration: const Duration(seconds: 4),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppTheme.backgroundCanvas,
      child: Center(
        child: Container(
          width: 560,
          padding: const EdgeInsets.all(32),
          decoration: BoxDecoration(
            color: AppTheme.cardBackground,
            borderRadius: BorderRadius.circular(AppTheme.cardRadius),
            border: Border.all(color: AppTheme.borderColor),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Data Pipeline',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Upload a CSV file to import data directly into Neo4j. '
                'Make sure the Neo4j server and the FastAPI backend are running.',
                style: TextStyle(
                  fontSize: 13,
                  color: AppTheme.textSecondary,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 20),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFFF3F4F6),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Expected CSV columns',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'journalist_id, journalist_name, article_id, article_title, '
                      'article_url, article_date, source_name, topic, sentiment_score, '
                      'entities_json',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppTheme.textMuted,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Tip: entities_json can be a JSON array like '
                      '[{"name":"ECB","type":"Organization"}] '
                      'or a simplified "Name|Type;Name|Type" string.',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppTheme.textMuted,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Checkbox(
                    value: _clearExisting,
                    onChanged: _isUploading
                        ? null
                        : (value) {
                            setState(() {
                              _clearExisting = value ?? false;
                            });
                          },
                  ),
                  const Expanded(
                    child: Text(
                      'Clear existing database before import',
                      style: TextStyle(
                        fontSize: 13,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton.icon(
                  onPressed: _isUploading ? null : _pickAndUpload,
                  icon: _isUploading
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.upload_file, size: 18),
                  label: Text(
                    _isUploading
                        ? 'Uploading...'
                        : 'Select CSV & Import',
                    style: const TextStyle(fontSize: 14),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 40,
                child: OutlinedButton.icon(
                  onPressed: _isUploading ? null : _downloadTemplate,
                  icon: const Icon(Icons.download, size: 16),
                  label: const Text(
                    'Download CSV Template',
                    style: TextStyle(fontSize: 13),
                  ),
                ),
              ),
              if (_fileName != null && !_isUploading) ...[
                const SizedBox(height: 8),
                Text(
                  'Selected file: $_fileName',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppTheme.textMuted,
                  ),
                ),
              ],
              if (_statusMessage != null) ...[
                const SizedBox(height: 16),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: _isSuccess
                        ? const Color(0xFFE8F5E9)
                        : const Color(0xFFFFEBEE),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: _isSuccess
                          ? const Color(0xFF4CAF50)
                          : const Color(0xFFE57373),
                    ),
                  ),
                  child: Text(
                    _statusMessage!,
                    style: TextStyle(
                      fontSize: 13,
                      color: _isSuccess
                          ? const Color(0xFF2E7D32)
                          : const Color(0xFFC62828),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
