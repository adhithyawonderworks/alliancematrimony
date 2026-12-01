import 'dart:convert';
import 'dart:ui';

import 'package:flutter/material.dart';

import 'package:adithyamatrimony/theme/app_colors.dart';
import '../../../core/input_validation.dart';

class EditFamilySectionWidget extends StatefulWidget {
  final Map<String, String> initialValues;
  final void Function(Map<String, String> values) onChanged;

  const EditFamilySectionWidget({
    super.key,
    required this.initialValues,
    required this.onChanged,
  });

  @override
  State<EditFamilySectionWidget> createState() =>
      _EditFamilySectionWidgetState();
}

class _EditFamilySectionWidgetState extends State<EditFamilySectionWidget> {
  late final TextEditingController _fatherNameController;
  late final TextEditingController _fatherBirthStarController;
  late final TextEditingController _fatherJobController;
  late final TextEditingController _motherNameController;
  late final TextEditingController _motherBirthStarController;
  late final TextEditingController _motherJobController;
  late final TextEditingController _parentsNameController;
  late final TextEditingController _parentsJobController;
  late bool _fatherIsDeceased;
  late bool _motherIsDeceased;
  late final bool _showLegacyParentsDetails;
  final List<_SiblingDraft> _siblings = [];

  @override
  void initState() {
    super.initState();
    final values = widget.initialValues;
    _fatherNameController = TextEditingController(text: values['fatherName']);
    _fatherBirthStarController = TextEditingController(
      text: values['fatherBirthStar'],
    );
    _fatherJobController = TextEditingController(text: values['fatherJob']);
    _motherNameController = TextEditingController(text: values['motherName']);
    _motherBirthStarController = TextEditingController(
      text: values['motherBirthStar'],
    );
    _motherJobController = TextEditingController(text: values['motherJob']);
    _parentsNameController = TextEditingController(text: values['parentsName']);
    _parentsJobController = TextEditingController(text: values['parentsJob']);
    _fatherIsDeceased = values['fatherIsDeceased'] == 'true';
    _motherIsDeceased = values['motherIsDeceased'] == 'true';
    _showLegacyParentsDetails =
        (_parentsNameController.text.isNotEmpty ||
            _parentsJobController.text.isNotEmpty) &&
        _fatherNameController.text.isEmpty &&
        _fatherBirthStarController.text.isEmpty &&
        _fatherJobController.text.isEmpty &&
        !_fatherIsDeceased &&
        _motherNameController.text.isEmpty &&
        _motherBirthStarController.text.isEmpty &&
        _motherJobController.text.isEmpty &&
        !_motherIsDeceased;
    for (final controller in [
      _fatherNameController,
      _fatherBirthStarController,
      _fatherJobController,
      _motherNameController,
      _motherBirthStarController,
      _motherJobController,
      _parentsNameController,
      _parentsJobController,
    ]) {
      controller.addListener(_notifyChange);
    }
    _loadSiblings(values['siblings']);
  }

  void _loadSiblings(String? value) {
    if (value == null || value.isEmpty) return;
    try {
      final decoded = jsonDecode(value);
      if (decoded is! List) return;
      for (final item in decoded.whereType<Map>()) {
        final sibling = _SiblingDraft.fromMap(item);
        _siblings.add(sibling);
        sibling.addListener(_notifyChange);
      }
    } on FormatException {
      return;
    }
  }

  void _notifyChange() {
    widget.onChanged({
      'fatherName': _fatherNameController.text,
      'fatherBirthStar': _fatherBirthStarController.text,
      'fatherIsDeceased': _fatherIsDeceased.toString(),
      'fatherJob': _fatherJobController.text,
      'motherName': _motherNameController.text,
      'motherBirthStar': _motherBirthStarController.text,
      'motherIsDeceased': _motherIsDeceased.toString(),
      'motherJob': _motherJobController.text,
      'parentsName': _parentsNameController.text,
      'parentsJob': _parentsJobController.text,
      'siblings': jsonEncode(
        _siblings.map((sibling) => sibling.toMap()).toList(),
      ),
    });
  }

