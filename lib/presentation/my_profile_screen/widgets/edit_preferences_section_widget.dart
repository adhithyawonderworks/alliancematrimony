import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/india_location_data.dart';
import '../../../core/input_validation.dart';
import '../../../core/profile_relationship_data.dart';
import '../../../core/religion_caste_data.dart';
import '../../sign_up_login_screen/widgets/partner_caste_picker.dart';
import 'package:adithyamatrimony/theme/app_colors.dart';

class EditPreferencesSectionWidget extends StatefulWidget {
  final Map<String, String> initialValues;
  final String profileGender;
  final String profileMotherTongue;
  final void Function(Map<String, String> values) onChanged;

  const EditPreferencesSectionWidget({
    super.key,
    required this.initialValues,
    required this.profileGender,
    this.profileMotherTongue = '',
    required this.onChanged,
  });

  @override
  State<EditPreferencesSectionWidget> createState() =>
      _EditPreferencesSectionWidgetState();
}

class _EditPreferencesSectionWidgetState
    extends State<EditPreferencesSectionWidget> {
  static const _noStatePreference = 'No state preference';

  late final TextEditingController _religionOtherController;
  late final TextEditingController _countryOtherController;
  late final TextEditingController _districtOtherController;
  late final TextEditingController _ageMinController;
  late final TextEditingController _ageMaxController;
  late final TextEditingController _heightFromCmController;
  late final TextEditingController _heightToCmController;

  String _religionMode = 'religion_caste';
  final Set<String> _religionSelections = {};
  final Set<String> _casteSelections = {};
  String? _partnerGender;
  String? _partnerMaritalStatus;
  String? _lookingFor;
  String? _partnerLocationMode;
  String? _partnerState;
  String? _partnerDistrict;
  final List<String> _partnerCountries = [];
  String? _partnerLanguage;
  final Set<String> _partnerLanguages = {};

  int get _minimumAgeFloor =>
      widget.profileGender.toLowerCase() == 'female' ? 21 : 18;

  List<String> get _minimumAgeOptions => List.generate(
    56 - _minimumAgeFloor,
    (index) => '${index + _minimumAgeFloor}',
  );

  static final List<String> _maximumAgeOptions = List.generate(
    36,
    (index) => '${index + 25}',
  );

  String _clampAge(String value, int minimum, int maximum) {
    final age = int.tryParse(value);
    return age == null ? '' : age.clamp(minimum, maximum).toString();
  }

  static const _religionModes = {
    'religion_caste': 'Religion and caste',
    'religion_only': 'Religion only, no caste preference',
    'any_religion': 'No religion preference',
  };

  @override
  void initState() {
    super.initState();
    final initialAgeRange = widget.initialValues['partnerAgeRange'] ?? '';
    final ages = RegExp(
      r'\d+',
    ).allMatches(initialAgeRange).map((m) => m[0]!).toList();
    final initialHeight = widget.initialValues['partnerHeightRange'] ?? '';
    final heightValues = RegExp(
      r'\d+',
    ).allMatches(initialHeight).map((match) => match[0]!).toList();
    final storedHeightCm = widget.initialValues['partnerHeightCm'] ?? '';
    final storedFeet = int.tryParse(
      widget.initialValues['partnerHeightFeet'] ?? '',
    );
    final storedInches = int.tryParse(
      widget.initialValues['partnerHeightInches'] ?? '',
    );
    final legacyHeightCm = storedHeightCm.isNotEmpty
        ? storedHeightCm
        : storedFeet != null || storedInches != null
        ? (((storedFeet ?? 0) * 12 + (storedInches ?? 0)) * 2.54)
              .round()
              .toString()
        : '';
    final isUpperHeightBound = initialHeight.toLowerCase().startsWith('up to');
    final hasFeetNotation =
        initialHeight.contains("'") || initialHeight.contains('"');
    final initialHeightFromCm = isUpperHeightBound
        ? ''
        : legacyHeightCm.isNotEmpty
        ? legacyHeightCm
        : (hasFeetNotation || heightValues.isEmpty ? '' : heightValues.first);
    final initialHeightToCm = isUpperHeightBound
        ? (heightValues.isEmpty ? '' : heightValues.first)
        : (heightValues.length > 1 ? heightValues.last : '');
    final religionValue = widget.initialValues['partnerReligion'] ?? '';
    final casteValue = widget.initialValues['partnerCaste'] ?? '';
    final initialLocationMode =
        widget.initialValues['partnerLocationMode'] ?? '';

    _ageMinController = TextEditingController(
      text: _clampAge(
        widget.initialValues['partnerAgeMin'] ??
            (ages.isNotEmpty ? ages.first : ''),
        _minimumAgeFloor,
        55,
      ),
    );
    _ageMaxController = TextEditingController(
      text: _clampAge(
        widget.initialValues['partnerAgeMax'] ??
            (ages.length > 1 ? ages[1] : ''),
        25,
        60,
      ),
    );
    _heightFromCmController = TextEditingController(text: initialHeightFromCm);
    _heightToCmController = TextEditingController(text: initialHeightToCm);
    _religionSelections.addAll(
      religionValue
          .split(',')
          .map((religion) => religion.trim())
          .where((religion) => kReligions.contains(religion)),
    );
    _casteSelections.addAll(splitPartnerCastes(casteValue));
    _religionMode =
        widget.initialValues['partnerReligionMode'] ??
        (religionValue.isEmpty
            ? 'any_religion'
            : (casteValue.isEmpty ? 'religion_only' : 'religion_caste'));
    _religionOtherController = TextEditingController(
      text: religionValue
          .split(',')
          .map((religion) => religion.trim())
          .where((religion) => !kReligions.contains(religion))
          .join(', '),
    );
    _countryOtherController = TextEditingController();
    _districtOtherController = TextEditingController(
      text: widget.initialValues['partnerDistrictOther'] ?? '',
    );
    _partnerGender =
        kPartnerGenderOptions.contains(widget.initialValues['partnerGender'])
        ? widget.initialValues['partnerGender']
        : 'No preference';
    _lookingFor =
        kLookingForOptions.contains(widget.initialValues['lookingFor'])
        ? widget.initialValues['lookingFor']
        : kDefaultLookingFor;
    _partnerMaritalStatus =
        kPartnerMaritalOptions.contains(
          widget.initialValues['partnerMaritalStatus'],
        )
        ? widget.initialValues['partnerMaritalStatus']
        : 'Single';
    _partnerLocationMode = kPartnerLocationModes.contains(initialLocationMode)
        ? initialLocationMode
        : (widget.initialValues['partnerState']?.isNotEmpty == true
              ? 'India'
              : (widget.initialValues['partnerCountry']?.isNotEmpty == true
                    ? 'Foreign country'
                    : 'India'));
    _partnerState =
        kIndianStatesAndUnionTerritories.contains(
          widget.initialValues['partnerState'],
        )
        ? widget.initialValues['partnerState']
        : widget.initialValues['partnerState'] == _noStatePreference
        ? _noStatePreference
        : null;
    _partnerDistrict =
        districtsForState(
          _partnerState,
        ).contains(widget.initialValues['partnerDistrict'])
        ? widget.initialValues['partnerDistrict']
        : 'No district preference';
    _partnerCountries.addAll(
      (widget.initialValues['partnerCountry'] ?? '')
          .split(',')
          .map((country) => country.trim())
          .where((country) => country.isNotEmpty),
    );
    _partnerLanguage =
        kLanguagePreferenceOptions.contains(
          widget.initialValues['partnerLanguage'],
        )
        ? widget.initialValues['partnerLanguage']
        : (widget.profileMotherTongue.trim().isNotEmpty
              ? widget.profileMotherTongue.trim()
              : 'No preference');
    _partnerLanguages.addAll(
      (widget.initialValues['partnerLanguages'] ?? '')
          .split(',')
          .map((language) => language.trim())
          .where((language) => kPartnerLanguageOptions.contains(language)),
    );

    for (final controller in [
      _ageMinController,
      _ageMaxController,
      _heightFromCmController,
      _heightToCmController,
      _religionOtherController,
      _countryOtherController,
      _districtOtherController,
    ]) {
      controller.addListener(_notifyChange);
    }
  }

  void _notifyChange() {
    final ageMin = _ageMinController.text;
    final ageMax = _ageMaxController.text;
    final fromCm = int.tryParse(_heightFromCmController.text.trim());
    final toCm = int.tryParse(_heightToCmController.text.trim());
    final minimumHeight = fromCm == null
        ? null
        : toCm == null || fromCm <= toCm
        ? fromCm
        : toCm;
    final maximumHeight = toCm == null
        ? null
        : fromCm == null || fromCm <= toCm
        ? toCm
        : fromCm;
    final heightInches = minimumHeight == null
        ? null
        : (minimumHeight / 2.54).round();
    widget.onChanged({
      'partnerAgeMin': ageMin,
      'partnerAgeMax': ageMax,
      'partnerAgeRange': ageMin.isEmpty && ageMax.isEmpty
          ? ''
          : '${ageMin.isEmpty ? _minimumAgeFloor : ageMin}-${ageMax.isEmpty ? '60' : ageMax}',
      'partnerHeightCm': minimumHeight?.toString() ?? '',
      'partnerHeightFeet': heightInches == null ? '' : '${heightInches ~/ 12}',
      'partnerHeightInches': heightInches == null ? '' : '${heightInches % 12}',
      'partnerHeightRange': minimumHeight != null && maximumHeight != null
          ? '$minimumHeight cm - $maximumHeight cm'
          : minimumHeight != null
          ? '$minimumHeight cm and above'
          : maximumHeight != null
          ? 'Up to $maximumHeight cm'
          : '',
      'partnerReligionMode': _religionMode,
      'partnerReligion': _religionMode == 'any_religion'
          ? 'No religion preference'
          : [
              ..._religionSelections,
              if (_religionOtherController.text.trim().isNotEmpty)
                _religionOtherController.text.trim(),
            ].join(', '),
      'partnerCaste': _religionMode != 'religion_caste'
          ? ''
          : _casteSelections.join(kPartnerCasteDelimiter),
      'partnerGender': _partnerGender ?? 'No preference',
      'lookingFor': _lookingFor ?? kDefaultLookingFor,
      'partnerMaritalStatus': _partnerMaritalStatus ?? 'No preference',
      'partnerLocationMode': _partnerLocationMode ?? 'India',
      'partnerState': _partnerState ?? '',
      'partnerDistrict': _partnerDistrict == 'Other district'
          ? _districtOtherController.text.trim()
          : (_partnerDistrict ?? ''),
      'partnerDistrictOther': _districtOtherController.text,
      'partnerCountry': _partnerCountries.join(', '),
      'partnerCountryOther': '',
      'partnerLanguage': _partnerLanguage ?? 'No preference',
      'partnerLanguages': _partnerLanguages.join(', '),
      'partnerPlace': _composePartnerPlace(),
    });
  }

  String _composePartnerPlace() {
    switch (_partnerLocationMode) {
      case 'India':
        if (_partnerState == null) return '';
        if (_partnerState == _noStatePreference) return _noStatePreference;
        if (_partnerDistrict == null ||
            _partnerDistrict == 'No district preference') {
          return _partnerState!;
        }
        final district = _partnerDistrict == 'Other district'
            ? _districtOtherController.text.trim()
            : _partnerDistrict!;
        return district.isEmpty ? _partnerState! : '$district, $_partnerState';
      case 'Foreign country':
        return _partnerCountries.join(', ');
      default:
        return '';
    }
  }

  void _onReligionModeChanged(String? value) {
    if (value == null) return;
    setState(() {
      _religionMode = value;
      if (value == 'any_religion') {
        _religionSelections.clear();
        _casteSelections.clear();
      } else if (value == 'religion_only') {
        _casteSelections.clear();
      }
    });
    _notifyChange();
  }

  void _onReligionChanged(String? value) {
    if (value == null) return;
    setState(() {
      if (!_religionSelections.add(value)) _religionSelections.remove(value);
      final allowed = _casteOptions.map(normalizeCasteName).toSet();
      _casteSelections.removeWhere(
        (caste) =>
            !caste.contains('(user added)') &&
            !allowed.contains(normalizeCasteName(caste)),
      );
    });
    _notifyChange();
  }

  void _onPartnerLocationModeChanged(String? value) {
    setState(() {
      _partnerLocationMode = value;
      if (value != 'India') {
        _partnerState = null;
        _partnerDistrict = null;
      }
      if (value != 'Foreign country') {
        _partnerCountries.clear();
        _countryOtherController.clear();
      }
    });
    _notifyChange();
  }

  void _onPartnerStateChanged(String? value) {
    setState(() {
      _partnerState = value;
      _partnerDistrict = value == _noStatePreference
          ? null
          : 'No district preference';
      _districtOtherController.clear();
    });
    _notifyChange();
  }

  void _addPartnerCountry(String? value) {
    final country = (value ?? '').trim();
    if (country.isEmpty || country == 'Other country') return;
    final exists = _partnerCountries.any(
      (c) => c.toLowerCase() == country.toLowerCase(),
    );
    setState(() {
      if (!exists) _partnerCountries.add(country);
      _countryOtherController.clear();
    });
    _notifyChange();
  }

  void _removePartnerCountry(String country) {
    setState(() => _partnerCountries.remove(country));
    _notifyChange();
  }

  @override
  void dispose() {
    for (final controller in [
      _religionOtherController,
      _countryOtherController,
      _districtOtherController,
      _ageMinController,
      _ageMaxController,
      _heightFromCmController,
      _heightToCmController,
    ]) {
      controller.dispose();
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
            border: Border.all(color: AppColors.line10),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeader(),
              Divider(height: 1, color: AppColors.line10),
              Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildAgeFields(),
                    const SizedBox(height: 14),
                    _buildHeightFields(),
                    const SizedBox(height: 14),
                    _buildReligionFields(),
                    const SizedBox(height: 14),
                    _buildDropdown(
                      'Looking for',
                      _lookingFor,
                      kLookingForOptions,
                      (value) {
                        setState(() => _lookingFor = value);
                        _notifyChange();
                      },
                    ),
                    const SizedBox(height: 14),
                    _buildDropdown(
                      'Looking for gender',
                      _partnerGender,
                      kPartnerGenderOptions,
                      (value) {
                        setState(() => _partnerGender = value);
                        _notifyChange();
                      },
                    ),
                    const SizedBox(height: 14),
                    _buildDropdown(
                      'Looking for marital status',
                      _partnerMaritalStatus,
                      kPartnerMaritalOptions,
                      (value) {
                        setState(() => _partnerMaritalStatus = value);
                        _notifyChange();
                      },
                    ),
                    const SizedBox(height: 14),
                    _buildLocationFields(),
                    const SizedBox(height: 14),
                    _buildDropdown(
                      'Mother tongue preference',
                      _partnerLanguage,
                      [
                        ...kLanguagePreferenceOptions,
                        if (_partnerLanguage != null &&
                            !kLanguagePreferenceOptions.contains(
                              _partnerLanguage,
                            ))
                          _partnerLanguage!,
                      ],
                      (value) {
                        setState(() => _partnerLanguage = value);
                        _notifyChange();
                      },
                    ),
                    const SizedBox(height: 14),
                    _buildLanguageChoices(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() => Padding(
    padding: EdgeInsets.all(14),
    child: Row(
      children: [
        Icon(Icons.favorite_border_rounded, size: 18, color: Color(0xFFC8556A)),
        SizedBox(width: 10),
        Text(
          'Partner Preferences',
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

  Widget _buildAgeFields() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _label('Partner Age Range'),
      const SizedBox(height: 5),
      Row(
        children: [
          Expanded(
            child: _buildDropdown(
              'Minimum age',
              _ageMinController.text.isEmpty ? null : _ageMinController.text,
              _minimumAgeOptions,
              (value) {
                setState(() {
                  _ageMinController.text = value ?? '';
                  final maxAge = int.tryParse(_ageMaxController.text);
                  if (value != null &&
                      maxAge != null &&
                      maxAge < int.parse(value)) {
                    _ageMaxController.text = value;
                  }
                });
                _notifyChange();
              },
            ),
          ),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 10),
            child: Text('to', style: TextStyle(color: AppColors.muted)),
          ),
          Expanded(
            child: _buildDropdown(
              'Maximum age',
              _ageMaxController.text.isEmpty ? null : _ageMaxController.text,
              _maximumAgeOptions,
              (value) {
                setState(() {
                  _ageMaxController.text = value ?? '';
                  final minAge = int.tryParse(_ageMinController.text);
                  if (value != null &&
                      minAge != null &&
                      minAge > int.parse(value)) {
                    _ageMinController.text = value;
                  }
                });
                _notifyChange();
              },
            ),
          ),
        ],
      ),
    ],
  );

  Widget _buildHeightFields() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _label('Partner Height'),
      const SizedBox(height: 5),
      Row(
        children: [
          Expanded(
            child: TextField(
              controller: _heightFromCmController,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(3),
              ],
              decoration: _decoration('From (cm)'),
              style: _inputStyle,
              onChanged: _onHeightRangeChanged,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: _heightToCmController,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(3),
              ],
              decoration: _decoration('To (cm)'),
              style: _inputStyle,
              onChanged: _onHeightRangeChanged,
            ),
          ),
        ],
      ),
      if (_heightRangeIsReversed) ...[
        const SizedBox(height: 4),
        const Text(
          'From height should not exceed To height.',
          style: TextStyle(fontSize: 11, color: Color(0xFFB91C1C)),
        ),
      ],
    ],
  );

  bool get _heightRangeIsReversed {
    final fromCm = int.tryParse(_heightFromCmController.text.trim());
    final toCm = int.tryParse(_heightToCmController.text.trim());
    return fromCm != null && toCm != null && fromCm > toCm;
  }

  void _onHeightRangeChanged(String _) {
    setState(() {});
    _notifyChange();
  }

  Widget _buildReligionFields() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _label('Religion and Caste Preference'),
      const SizedBox(height: 5),
      _buildDropdown(
        'Choose preference',
        _religionMode,
        _religionModes.keys.toList(),
        _onReligionModeChanged,
        labels: _religionModes.values.toList(),
      ),
      if (_religionMode != 'any_religion') ...[
        const SizedBox(height: 10),
        _label('Religion (select all that apply)'),
        const SizedBox(height: 5),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: kReligions
              .where((religion) => religion != kOtherOption)
              .map(
                (religion) => FilterChip(
                  label: Text(religion),
                  selected: _religionSelections.contains(religion),
                  onSelected: (_) => _onReligionChanged(religion),
                ),
              )
              .toList(),
        ),
        const SizedBox(height: 8),
        _buildTextField(_religionOtherController, 'Other religion (optional)', fieldName: 'religion'),
      ],
      if (_religionMode == 'religion_caste' &&
          _religionSelections.isNotEmpty) ...[
        const SizedBox(height: 10),
        _buildCasteField(),
      ],
    ],
  );

  List<String> get _casteOptions => {
    for (final religion in _religionSelections)
      ...castesFor(religion).where((caste) => caste != kOtherOption),
  }.toList();

  Widget _buildCasteField() {
    final selected = _casteSelections.toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _label('Caste / community (search or choose)'),
        const SizedBox(height: 5),
        InkWell(
          key: const ValueKey('partner-caste-field'),
          borderRadius: BorderRadius.circular(12),
          onTap: () async {
            final result = await showPartnerCastePicker(
              context,
              options: _casteOptions,
              selected: _casteSelections,
            );
            if (result == null || !mounted) return;
            setState(() {
              _casteSelections
                ..clear()
                ..addAll(result);
            });
            _notifyChange();
          },
          child: InputDecorator(
            decoration: InputDecoration(
              suffixIcon: const Icon(Icons.search_rounded),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Text(
              selected.isEmpty
                  ? 'No caste preference - tap to search or choose'
                  : '${selected.length} selected',
            ),
          ),
        ),
        if (selected.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              for (final caste in selected)
                InputChip(
                  label: Text(caste),
                  onDeleted: () {
                    setState(() => _casteSelections.remove(caste));
                    _notifyChange();
                  },
                ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildLocationFields() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _label('Preferred Location'),
      const SizedBox(height: 5),
      _buildDropdown(
        'Location preference',
        _partnerLocationMode,
        kPartnerLocationModes,
        _onPartnerLocationModeChanged,
      ),
      if (_partnerLocationMode == 'India') ...[
        const SizedBox(height: 10),
        _buildDropdown('State / Union Territory', _partnerState, [
          ...kIndianStatesAndUnionTerritories,
          _noStatePreference,
        ], _onPartnerStateChanged),
        if (_partnerState != null && _partnerState != _noStatePreference) ...[
          const SizedBox(height: 10),
          _buildDropdown(
            'District',
            _partnerDistrict,
            districtsForState(_partnerState),
            (value) {
              setState(() => _partnerDistrict = value);
              _notifyChange();
            },
          ),
          if (_partnerDistrict == 'Other district') ...[
            const SizedBox(height: 8),
            _buildTextField(_districtOtherController, 'Enter district', fieldName: 'stateName'),
          ],
        ],
      ],
      if (_partnerLocationMode == 'Foreign country') ...[
        const SizedBox(height: 10),
        _buildDropdown(
          'Country',
          null,
          kPartnerCountries.where((c) => c != 'Other country').toList(),
          _addPartnerCountry,
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _buildTextField(
                _countryOtherController,
                'Or type a country name',
                fieldName: 'countryName',
              ),
            ),
            const SizedBox(width: 8),
            FilledButton.icon(
              onPressed: () => _addPartnerCountry(_countryOtherController.text),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFC8556A),
                foregroundColor: Colors.white,
              ),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Add'),
            ),
          ],
        ),
        if (_partnerCountries.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 2,
            children: [
              for (final country in _partnerCountries)
                InputChip(
                  label: Text(country),
                  onDeleted: () => _removePartnerCountry(country),
                  backgroundColor: const Color(0xFFC8556A).withAlpha(51),
                  labelStyle: TextStyle(
                    fontFamily: 'Plus Jakarta Sans',
                    fontSize: 11,
                    color: AppColors.text,
                  ),
                ),
            ],
          ),
        ],
      ],
    ],
  );

  Widget _buildLanguageChoices() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _label('Other language preferences'),
      const SizedBox(height: 6),
      Wrap(
        spacing: 6,
        runSpacing: 2,
        children: [
          for (final language in kPartnerLanguageOptions)
            FilterChip(
              label: Text(language),
              selected: _partnerLanguages.contains(language),
              onSelected: (selected) {
                setState(() {
                  if (selected) {
                    _partnerLanguages.add(language);
                  } else {
                    _partnerLanguages.remove(language);
                  }
                });
                _notifyChange();
              },
              selectedColor: const Color(0xFFC8556A).withAlpha(51),
              checkmarkColor: const Color(0xFFC8556A),
              labelStyle: TextStyle(
                fontFamily: 'Plus Jakarta Sans',
                fontSize: 11,
                color: AppColors.text,
              ),
              backgroundColor: AppColors.bg,
              side: BorderSide(color: AppColors.line10),
            ),
        ],
      ),
    ],
  );

  Widget _buildDropdown(
    String label,
    String? value,
    List<String> options,
    ValueChanged<String?> onChanged, {
    List<String>? labels,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _label(label),
      const SizedBox(height: 4),
      DropdownButtonFormField<String>(
        initialValue: options.contains(value) ? value : null,
        isExpanded: true,
        dropdownColor: AppColors.surface,
        style: _inputStyle,
        decoration: _decoration('Select ${label.toLowerCase()}'),
        items: [
          for (var index = 0; index < options.length; index++)
            DropdownMenuItem(
              value: options[index],
              child: Text(labels == null ? options[index] : labels[index]),
            ),
        ],
        onChanged: onChanged,
      ),
    ],
  );

  Widget _buildTextField(
    TextEditingController controller,
    String hint, {
    String? fieldName,
  }) =>
      TextField(
        controller: controller,
        style: _inputStyle,
        decoration: _decoration(hint),
        onChanged: (value) {
          // Filter out numbers from text-only fields
          if (fieldName != null && isTextOnlyField(fieldName)) {
            final filtered = removeNumbers(value);
            if (filtered != value) {
              controller.text = filtered;
              controller.selection = TextSelection.fromPosition(
                TextPosition(offset: filtered.length),
              );
            }
          }
        },
      );

  Widget _label(String text) => Text(
    text,
    style: TextStyle(
      fontFamily: 'Plus Jakarta Sans',
      fontSize: 11,
      fontWeight: FontWeight.w500,
      color: AppColors.muted,
    ),
  );
  TextStyle get _inputStyle => TextStyle(
    fontFamily: 'Plus Jakarta Sans',
    fontSize: 13,
    color: AppColors.text,
  );

  InputDecoration _decoration(String hint) => InputDecoration(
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
      borderSide: BorderSide(color: AppColors.line10),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: BorderSide(color: AppColors.line10),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: Color(0xFFC8556A), width: 1.5),
    ),
  );
}
