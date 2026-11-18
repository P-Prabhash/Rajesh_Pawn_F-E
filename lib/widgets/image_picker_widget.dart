// lib/widgets/image_picker_widget.dart

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../config/theme.dart';
import '../services/api_service.dart';
import 'app_notification.dart';
import 'web_camera_stub.dart'
    if (dart.library.html) 'web_camera.dart';

class ImagePickerWidget extends StatefulWidget {
  final String? initialImageUrl;

  /// Allowed values:
  /// customers
  /// gold
  final String uploadType;

  final Function(String imageUrl) onImageUploaded;

  final String label;

  final bool isCircular;

  const ImagePickerWidget({
    super.key,
    this.initialImageUrl,
    required this.uploadType,
    required this.onImageUploaded,
    this.label = 'Photo (Optional)',
    this.isCircular = false,
  });

  @override
  State<ImagePickerWidget> createState() => _ImagePickerWidgetState();
}

class _ImagePickerWidgetState extends State<ImagePickerWidget> {
  final ImagePicker _picker = ImagePicker();

  Uint8List? _localBytes;
  String? _uploadedUrl;
  bool _isUploading = false;

  @override
  void initState() {
    super.initState();
    _uploadedUrl = widget.initialImageUrl;
  }

  @override
  void didUpdateWidget(covariant ImagePickerWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialImageUrl != widget.initialImageUrl) {
      _uploadedUrl = widget.initialImageUrl;
    }
  }

  // ============================================================
  // CAMERA
  // ============================================================

  Future<void> _openCamera() async {
    if (_isUploading) return;

    try {
      if (kIsWeb) {
        try {
          final bytes = await captureFromWebCamera(context);
          if (bytes == null || bytes.isEmpty) return;
          await _processBytes(bytes);
          return;
        } catch (_) {
          final XFile? photo = await _picker.pickImage(
            source: ImageSource.camera,
            maxWidth: 1024,
            maxHeight: 1024,
            imageQuality: 85,
          );
          if (photo == null) return;
          await _processSelectedImage(photo);
          return;
        }
      }

      final XFile? photo = await _picker.pickImage(
        source: ImageSource.camera,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
        preferredCameraDevice: CameraDevice.rear,
      );

      if (photo == null) return;
      await _processSelectedImage(photo);
    } catch (e) {
      if (!mounted) return;
      _showError('Unable to open camera: $e');
    }
  }

  // ============================================================
  // GALLERY
  // ============================================================

  Future<void> _openGallery() async {
    if (_isUploading) return;

    try {
      final XFile? photo = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );

      if (photo == null) return;
      await _processSelectedImage(photo);
    } catch (e) {
      if (!mounted) return;
      _showError('Unable to open gallery: $e');
    }
  }

  // ============================================================
  // PROCESS IMAGE
  // ============================================================

  Future<void> _processSelectedImage(XFile photo) async {
    final bytes = await photo.readAsBytes();
    await _processBytes(bytes);
  }

  Future<void> _processBytes(Uint8List bytes) async {
    try {
      if (bytes.isEmpty) {
        _showError('Selected image is empty.');
        return;
      }

      if (!mounted) return;

      setState(() {
        _localBytes = bytes;
        _isUploading = true;
      });

      final base64String = 'data:image/jpeg;base64,${base64Encode(bytes)}';

      final url = await ApiService.uploadImageBase64(
        base64String,
        widget.uploadType,
      );

      if (!mounted) return;

      final cleanUrl = url.trim();
      if (cleanUrl.isEmpty) {
        throw Exception('Server did not return an image URL.');
      }

      setState(() {
        _uploadedUrl = cleanUrl;
        _isUploading = false;
      });

      widget.onImageUploaded(cleanUrl);
      _showSuccess('Photo uploaded successfully.');
    } catch (e) {
      if (!mounted) return;
      setState(() => _isUploading = false);
      _showError('Photo upload failed: $e');
    }
  }

  // ============================================================
  // RESOLVE IMAGE URL
  // ============================================================

  String? _resolveImageUrl(String? value) {
    if (value == null) return null;
    final raw = value.trim();
    if (raw.isEmpty) return null;

    if (raw.startsWith('http://') || raw.startsWith('https://')) {
      return raw;
    }

    if (raw.startsWith('data:image/')) {
      return null;
    }

    final base = ApiService.baseUrl.trim().replaceFirst(RegExp(r'/$'), '');
    if (base.isEmpty) return raw;

    if (raw.startsWith('/')) {
      final uri = Uri.tryParse(base);
      if (uri != null && uri.scheme.isNotEmpty && uri.host.isNotEmpty) {
        return '${uri.scheme}://${uri.authority}$raw';
      }
      return '$base$raw';
    }

    return '$base/$raw';
  }

  // ============================================================
  // IMAGE PREVIEW (LEFT SIDE)
  // ============================================================

  Widget _buildImagePreview() {
    final bool useCircular = widget.isCircular || widget.uploadType == 'customers' || widget.uploadType == 'gold';
    final isMobile = MediaQuery.of(context).size.width < 600;

    if (useCircular) {
      final double circleSize = isMobile ? 110.0 : 120.0;
      return _buildCircularImagePreview(circleSize);
    }

    final double width = isMobile ? 115.0 : 130.0;
    final double height = isMobile ? 95.0 : 105.0;

    Widget childWidget;

    if (_localBytes != null) {
      childWidget = Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: const Color(0xFF0C101B),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppTheme.silverBorder),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Image.memory(
            _localBytes!,
            width: width,
            height: height,
            fit: BoxFit.contain,
          ),
        ),
      );
    } else {
      final imageUrl = _resolveImageUrl(_uploadedUrl);

      if (imageUrl == null) {
        childWidget = _buildEmptyRectPreview(width, height);
      } else {
        childWidget = Container(
          width: width,
          height: height,
          decoration: BoxDecoration(
            color: const Color(0xFF0C101B),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppTheme.silverBorder),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Image.network(
              imageUrl,
              width: width,
              height: height,
              fit: BoxFit.contain,
              loadingBuilder: (context, child, loadingProgress) {
                if (loadingProgress == null) return child;
                return Container(
                  width: width,
                  height: height,
                  color: const Color(0xFF0C101B),
                  alignment: Alignment.center,
                  child: const CircularProgressIndicator(color: Color(0xFFD4AF37)),
                );
              },
              errorBuilder: (context, error, stackTrace) {
                return _buildBrokenRectPreview(imageUrl, width, height);
              },
            ),
          ),
        );
      }
    }

    return Tooltip(
      message: 'Tap to capture photo',
      child: InkWell(
        onTap: _isUploading ? null : _openCamera,
        borderRadius: BorderRadius.circular(10),
        child: childWidget,
      ),
    );
  }

  // ============================================================
  // CIRCULAR CUSTOMER PHOTO PREVIEW (LEFT SIDE)
  // ============================================================

  Widget _buildCircularImagePreview(double size) {
    Widget imageWidget;

    if (_localBytes != null) {
      imageWidget = Image.memory(
        _localBytes!,
        width: size,
        height: size,
        fit: BoxFit.cover,
        alignment: Alignment.center,
      );
    } else {
      final imageUrl = _resolveImageUrl(_uploadedUrl);

      if (imageUrl != null) {
        imageWidget = Image.network(
          imageUrl,
          width: size,
          height: size,
          fit: BoxFit.cover,
          alignment: Alignment.center,
          loadingBuilder: (context, child, loadingProgress) {
            if (loadingProgress == null) return child;
            return Container(
              width: size,
              height: size,
              color: Colors.transparent,
              child: const Center(
                child: CircularProgressIndicator(color: AppTheme.goldPrimary),
              ),
            );
          },
          errorBuilder: (context, error, stackTrace) {
            return _buildCircularEmptyPlaceholder(size);
          },
        );
      } else {
        imageWidget = _buildCircularEmptyPlaceholder(size);
      }
    }

    return Tooltip(
      message: 'Tap to capture photo',
      child: InkWell(
        onTap: _isUploading ? null : _openCamera,
        customBorder: const CircleBorder(),
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: AppTheme.goldPrimary,
              width: 2.5,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.10),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: ClipOval(
            child: imageWidget,
          ),
        ),
      ),
    );
  }

  Widget _buildCircularEmptyPlaceholder(double size) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        border: Border.all(
          color: AppTheme.goldPrimary,
          width: 3.0,
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.person_add_alt_1_rounded,
            size: size * 0.38,
            color: AppTheme.goldDark,
          ),
          const SizedBox(height: 2),
          Text(
            'Capture',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: size * 0.11,
              fontWeight: FontWeight.bold,
              color: AppTheme.darkNavy,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyRectPreview(double width, double height) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTheme.silverBorder),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(
            Icons.add_a_photo_outlined,
            size: 26,
            color: AppTheme.goldDark,
          ),
          const SizedBox(height: 4),
          const Text(
            'No Photo',
            style: TextStyle(
              color: AppTheme.silverDark,
              fontWeight: FontWeight.w600,
              fontSize: 10.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBrokenRectPreview(String imageUrl, double width, double height) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTheme.statusDanger),
      ),
      child: const Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.broken_image_outlined, size: 24, color: AppTheme.statusDanger),
          SizedBox(height: 2),
          Text(
            'Load Error',
            style: TextStyle(fontSize: 10, color: AppTheme.statusDanger),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // ACTION BUTTONS (RIGHT SIDE ROW)
  // ============================================================

  Widget _buildActionButtonsRow() {
    final bool hasPhoto = (_uploadedUrl != null && _uploadedUrl!.trim().isNotEmpty) || _localBytes != null;

    return Row(
      children: [
        // 1. CAMERA
        Expanded(
          child: _buildActionButtonItem(
            icon: Icons.camera_alt_outlined,
            label: 'Camera',
            color: AppTheme.darkNavy,
            onPressed: _isUploading ? null : _openCamera,
          ),
        ),

        const SizedBox(width: 6),

        // 2. GALLERY
        Expanded(
          child: _buildActionButtonItem(
            icon: Icons.photo_library_outlined,
            label: 'Gallery',
            color: AppTheme.darkNavy,
            onPressed: _isUploading ? null : _openGallery,
          ),
        ),

        // 3. REMOVE PHOTO (if photo exists)
        if (hasPhoto) ...[
          const SizedBox(width: 6),
          Expanded(
            child: _buildActionButtonItem(
              icon: Icons.delete_outline,
              label: 'Remove',
              color: Colors.red.shade700,
              isDanger: true,
              onPressed: _isUploading ? null : _clearPhoto,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildActionButtonItem({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback? onPressed,
    bool isDanger = false,
  }) {
    final isMobile = MediaQuery.of(context).size.width < 600;

    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        padding: EdgeInsets.symmetric(
          horizontal: isMobile ? 8 : 16,
          vertical: isMobile ? 12 : 16,
        ),
        minimumSize: const Size.fromHeight(56),
        side: BorderSide(
          color: isDanger ? Colors.red.shade300 : const Color(0xFFD5DFEC),
          width: 1.0,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
        backgroundColor: Colors.white,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: isMobile ? 20 : 24, color: AppTheme.darkNavy),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              style: TextStyle(
                fontSize: isMobile ? 11 : 12.5,
                fontWeight: FontWeight.bold,
                color: AppTheme.darkNavy,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // UPLOAD STATUS
  // ============================================================

  Widget _buildUploadStatus() {
    if (!_isUploading) return const SizedBox.shrink();

    return const Padding(
      padding: EdgeInsets.only(top: 8),
      child: Row(
        children: [
          SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 2, color: AppTheme.goldPrimary),
          ),
          SizedBox(width: 8),
          Text(
            'Uploading photo...',
            style: TextStyle(
              color: AppTheme.silverDark,
              fontSize: 11,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // REMOVE PHOTO
  // ============================================================

  void _clearPhoto() {
    if (_isUploading) return;

    setState(() {
      _localBytes = null;
      _uploadedUrl = null;
    });

    widget.onImageUploaded('');
  }

  // ============================================================
  // NOTIFICATION HELPERS
  // ============================================================

  void _showSuccess(String message) {
    if (!mounted) return;
    AppNotification.success(context, message);
  }

  void _showError(String message) {
    if (!mounted) return;
    AppNotification.error(context, message);
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.label,
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.bold,
              color: AppTheme.darkNavy,
            ),
          ),
          const SizedBox(height: 10),

          // MAIN HORIZONTAL LAYOUT: PHOTO ON LEFT, BUTTONS ON RIGHT
          LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth < 450) {
                return Column(
                  children: [
                    _buildImagePreview(),
                    const SizedBox(height: 12),
                    _buildActionButtonsRow(),
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  _buildImagePreview(),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildActionButtonsRow(),
                  ),
                ],
              );
            },
          ),

          _buildUploadStatus(),
        ],
      ),
    );
  }
}
