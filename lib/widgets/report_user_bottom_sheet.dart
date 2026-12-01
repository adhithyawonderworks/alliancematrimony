import 'dart:ui';

import 'package:flutter/material.dart';

import '../../services/supabase_service.dart';
import 'package:adithyamatrimony/theme/app_colors.dart';

class ReportUserBottomSheet extends StatefulWidget {
  final String reportedUserId;
  final String reportedUserName;
  final String? photoPath;

  const ReportUserBottomSheet({
    super.key,
    required this.reportedUserId,
    required this.reportedUserName,
    this.photoPath,
  });

  static Future<void> show(
    BuildContext context, {
    required String reportedUserId,
    required String reportedUserName,
    String? photoPath,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ReportUserBottomSheet(
        reportedUserId: reportedUserId,
        reportedUserName: reportedUserName,
        photoPath: photoPath,
      ),
    );
  }

  @override
  State<ReportUserBottomSheet> createState() => _ReportUserBottomSheetState();
}

class _ReportUserBottomSheetState extends State<ReportUserBottomSheet> {
  final SupabaseService _supabase = SupabaseService.instance;
  final TextEditingController _messageController = TextEditingController();

  String? _selectedReason;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    if (widget.photoPath != null) _selectedReason = 'Inappropriate photos';
  }

  static const List<String> _reasons = [
    'Fake profile / Impersonation',
    'Inappropriate photos',
    'Harassment or abusive behavior',
    'Spam or scam',
    'Underage user',
    'Misleading information',
    'Other',
  ];

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_selectedReason == null) return;
    setState(() => _isSubmitting = true);

    bool success;
    if (widget.photoPath != null) {
      try {
        await _supabase.reportProfilePhoto(
          reportedUserId: widget.reportedUserId,
          photoPath: widget.photoPath!,
          message: _messageController.text.trim(),
        );
        success = true;
      } catch (error) {
        debugPrint('Could not report photo: $error');
        success = false;
      }
    } else {
      success = await _supabase.reportUser(
        reportedUserId: widget.reportedUserId,
        reason: _selectedReason!,
        message: _messageController.text.trim(),
      );
    }

    if (!mounted) return;
    setState(() => _isSubmitting = false);

    final messenger = ScaffoldMessenger.of(context);
    if (success || widget.photoPath == null) Navigator.pop(context);
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          success
              ? 'Report submitted. We\'ll review it shortly.'
              : 'Failed to submit report. Please try again.',
          style: const TextStyle(fontFamily: 'Plus Jakarta Sans'),
        ),
        backgroundColor: success
            ? const Color(0xFF2D7A4F)
            : const Color(0xFFC8556A),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return SafeArea(
      top: false,
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: Container(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.9,
            ),
            padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + bottomInset),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Handle
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: const Color(0xFF4A3A50),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  // Header
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: const Color(0xFFC8556A).withAlpha(30),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.flag_rounded,
                          color: Color(0xFFC8556A),
                          size: 18,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.photoPath == null
                                  ? 'Report Profile'
                                  : 'Report Photo',
                              style: TextStyle(
                                fontFamily: 'Plus Jakarta Sans',
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: AppColors.text,
                              ),
                            ),
                            Text(
                              widget.reportedUserName,
                              style: TextStyle(
                                fontFamily: 'Plus Jakarta Sans',
                                fontSize: 12,
                                color: AppColors.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      GestureDetector(
                        onTap: () => Navigator.pop(context),
                        child: Icon(
                          Icons.close_rounded,
                          color: AppColors.muted2,
                          size: 20,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Text(
                    widget.photoPath == null
                        ? 'Reason for report'
                        : 'Inappropriate photo',
                    style: TextStyle(
                      fontFamily: 'Plus Jakarta Sans',
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textSoft,
                    ),
                  ),
                  if (widget.photoPath == null) const SizedBox(height: 10),
                  // Reason chips
                  if (widget.photoPath == null)
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _reasons.map((reason) {
                        final isSelected = _selectedReason == reason;
                        return GestureDetector(
                          onTap: () => setState(() => _selectedReason = reason),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? const Color(0xFFC8556A).withAlpha(40)
                                  : AppColors.surfaceHigh,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: isSelected
                                    ? const Color(0xFFC8556A)
                                    : AppColors.border,
                                width: 1,
                              ),
                            ),
                            child: Text(
                              reason,
                              style: TextStyle(
                                fontFamily: 'Plus Jakarta Sans',
                                fontSize: 12,
                                fontWeight: isSelected
                                    ? FontWeight.w600
                                    : FontWeight.w400,
                                color: isSelected
                                    ? const Color(0xFFC8556A)
                                    : AppColors.muted,
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  const SizedBox(height: 16),
                  // Optional message
                  Text(
                    'Additional details (optional)',
                    style: TextStyle(
                      fontFamily: 'Plus Jakarta Sans',
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textSoft,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    decoration: BoxDecoration(
                      color: AppColors.surfaceHigh,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: TextField(
                      controller: _messageController,
                      maxLines: 3,
                      maxLength: 300,
                      style: TextStyle(
                        fontFamily: 'Plus Jakarta Sans',
                        fontSize: 13,
                        color: AppColors.text,
                      ),
                      decoration: InputDecoration(
                        hintText: 'Describe the issue...',
                        hintStyle: TextStyle(
                          fontFamily: 'Plus Jakarta Sans',
                          fontSize: 13,
                          color: AppColors.muted2,
                        ),
                        border: InputBorder.none,
                        contentPadding: EdgeInsets.all(12),
                        counterStyle: TextStyle(
                          fontFamily: 'Plus Jakarta Sans',
                          fontSize: 10,
                          color: AppColors.muted2,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  // Submit button
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: ElevatedButton(
                      onPressed: (_selectedReason == null || _isSubmitting)
                          ? null
                          : _submit,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFC8556A),
                        disabledBackgroundColor: AppColors.border,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: _isSubmitting
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Text(
                              'Submit Report',
                              style: TextStyle(
                                fontFamily: 'Plus Jakarta Sans',
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  if (widget.photoPath == null)
                    Center(
                      child: Text(
                        'This user will be blocked after reporting.',
                        style: TextStyle(
                          fontFamily: 'Plus Jakarta Sans',
                          fontSize: 11,
                          color: AppColors.muted2,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
