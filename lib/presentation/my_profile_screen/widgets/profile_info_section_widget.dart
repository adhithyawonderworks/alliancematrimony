import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:adithyamatrimony/theme/app_colors.dart';

class ProfileField {
  final String label;
  final String value;
  const ProfileField(this.label, this.value);
}

class ProfileInfoSectionWidget extends StatefulWidget {
  final String title;
  final IconData icon;
  final List<ProfileField> fields;
  final VoidCallback? onEdit;
  final Widget? footer;
  final ValueChanged<int>? onFieldTap;
  final Set<int> placeholderFields;

  const ProfileInfoSectionWidget({
    super.key,
    required this.title,
    required this.icon,
    required this.fields,
    this.onEdit,
    this.footer,
    this.onFieldTap,
    this.placeholderFields = const {},
  });

  @override
  State<ProfileInfoSectionWidget> createState() =>
      _ProfileInfoSectionWidgetState();
}

class _ProfileInfoSectionWidgetState extends State<ProfileInfoSectionWidget>
    with SingleTickerProviderStateMixin {
  bool _expanded = true;
  late AnimationController _controller;
  late Animation<double> _expandAnim;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 250),
      value: 1.0,
    );
    _expandAnim = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _toggle() {
    setState(() => _expanded = !_expanded);
    if (_expanded) {
      _controller.forward();
    } else {
      _controller.reverse();
    }
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.surface.withAlpha(204),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.line10, width: 1),
          ),
          child: Column(
            children: [
              InkWell(
                onTap: _toggle,
                borderRadius: BorderRadius.circular(16),
                splashColor: const Color(0xFFC8556A).withAlpha(20),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: const Color(0xFFC8556A).withAlpha(31),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(
                          widget.icon,
                          size: 16,
                          color: const Color(0xFFC8556A),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          widget.title,
                          style: TextStyle(
                            fontFamily: 'Plus Jakarta Sans',
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: AppColors.text,
                          ),
                        ),
                      ),
                      if (widget.onEdit != null)
                        IconButton(
                          tooltip: 'Edit ${widget.title}',
                          onPressed: widget.onEdit,
                          icon: const Icon(Icons.edit_outlined, size: 18),
                          color: AppColors.muted,
                          visualDensity: VisualDensity.compact,
                        ),
                      AnimatedRotation(
                        turns: _expanded ? 0 : -0.25,
                        duration: const Duration(milliseconds: 250),
                        child: Icon(
                          Icons.keyboard_arrow_down_rounded,
                          size: 20,
                          color: AppColors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SizeTransition(
                sizeFactor: _expandAnim,
                child: Column(
                  children: [
                    Divider(height: 1, color: AppColors.line10, thickness: 1),
                    ...widget.fields.asMap().entries.map((entry) {
                      final i = entry.key;
                      final field = entry.value;
                      return Column(
                        children: [
                          InkWell(
                            onTap: widget.onFieldTap == null
                                ? null
                                : () => widget.onFieldTap!(i),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  SizedBox(
                                    width: 130,
                                    child: Text(
                                      field.label,
                                      style: TextStyle(
                                        fontFamily: 'Plus Jakarta Sans',
                                        fontSize: 12,
                                        color: AppColors.muted,
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    child: Text(
                                      field.value,
                                      style: TextStyle(
                                        fontFamily: 'Plus Jakarta Sans',
                                        fontSize: 13,
                                        fontWeight: FontWeight.w500,
                                        color:
                                            widget.placeholderFields.contains(i)
                                            ? const Color(0xFFC8556A)
                                            : AppColors.text,
                                      ),
                                    ),
                                  ),
                                  if (widget.onFieldTap != null)
                                    Icon(
                                      Icons.chevron_right,
                                      size: 20,
                                      color: AppColors.muted,
                                    ),
                                ],
                              ),
                            ),
                          ),
                          if (i < widget.fields.length - 1)
                            Divider(
                              height: 1,
                              color: AppColors.line5,
                              thickness: 1,
                              indent: 14,
                              endIndent: 14,
                            ),
                        ],
                      );
                    }),
                    if (widget.footer != null) widget.footer!,
                    const SizedBox(height: 4),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