  void _addSibling() {
    setState(() {
      final sibling = _SiblingDraft();
      sibling.addListener(_notifyChange);
      _siblings.add(sibling);
    });
    _notifyChange();
  }

  void _removeSibling(_SiblingDraft sibling) {
    setState(() => _siblings.remove(sibling));
    sibling.removeListener(_notifyChange);
    sibling.dispose();
    _notifyChange();
  }

  @override
  void dispose() {
    _fatherNameController.dispose();
    _fatherBirthStarController.dispose();
    _fatherJobController.dispose();
    _motherNameController.dispose();
    _motherBirthStarController.dispose();
    _motherJobController.dispose();
    _parentsNameController.dispose();
    _parentsJobController.dispose();
    for (final sibling in _siblings) {
      sibling.removeListener(_notifyChange);
      sibling.dispose();
    }
    super.dispose();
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
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeader(),
              Divider(height: 1, color: AppColors.line10, thickness: 1),
              Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_showLegacyParentsDetails)
                      _buildLegacyParentsSection()
                    else ...[
                      _buildParentSection(
                        title: "Father's Details",
                        nameController: _fatherNameController,
                        birthStarController: _fatherBirthStarController,
                        jobController: _fatherJobController,
                        isDeceased: _fatherIsDeceased,
                        onDeceasedChanged: (value) => setState(() {
                          _fatherIsDeceased = value;
                          _notifyChange();
                        }),
                      ),
                      const SizedBox(height: 18),
                      _buildParentSection(
                        title: "Mother's Details",
                        nameController: _motherNameController,
                        birthStarController: _motherBirthStarController,
                        jobController: _motherJobController,
                        isDeceased: _motherIsDeceased,
                        onDeceasedChanged: (value) => setState(() {
                          _motherIsDeceased = value;
                          _notifyChange();
                        }),
                      ),
                    ],
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Siblings',
                            style: TextStyle(
                              fontFamily: 'Plus Jakarta Sans',
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppColors.text,
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: _addSibling,
                          tooltip: 'Add sibling',
                          icon: const Icon(
                            Icons.add_circle_outline_rounded,
                            color: Color(0xFFC8556A),
                          ),
                        ),
                      ],
                    ),
                    if (_siblings.isEmpty)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'No siblings added',
                          style: TextStyle(
                            fontFamily: 'Plus Jakarta Sans',
                            fontSize: 12,
                            color: AppColors.muted,
                          ),
                        ),
                      ),
                    for (var index = 0; index < _siblings.length; index++)
                      _buildSibling(_siblings[index], index),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: const Color(0xFFC8556A).withAlpha(31),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(
              Icons.family_restroom_rounded,
              size: 16,
              color: Color(0xFFC8556A),
            ),
          ),
          const SizedBox(width: 10),
          Text(
            'Family Details',
            style: TextStyle(
              fontFamily: 'Plus Jakarta Sans',
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppColors.text,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLegacyParentsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Previously saved parent details',
          style: TextStyle(
            fontFamily: 'Plus Jakarta Sans',
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppColors.text,
          ),
        ),
        const SizedBox(height: 8),
        _buildTextField(
          label: "Parents' Name",
          hint: "Enter parents' names",
          controller: _parentsNameController,
          keyName: 'family_parents_name',
        ),
        const SizedBox(height: 10),
        _buildTextField(
          label: "Parents' Occupation",
          hint: "Enter parents' occupation",
          controller: _parentsJobController,
          keyName: 'family_parents_job',
        ),
      ],
    );
  }

  Widget _buildParentSection({
    required String title,
    required TextEditingController nameController,
    required TextEditingController birthStarController,
    required TextEditingController jobController,
    required bool isDeceased,
    required ValueChanged<bool> onDeceasedChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          title,
          style: TextStyle(
            fontFamily: 'Plus Jakarta Sans',
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppColors.text,
          ),
        ),
        const SizedBox(height: 8),
        _buildTextField(
          label: 'Name',
          hint: 'Enter name',
          controller: nameController,
          keyName:
              'family_${title == "Father's Details" ? 'father' : 'mother'}_name',
        ),
        const SizedBox(height: 10),
        _buildTextField(
          label: 'Birth star (optional)',
          hint: 'Enter birth star',
          controller: birthStarController,
          keyName:
              'family_${title == "Father's Details" ? 'father' : 'mother'}_birth_star',
        ),
        Material(
          color: Colors.transparent,
          child: SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            title: Text(
              'Passed away',
              style: TextStyle(
                fontFamily: 'Plus Jakarta Sans',
                fontSize: 12,
                color: AppColors.text,
              ),
            ),
            value: isDeceased,
            activeColor: const Color(0xFFC8556A),
            onChanged: onDeceasedChanged,
          ),
        ),
        _buildTextField(
          label: title == "Father's Details"
              ? "Father's occupation"
              : "Mother's occupation",
          hint: isDeceased
              ? 'Former occupation (optional)'
              : 'Enter occupation',
          controller: jobController,
          keyName:
              'family_${title == "Father's Details" ? 'father' : 'mother'}_job',
        ),
      ],
    );
  }

  Widget _buildSibling(_SiblingDraft sibling, int index) {
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.bg.withAlpha(128),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.line10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Sibling ${index + 1}',
                  style: TextStyle(
                    fontFamily: 'Plus Jakarta Sans',
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.text,
                  ),
                ),
              ),
              IconButton(
                onPressed: () => _removeSibling(sibling),
                tooltip: 'Remove sibling',
                icon: const Icon(Icons.delete_outline_rounded, size: 18),
                color: AppColors.muted,
              ),
            ],
          ),
          _buildTextField(
            label: 'Name',
            hint: 'Enter name',
            controller: sibling.nameController,
            keyName: 'family_sibling_${index}_name',
          ),
          const SizedBox(height: 10),
          _buildDropdown(
            label: 'Relationship',
            value: sibling.relationship,
            options: const ['Brother', 'Sister', 'Cousin'],
            keyName: 'family_sibling_${index}_relationship',
            onChanged: (value) {
              sibling.relationship = value ?? 'Brother';
              setState(() {});
              _notifyChange();
            },
          ),
          if (sibling.relationship == 'Cousin') ...[
            const SizedBox(height: 10),
            _buildTextField(
              label: 'Birth star (optional)',
              hint: 'Enter birth star',
              controller: sibling.birthStarController,
              keyName: 'family_sibling_${index}_birth_star',
            ),
          ],
          Material(
            color: Colors.transparent,
            child: SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: Text(
                'Married',
                style: TextStyle(
                  fontFamily: 'Plus Jakarta Sans',
                  fontSize: 12,
                  color: AppColors.text,
                ),
              ),
              value: sibling.isMarried,
              activeColor: const Color(0xFFC8556A),
              onChanged: (value) {
                sibling.isMarried = value;
                setState(() {});
                _notifyChange();
              },
            ),
          ),
          _buildTextField(
            label: "Sibling's occupation",
            hint: 'Enter occupation',
            controller: sibling.jobController,
            keyName: 'family_sibling_${index}_job',
          ),
          Material(
            color: Colors.transparent,
            child: SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: Text(
                'Has children',
                style: TextStyle(
                  fontFamily: 'Plus Jakarta Sans',
                  fontSize: 12,
                  color: AppColors.text,
                ),
              ),
              value: sibling.hasChildren,
              activeColor: const Color(0xFFC8556A),
              onChanged: (value) {
                sibling.hasChildren = value;
                setState(() {});
                _notifyChange();
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDropdown({
    required String label,
    required String value,
    required List<String> options,
    required ValueChanged<String?> onChanged,
    String? keyName,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildLabel(label),
        const SizedBox(height: 4),
        DropdownButtonFormField<String>(
          key: keyName == null ? null : ValueKey(keyName),
          initialValue: value,
          isExpanded: true,
          dropdownColor: AppColors.surface,
          style: TextStyle(
            fontFamily: 'Plus Jakarta Sans',
            fontSize: 13,
            color: AppColors.text,
          ),
          decoration: _decoration(),
          items: [
            for (final option in options)
              DropdownMenuItem(value: option, child: Text(option)),
          ],
          onChanged: onChanged,
        ),
      ],
    );
  }

  Widget _buildTextField({
    required String label,
    required String hint,
    required TextEditingController controller,
    String? keyName,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildLabel(label),
        const SizedBox(height: 4),
        TextFormField(
          key: keyName == null ? null : ValueKey(keyName),
          controller: controller,
          style: TextStyle(
            fontFamily: 'Plus Jakarta Sans',
            fontSize: 13,
            color: AppColors.text,
          ),
          decoration: _decoration(hint),
          onChanged: (value) {
            // Filter out numbers from text-only fields
            if (isTextOnlyField(keyName ?? '')) {
              final filtered = removeNumbers(value);
              if (filtered != value) {
                controller.text = filtered;
                controller.selection = TextSelection.fromPosition(
                  TextPosition(offset: filtered.length),
                );
              }
            }
          },
        ),
      ],
    );
  }

  Widget _buildLabel(String label) {
    return Text(
      label,
      style: TextStyle(
        fontFamily: 'Plus Jakarta Sans',
        fontSize: 11,
        fontWeight: FontWeight.w500,
        color: AppColors.muted,
      ),
    );
  }

  InputDecoration _decoration([String? hint]) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(
        fontFamily: 'Plus Jakarta Sans',
        fontSize: 13,
        color: Color(0x559A8A9E),
      ),
      filled: true,
      fillColor: AppColors.bg.withAlpha(128),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: AppColors.line10, width: 1),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: AppColors.line10, width: 1),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Color(0xFFC8556A), width: 1.5),
      ),
    );
  }
}

class _SiblingDraft {
  final TextEditingController nameController;
  final TextEditingController jobController;
  String relationship;
  final TextEditingController birthStarController;
  bool isMarried;
  bool hasChildren;

  _SiblingDraft({
    String name = '',
    this.relationship = 'Brother',
    String birthStar = '',
    this.isMarried = false,
    String job = '',
    this.hasChildren = false,
  }) : nameController = TextEditingController(text: name),
       birthStarController = TextEditingController(text: birthStar),
       jobController = TextEditingController(text: job);

  factory _SiblingDraft.fromMap(Map<dynamic, dynamic> map) {
    return _SiblingDraft(
      name: map['name']?.toString() ?? '',
      relationship: switch (map['relationship']?.toString()) {
        'Sister' => 'Sister',
        'Cousin' => 'Cousin',
        _ => 'Brother',
      },
      birthStar: map['birthStar']?.toString() ?? '',
      isMarried: map['isMarried'] == true,
      job: map['job']?.toString() ?? '',
      hasChildren: map['hasChildren'] == true,
    );
  }

  void addListener(VoidCallback listener) {
    nameController.addListener(listener);
    birthStarController.addListener(listener);
    jobController.addListener(listener);
  }

  void removeListener(VoidCallback listener) {
    nameController.removeListener(listener);
    birthStarController.removeListener(listener);
    jobController.removeListener(listener);
  }

  Map<String, dynamic> toMap() => {
    'name': nameController.text,
    'relationship': relationship,
    'birthStar': birthStarController.text,
    'isMarried': isMarried,
    'job': jobController.text,
    'hasChildren': hasChildren,
  };

  void dispose() {
    nameController.dispose();
    birthStarController.dispose();
    jobController.dispose();
  }
}
