import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show ValueNotifier, debugPrint;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/painting.dart' as painting;
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/content_safety.dart';
import '../core/premium_purchase_config.dart';

/// A photo upload failure with a message that is safe to show to the user.
class PhotoUploadException implements Exception {
  final String message;

  /// True for transient failures (network, timeout, server) where trying the
  /// same photo again can succeed. False when the photo itself is the problem.
  final bool retryable;
  const PhotoUploadException(this.message, {this.retryable = false});

  @override
  String toString() => message;
}

/// Whether retrying the same photo might succeed.
bool photoUploadIsRetryable(Object error) =>
    error is PhotoUploadException ? error.retryable : true;

/// Converts any upload error into a clear, user-facing message.
String photoUploadErrorMessage(Object error) {
  if (error is PhotoUploadException) return error.message;
  if (error is TimeoutException) {
    return 'The upload is taking too long. Check your connection and try again.';
  }
  final text = error.toString().toLowerCase();
  if (text.contains('socket') ||
      text.contains('failed host lookup') ||
      text.contains('network') ||
      text.contains('clientexception')) {
    return 'No internet connection. Check your network and try again.';
  }
  return 'Photo upload failed. Please try again.';
}

class SupabaseService {
  static const String paidMessagingRequiredMessage = 'you are not allowed';
  final savedProfileChanges = ValueNotifier<({String id, bool saved})?>(null);
  final viewedProfileChanges = ValueNotifier<({String id, int revision})?>(
    null,
  );

  static SupabaseService? _instance;
  static SupabaseService get instance => _instance ??= SupabaseService._();

  SupabaseService._();

  static const String supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: '',
  );
  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: '',
  );

  // Initialize Supabase - call this in main()
  static Future<void> initialize() async {
    if (supabaseUrl.isEmpty || supabaseAnonKey.isEmpty) {
      throw Exception(
        'SUPABASE_URL and SUPABASE_ANON_KEY must be defined using --dart-define.',
      );
    }

    await Supabase.initialize(url: supabaseUrl, anonKey: supabaseAnonKey);
  }

  Future<Map<String, dynamic>?> fetchConnectedProfile(String userId) async {
    try {
      final response = await client.rpc(
        'get_connected_matrimony_profile',
        params: {'target_user_id': userId},
      );
      if (response is Map) {
        final profile = Map<String, dynamic>.from(response);
        if ((profile['image_url'] ?? '').toString().isEmpty) {
          final profiles = <Map<String, dynamic>>[
            {...profile, 'user_id': userId},
          ];
          await _addRevealedProfilePhotos(profiles);
          profile['image_url'] = profiles.first['image_url'];
        }
        profile['image_url'] = await _resolveProfilePhotoUrl(
          (profile['image_url'] ?? '').toString(),
        );
        return profile;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  // Get Supabase client only when the SDK has been initialized.
  SupabaseClient? get clientOrNull {
    try {
      return Supabase.instance.client;
    } on AssertionError {
      return null;
    } catch (_) {
      return null;
    }
  }

  // Get Supabase client
  SupabaseClient get client {
    final safeClient = clientOrNull;
    if (safeClient == null) {
      throw StateError(
        'Supabase has not been initialized. Call SupabaseService.initialize() before using the client.',
      );
    }
    return safeClient;
  }

  // Get current user id
  String? get currentUserId => clientOrNull?.auth.currentUser?.id;
  String? get currentUserEmail => clientOrNull?.auth.currentUser?.email;

  Future<String?> updateAccountPassword(String password) async {
    try {
      await client.auth.updateUser(UserAttributes(password: password));
      return null;
    } on AuthException catch (error) {
      return error.message;
    } catch (error) {
      return error.toString();
    }
  }

  // ─── Matrimony Profile Methods ───────────────────────────────────────────

  /// Fetch the current user's matrimony profile. Returns null if not found.
  Future<Map<String, dynamic>?> fetchProfile() async {
    final uid = currentUserId;
    if (uid == null) return null;
    try {
      final response = await client
          .from('matrimony_profiles')
          .select()
          .eq('user_id', uid)
          .maybeSingle();
      if (response == null) return null;
      final profile = Map<String, dynamic>.from(response);
      profile['image_url'] = await _resolveProfilePhotoUrl(
        (profile['image_url'] ?? '').toString(),
      );
      return profile;
    } on PostgrestException {
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Returns true when the signed-in user has saved a matrimony profile.
  /// On query failure, allow normal app access rather than blocking the user.
  Future<bool> hasProfileRecord() async {
    final uid = currentUserId;
    if (uid == null) return false;
    try {
      final response = await client
          .from('matrimony_profiles')
          .select('user_id')
          .eq('user_id', uid)
          .maybeSingle();
      return response != null;
    } catch (_) {
      return true;
    }
  }

  /// Upsert (create or update) the current user's matrimony profile.
  /// Returns true on success, false on failure.
  Future<bool> upsertProfile(Map<String, dynamic> data) async {
    final uid = currentUserId;
    if (uid == null) throw Exception('Not logged in. Please sign in again.');
    try {
      final payload = Map<String, dynamic>.from(data);
      payload['user_id'] = uid;
      if (payload['image_url'] is String) {
        payload['image_url'] = _profilePhotoObjectPath(
          payload['image_url'] as String,
        );
      }
      payload.putIfAbsent(
        'last_seen_at',
        () => DateTime.now().toUtc().toIso8601String(),
      );

      // Use native Supabase upsert — inserts if no row exists, updates if it does.
      // Requires a UNIQUE constraint on user_id (see migration 20260717190000).
      final rows = await client
          .from('matrimony_profiles')
          .upsert(payload, onConflict: 'user_id')
          .select();

      // Without a returned row the write was silently filtered (e.g. by RLS),
      // so report failure instead of a false success.
      if (rows.isEmpty) {
        throw Exception('Save failed: your changes were not stored.');
      }
      final saved = rows.first;
      for (final key in const [
        'school_name',
        'college_name',
        'university_name',
      ]) {
        if (payload[key] is String &&
            '${saved[key] ?? ''}'.trim() != (payload[key] as String).trim()) {
          throw Exception('Save failed: $key was not updated.');
        }
      }

      return true;
    } on PostgrestException catch (e) {
      if (e.code == '23505' && e.message.contains('mobile number')) {
        throw Exception(
          'This mobile number is already registered with another account.',
        );
      }
      throw Exception('Save failed: ${e.message} (code: ${e.code})');
    } catch (e) {
      rethrow;
    }
  }

  /// True when another account already uses this mobile number.
  Future<bool> isPhoneRegistered(String phone) async {
    final result = await client.rpc(
      'is_phone_registered',
      params: {'p_phone': phone},
    );
    if (result is! bool) {
      throw StateError(
        'The phone availability check returned an invalid response.',
      );
    }
    return result;
  }

  Future<void> updatePresence() async {
    final uid = currentUserId;
    if (uid == null) return;
    try {
      await client
          .from('matrimony_profiles')
          .update({'last_seen_at': DateTime.now().toUtc().toIso8601String()})
          .eq('user_id', uid);
    } catch (_) {}
  }

  Future<void> recordTruthfulnessSubmission({
    required DateTime acceptedAt,
    required Map<String, dynamic> profileSnapshot,
  }) async {
    await client.from('profile_truthfulness_submissions').insert({
      'user_id': currentUserId,
      'accepted_at': acceptedAt.toUtc().toIso8601String(),
      'agreement_version': 'truthful-profile-v1',
      'profile_snapshot': profileSnapshot,
    });
  }

  static const int maxExtraPhotos = 5;
  static const String _photoWatermark = 'Alliance Matrimony';
  static const int _maxPhotoSide = 1600;

  /// Returns the photo as PNG with the watermark drawn in the bottom-right
  /// corner. Throws [PhotoUploadException] if the file is not a supported
  /// image (JPEG, PNG, WebP, GIF, BMP) or is too large.
  Future<Uint8List> _watermarkedPng(XFile image) async {
    final bytes = await image.readAsBytes();
    if (bytes.length > maxPhotoBytes) {
      throw const PhotoUploadException(
        'This photo is larger than 10 MB. Choose a smaller image.',
      );
    }
    if (!isSupportedImage(bytes)) {
      throw const PhotoUploadException(
        'Unsupported image format. Please use a JPG, PNG, WebP, GIF or BMP photo.',
      );
    }
    try {
      // Decode at a capped size, setting only the longer side so the aspect
      // ratio is preserved (setting both would stretch the photo).
      final header = await ui.instantiateImageCodec(bytes);
      final original = (await header.getNextFrame()).image;
      final isLandscape = original.width >= original.height;
      final longSide = isLandscape ? original.width : original.height;
      final needsResize = longSide > _maxPhotoSide;
      final codec = needsResize
          ? await ui.instantiateImageCodec(
              bytes,
              targetWidth: isLandscape ? _maxPhotoSide : null,
              targetHeight: isLandscape ? null : _maxPhotoSide,
            )
          : header;
      final source = needsResize
          ? (await codec.getNextFrame()).image
          : original;
      final width = source.width.toDouble();
      final height = source.height.toDouble();
      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder);
      canvas.drawImage(source, ui.Offset.zero, ui.Paint());
      final fontSize = (width < height ? width : height) * 0.05;
      final painter = painting.TextPainter(
        text: painting.TextSpan(
          text: _photoWatermark,
          style: painting.TextStyle(
            color: const ui.Color(0xCCFFFFFF),
            fontSize: fontSize,
            fontWeight: ui.FontWeight.w700,
            shadows: const [
              ui.Shadow(color: ui.Color(0xCC000000), blurRadius: 4),
            ],
          ),
        ),
        textDirection: ui.TextDirection.ltr,
      )..layout();
      painter.paint(
        canvas,
        ui.Offset(
          width - painter.width - fontSize * 0.6,
          height - painter.height - fontSize * 0.6,
        ),
      );
      final rendered = await recorder.endRecording().toImage(
        source.width,
        source.height,
      );
      final data = await rendered.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) throw StateError('encode failed');
      return data.buffer.asUint8List();
    } catch (_) {
      throw const PhotoUploadException(
        'This image could not be read. Try a different photo.',
      );
    }
  }

  static const int maxPhotoBytes = 10 * 1024 * 1024;

  static bool isSupportedImage(Uint8List b) {
    if (b.length < 12) return false;
    final jpeg = b[0] == 0xFF && b[1] == 0xD8 && b[2] == 0xFF;
    final png = b[0] == 0x89 && b[1] == 0x50 && b[2] == 0x4E && b[3] == 0x47;
    final gif = b[0] == 0x47 && b[1] == 0x49 && b[2] == 0x46;
    final bmp = b[0] == 0x42 && b[1] == 0x4D;
    final webp =
        b[0] == 0x52 &&
        b[1] == 0x49 &&
        b[2] == 0x46 &&
        b[3] == 0x46 &&
        b[8] == 0x57 &&
        b[9] == 0x45 &&
        b[10] == 0x42 &&
        b[11] == 0x50;
    return jpeg || png || gif || bmp || webp;
  }

  Future<String> _uploadWatermarked(
    XFile image,
    String path, {
    void Function(double progress)? onProgress,
  }) async {
    onProgress?.call(0.05);
    final png = await _watermarkedPng(image);
    final fingerprint = await _photoFingerprint(image);
    if (fingerprint != null && await _isDuplicatePhoto(path, fingerprint)) {
      throw const PhotoUploadException(
        'This photo has already been used on this or another profile. '
        'Please upload your own, original photo.',
      );
    }
    onProgress?.call(0.4);
    try {
      await client.storage
          .from('profile-photos')
          .uploadBinary(
            path,
            png,
            fileOptions: const FileOptions(
              upsert: true,
              contentType: 'image/png',
            ),
          )
          .timeout(photoUploadTimeout);
    } on StorageException catch (e) {
      throw PhotoUploadException(
        _storageErrorMessage(e),
        retryable: !{'413', '401', '403'}.contains(e.statusCode),
      );
    } on TimeoutException {
      throw const PhotoUploadException(
        'The upload is taking too long. Check your connection and try again.',
        retryable: true,
      );
    } catch (e) {
      throw PhotoUploadException(photoUploadErrorMessage(e), retryable: true);
    }
    onProgress?.call(0.9);
    if (fingerprint != null) {
      try {
        await client.rpc(
          'register_photo_fingerprint',
          params: {'p_path': path, 'p_hash': fingerprint},
        );
      } catch (_) {}
    }
    return path;
  }

  /// 64-bit average hash (16 hex chars) of the picked photo. Similar pictures
  /// (resized, recompressed, lightly edited) produce hashes a few bits apart.
  Future<String?> _photoFingerprint(XFile image) async {
    if (kIsWeb) return null;
    try {
      final bytes = await image.readAsBytes();
      final codec = await ui.instantiateImageCodec(
        bytes,
        targetWidth: 8,
        targetHeight: 8,
      );
      final frame = (await codec.getNextFrame()).image;
      final data = await frame.toByteData(format: ui.ImageByteFormat.rawRgba);
      if (data == null || data.lengthInBytes < 8 * 8 * 4) return null;
      final gray = List<int>.generate(64, (i) {
        final o = i * 4;
        return (data.getUint8(o) * 299 +
                data.getUint8(o + 1) * 587 +
                data.getUint8(o + 2) * 114) ~/
            1000;
      });
      final mean = gray.reduce((a, b) => a + b) / 64;
      final out = StringBuffer();
      for (var n = 0; n < 16; n++) {
        var nibble = 0;
        for (var b = 0; b < 4; b++) {
          nibble = (nibble << 1) | (gray[n * 4 + b] >= mean ? 1 : 0);
        }
        out.write(nibble.toRadixString(16));
      }
      return out.toString();
    } catch (_) {
      return null;
    }
  }

  /// Fails open: if the check itself errors, the upload is allowed.
  Future<bool> _isDuplicatePhoto(String path, String fingerprint) async {
    try {
      final result = await client.rpc(
        'is_duplicate_photo',
        params: {'p_path': path, 'p_hash': fingerprint},
      );
      return result == true;
    } catch (_) {
      return false;
    }
  }

  /// Records suspicious behaviour for moderators. Never throws.
  Future<void> reportSuspiciousActivity(
    String kind, [
    String detail = '',
  ]) async {
    final uid = currentUserId;
    if (uid == null) return;
    try {
      await client.from('moderation_flags').insert({
        'user_id': uid,
        'kind': kind,
        'detail': detail.length > 300 ? detail.substring(0, 300) : detail,
      });
    } catch (_) {}
  }

  static const Duration photoUploadTimeout = Duration(seconds: 45);

  String _storageErrorMessage(StorageException e) {
    final status = int.tryParse(e.statusCode ?? '');
    if (status == 413) {
      return 'This photo is too large to upload. Choose a smaller image.';
    }
    if (status == 401 || status == 403) {
      return 'Your session has expired. Please sign in again and retry.';
    }
    return 'Photo upload failed: ${e.message}';
  }

  Future<String> uploadProfilePhoto(
    XFile image, {
    void Function(double progress)? onProgress,
  }) async {
    final uid = currentUserId;
    if (uid == null) {
      throw const PhotoUploadException('Not logged in. Please sign in again.');
    }
    final path = await _uploadWatermarked(
      image,
      '$uid/profile.png',
      onProgress: onProgress,
    );
    final String url;
    try {
      url = await client.storage
          .from('profile-photos')
          .createSignedUrl(path, 3600)
          .timeout(const Duration(seconds: 20));
    } catch (e) {
      throw PhotoUploadException(photoUploadErrorMessage(e), retryable: true);
    }
    // The file was overwritten, so replace any cached URL for this path.
    _cacheSignedUrl(path, url);
    onProgress?.call(1);
    return url;
  }

  /// Returns the signed URLs of the user's additional photos keyed by storage path.
  Future<Map<String, String>> fetchExtraPhotos() async {
    final uid = currentUserId;
    if (uid == null) return {};
    try {
      final row = await client
          .from('matrimony_profiles')
          .select('extra_photo_paths')
          .eq('user_id', uid)
          .maybeSingle();
      final paths = List<String>.from(row?['extra_photo_paths'] ?? const []);
      final urls = await _resolveProfilePhotoUrls(paths);
      return {
        for (var index = 0; index < paths.length; index++)
          if (urls[index].isNotEmpty) paths[index]: urls[index],
      };
    } catch (_) {
      return {};
    }
  }

  Future<String> setExtraPhotoAsProfile(String path) async {
    final uid = currentUserId;
    if (uid == null) throw StateError('Please sign in again.');
    final photos = await fetchExtraPhotos();
    if (!photos.containsKey(path)) {
      throw StateError('This photo is no longer in your gallery.');
    }
    final destination =
        '$uid/primary_${DateTime.now().microsecondsSinceEpoch}.png';
    await client.storage.from('profile-photos').copy(path, destination);
    final url = await client.storage
        .from('profile-photos')
        .createSignedUrl(destination, 3600);
    final saved = await updateProfileFields({'image_url': destination});
    if (!saved) throw StateError('Could not save your profile picture.');
    return url;
  }

  /// Whether other members can see this user's photos (default: visible).
  Future<bool> fetchShowPhotosToOthers() async {
    final uid = currentUserId;
    if (uid == null) return true;
    try {
      final row = await client
          .from('matrimony_profiles')
          .select('photo_visibility')
          .eq('user_id', uid)
          .maybeSingle();
      final visibility = row?['photo_visibility'];
      return visibility == null || visibility != 'private';
    } catch (_) {
      return true;
    }
  }

  Future<bool> setShowPhotosToOthers(bool show) async {
    final uid = currentUserId;
    if (uid == null) return false;
    try {
      final rows = await client
          .from('matrimony_profiles')
          .update({'photo_visibility': show ? 'public' : 'private'})
          .eq('user_id', uid)
          .select('user_id');
      return rows.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  /// Resolves a profile code (e.g. ALMA0001234) to a user id, or null.
  Future<String?> findUserIdByProfileCode(String code) async {
    try {
      final response = await client.rpc(
        'find_profile_user_id_by_code',
        params: {'code': code.trim()},
      );
      return response?.toString();
    } catch (_) {
      return null;
    }
  }

  /// Signed URLs of another member's extra photos the caller is allowed to see.
  Future<List<String>> fetchProfileExtraPhotos(String profileUserId) async {
    try {
      final response = await client.rpc(
        'get_profile_extra_photos',
        params: {'target_user_id': profileUserId},
      );
      final paths = List<String>.from(response ?? const []);
      final urls = await _resolveProfilePhotoUrls(paths);
      return urls.where((url) => url.isNotEmpty).toList();
    } catch (_) {
      return [];
    }
  }

  Future<Map<String, dynamic>?> fetchProfileLifestyle(
    String profileUserId,
  ) async {
    try {
      final response = await client.rpc(
        'get_discover_profile_lifestyle',
        params: {'target_user_id': profileUserId},
      );
      if (response is Map) return Map<String, dynamic>.from(response);
      return null;
    } on PostgrestException catch (error) {
      debugPrint('Could not fetch profile lifestyle: ${error.message}');
      return null;
    }
  }

  Future<Map<String, dynamic>?> fetchDiscoverProfileDetails(
    String profileUserId,
  ) async {
    try {
      final response = await client.rpc(
        'get_discover_profile_details',
        params: {'target_user_id': profileUserId},
      );
      if (response is Map) return Map<String, dynamic>.from(response);
      return null;
    } on PostgrestException catch (error) {
      debugPrint('Could not fetch profile details: ${error.message}');
      return null;
    }
  }

  Future<String> fetchOwnProfileBio() async {
    final uid = currentUserId;
    if (uid == null) throw StateError('Sign in to view your bio.');
    final response = await client
        .from('matrimony_profiles')
        .select('bio')
        .eq('user_id', uid)
        .single();
    return (response['bio'] ?? '').toString();
  }

  Future<Map<String, dynamic>> fetchOwnMarriageGoals() async {
    final uid = currentUserId;
    if (uid == null) throw StateError('Sign in to view your marriage goals.');
    final response = await client
        .from('matrimony_profiles')
        .select('marriage_goal_timing, marriage_goal_details')
        .eq('user_id', uid)
        .single();
    return Map<String, dynamic>.from(response);
  }

  Future<Map<String, dynamic>> fetchOwnPhysicalAppearance() async {
    final uid = currentUserId;
    if (uid == null) throw StateError('Sign in to view your physical details.');
    final response = await client
        .from('matrimony_profiles')
        .select(
          'height_cm, weight_kg, complexion, blood_group, body_type, '
          'hair_color, hair_type, facial_hair, eye_color, eye_wear, appearance',
        )
        .eq('user_id', uid)
        .single();
    return Map<String, dynamic>.from(response);
  }

  Future<Map<String, dynamic>> fetchOwnLifestylePreferences() async {
    final uid = currentUserId;
    if (uid == null) throw StateError('Sign in to view your lifestyle.');
    final response = await client
        .from('matrimony_profiles')
        .select(
          'eating_habits, smoking_status, drinking_status, pets_details, '
          'favourite_sports, favourite_places, places_visited, '
          'favourite_books, movies_and_music, body_art, workout, cooking_skills',
        )
        .eq('user_id', uid)
        .single();
    return Map<String, dynamic>.from(response);
  }

  Future<Map<String, dynamic>> fetchOwnSearchDetails() async {
    final uid = currentUserId;
    if (uid == null) throw StateError('Sign in to view search details.');
    final response = await client
        .from('matrimony_profiles')
        .select(
          'search_family_status, search_family_type, search_family_values, '
          'search_employment_type, search_residence_country, '
          'search_residence_state, search_residence_district, '
          'search_suddha_jadhagam, physical_status_search_visible, '
          'current_city, citizenship',
        )
        .eq('user_id', uid)
        .single();
    return Map<String, dynamic>.from(response);
  }

  Future<Map<String, Map<String, dynamic>>> fetchSearchProfileDetails(
    List<String> userIds,
  ) async {
    if (userIds.isEmpty) return {};
    final response = await client.rpc(
      'get_search_profile_details',
      params: {'target_user_ids': userIds},
    );
    return {
      for (final row in List<Map<String, dynamic>>.from(response))
        row['user_id'].toString(): Map<String, dynamic>.from(
          row['details'] as Map,
        ),
    };
  }

  Future<void> recordProfileView(String profileId) async {
    final uid = currentUserId;
    if (uid == null) throw StateError('Sign in to record viewed profiles.');
    if (uid == profileId) return;
    await client.from('profile_search_views').upsert({
      'viewer_id': uid,
      'viewed_user_id': profileId,
    }, onConflict: 'viewer_id,viewed_user_id');
    viewedProfileChanges.value = (
      id: profileId,
      revision: (viewedProfileChanges.value?.revision ?? 0) + 1,
    );
  }

  Future<void> clearProfileViews() async {
    final uid = currentUserId;
    if (uid == null) throw StateError('Sign in to clear viewed profiles.');
    await client.from('profile_search_views').delete().eq('viewer_id', uid);
  }

  Future<Map<String, dynamic>> fetchOwnChoiceField(
    String column,
    String? otherColumn,
  ) async {
    final uid = currentUserId;
    if (uid == null) throw StateError('Sign in to view your profile choices.');
    final columns = [column, if (otherColumn != null) otherColumn].join(', ');
    final response = await client
        .from('matrimony_profiles')
        .select(columns)
        .eq('user_id', uid)
        .single();
    return Map<String, dynamic>.from(response);
  }

  Future<bool> fetchGuestProfileVisibility() async {
    final uid = currentUserId;
    if (uid == null) throw StateError('Sign in to view guest visibility.');
    final response = await client
        .from('matrimony_profiles')
        .select('guest_profile_visible')
        .eq('user_id', uid)
        .single();
    return response['guest_profile_visible'] == true;
  }

  Future<String?> fetchDiscoverProfileBio(String profileUserId) async {
    final response = await client.rpc(
      'get_discover_profile_bio',
      params: {'target_user_id': profileUserId},
    );
    if (response == null) return null;
    if (response is String) return response;
    throw StateError('Unexpected profile bio response.');
  }

  Future<bool> addExtraPhoto(
    XFile image, {
    void Function(double progress)? onProgress,
  }) async {
    final uid = currentUserId;
    if (uid == null) return false;
    final row = await client
        .from('matrimony_profiles')
        .select('extra_photo_paths')
        .eq('user_id', uid)
        .maybeSingle();
    final paths = List<String>.from(row?['extra_photo_paths'] ?? const []);
    if (paths.length >= maxExtraPhotos) return false;
    final path = await _uploadWatermarked(
      image,
      '$uid/extra_${DateTime.now().millisecondsSinceEpoch}.png',
      onProgress: onProgress,
    );
    await client
        .from('matrimony_profiles')
        .update({
          'extra_photo_paths': [...paths, path],
        })
        .eq('user_id', uid);
    return true;
  }

  Future<void> removeExtraPhoto(String path) async {
    final uid = currentUserId;
    if (uid == null) return;
    final row = await client
        .from('matrimony_profiles')
        .select('extra_photo_paths')
        .eq('user_id', uid)
        .maybeSingle();
    final paths = List<String>.from(row?['extra_photo_paths'] ?? const [])
      ..remove(path);
    await client
        .from('matrimony_profiles')
        .update({'extra_photo_paths': paths})
        .eq('user_id', uid);
    try {
      await client.storage.from('profile-photos').remove([path]);
    } catch (_) {}
    try {
      await client.rpc('forget_photo_fingerprint', params: {'p_path': path});
    } catch (_) {}
  }

  String _profilePhotoObjectPath(String value) {
    final trimmed = value.trim();
    final uri = Uri.tryParse(trimmed);
    if (uri == null || !uri.hasScheme) return trimmed;
    final bucketIndex = uri.pathSegments.indexOf('profile-photos');
    if (bucketIndex < 0 || bucketIndex == uri.pathSegments.length - 1) {
      return trimmed;
    }
    return uri.pathSegments.skip(bucketIndex + 1).join('/');
  }

  // Signed URLs are cached so the same photo keeps the same URL; a fresh
  // signature on every fetch defeats the image disk cache and re-downloads.
  final Map<String, ({String url, DateTime expires})> _signedUrlCache = {};
  static const Duration _signedUrlTtl = Duration(minutes: 50);

  String? _cachedSignedUrl(String objectPath) {
    final hit = _signedUrlCache[objectPath];
    if (hit == null) return null;
    if (hit.expires.isBefore(DateTime.now())) {
      _signedUrlCache.remove(objectPath);
      return null;
    }
    return hit.url;
  }

  void _cacheSignedUrl(String objectPath, String url) {
    _signedUrlCache[objectPath] = (
      url: url,
      expires: DateTime.now().add(_signedUrlTtl),
    );
  }

  Future<String> _resolveProfilePhotoUrl(String value) async {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return '';
    final objectPath = _profilePhotoObjectPath(trimmed);
    if (objectPath == trimmed && Uri.tryParse(trimmed)?.hasScheme == true) {
      return trimmed;
    }
    final cached = _cachedSignedUrl(objectPath);
    if (cached != null) return cached;
    try {
      final url = await client.storage
          .from('profile-photos')
          .createSignedUrl(objectPath, 3600);
      _cacheSignedUrl(objectPath, url);
      return url;
    } catch (error) {
      debugPrint(
        'Could not create a signed profile photo URL (${error.runtimeType}).',
      );
      return '';
    }
  }

  Future<List<String>> _resolveProfilePhotoUrls(List<String> values) async {
    final pathsByIndex = <int, String>{};
    final missing = <String>{};
    final urls = List<String>.filled(values.length, '');
    for (var index = 0; index < values.length; index++) {
      final raw = values[index].trim();
      if (raw.isEmpty) continue;
      final objectPath = _profilePhotoObjectPath(raw);
      if (objectPath == raw && Uri.tryParse(raw)?.hasScheme == true) {
        urls[index] = raw;
        continue;
      }
      pathsByIndex[index] = objectPath;
      if (_cachedSignedUrl(objectPath) == null) missing.add(objectPath);
    }
    if (missing.isNotEmpty) {
      try {
        final results = await client.storage
            .from('profile-photos')
            .createSignedUrlsResult(missing.toList(), 3600);
        var failedCount = 0;
        for (final item in results) {
          if (item is SignedUrlSuccess && item.signedUrl.isNotEmpty) {
            _cacheSignedUrl(item.path, item.signedUrl);
          } else {
            failedCount++;
          }
        }
        if (failedCount > 0) {
          debugPrint(
            'Could not create signed URLs for $failedCount profile photos.',
          );
        }
      } catch (error) {
        debugPrint(
          'Could not create signed profile photo URLs (${error.runtimeType}).',
        );
      }
    }
    for (final entry in pathsByIndex.entries) {
      urls[entry.key] = _cachedSignedUrl(entry.value) ?? '';
    }
    return urls;
  }

  /// Replaces `image_url` on every profile with a signed URL using one batched
  /// storage request instead of one request per profile.
  Future<void> _resolveProfileImageUrls(
    List<Map<String, dynamic>> profiles,
  ) async {
    final urls = await _resolveProfilePhotoUrls([
      for (final profile in profiles) (profile['image_url'] ?? '').toString(),
    ]);
    for (var index = 0; index < profiles.length; index++) {
      profiles[index]['image_url'] = urls[index];
    }
  }

  Future<void> _addRevealedProfilePhotos(
    List<Map<String, dynamic>> profiles,
  ) async {
    final missing = profiles
        .where((profile) => (profile['image_url'] ?? '').toString().isEmpty)
        .toList();
    if (missing.isEmpty) return;
    try {
      final rows = await client.rpc(
        'get_revealed_profile_photo_paths',
        params: {
          'target_user_ids': missing
              .map((profile) => profile['user_id'])
              .whereType<String>()
              .toList(),
        },
      );
      final paths = {
        for (final row in List<Map<String, dynamic>>.from(rows))
          row['user_id']: row['image_url'],
      };
      for (final profile in missing) {
        profile['image_url'] = paths[profile['user_id']] ?? '';
      }
    } catch (error) {
      debugPrint('Could not load shared profile photos: $error');
    }
  }

  Future<bool> hasRevealedMyPhotos(String profileId) async =>
      await client.rpc(
            'my_photo_reveal_status',
            params: {'target_user_id': profileId},
          )
          as bool;

  Future<void> setMyPhotoReveal(
    String profileId, {
    required bool reveal,
  }) async {
    await client.rpc(
      'set_my_photo_reveal',
      params: {'target_user_id': profileId, 'reveal': reveal},
    );
  }

  Future<String> profileContactMembershipStatus(String profileUserId) async {
    final response = await client.rpc(
      'profile_contact_membership_status',
      params: {'target_user_id': profileUserId},
    );
    if (response != 'eligible' &&
        response != 'viewer_not_paid' &&
        response != 'owner_not_paid') {
      throw StateError('Invalid contact membership status: $response');
    }
    return response as String;
  }

  Future<Map<String, dynamic>?> fetchProfileCommunicationDetails(
    String profileUserId,
  ) async {
    final response = await client.rpc(
      'get_profile_communication_details',
      params: {'target_user_id': profileUserId},
    );
    if (response == null) return null;
    if (response is! Map) throw StateError('Invalid communication details');
    return Map<String, dynamic>.from(response);
  }

  Future<bool> profileAllowsContactDetails(String profileUserId) async {
    return await client.rpc(
          'profile_contact_details_opted_in',
          params: {'target_user_id': profileUserId},
        )
        as bool;
  }

  Future<String?> fetchContactDetailsRequestStatus(String profileUserId) async {
    final response = await client.rpc(
      'profile_contact_request_status',
      params: {'target_user_id': profileUserId},
    );
    return response?.toString();
  }

  Future<String?> requestProfileContactDetails(String profileUserId) async {
    try {
      final response = await client.rpc(
        'request_profile_contact_details',
        params: {'target_user_id': profileUserId},
      );
      return response?.toString();
    } catch (_) {
      return null;
    }
  }

  Future<bool> respondToContactDetailsRequest({
    required String requestId,
    required bool approve,
  }) async {
    try {
      return await client.rpc(
            'respond_profile_contact_request',
            params: {'request_id': requestId, 'approve': approve},
          )
          as bool;
    } catch (_) {
      return false;
    }
  }

  Future<bool> sendProfileInformationRequest({
    required String targetUserId,
    required String fieldLabel,
    required String requesterName,
  }) async {
    try {
      final currentUser = Supabase.instance.client.auth.currentUser;
      if (currentUser == null) return false;

      // Record the request and send a push notification via RPC
      final result = await client.rpc(
        'send_profile_information_request',
        params: {
          'target_user_id': targetUserId,
          'field_label': fieldLabel,
          'requester_id': currentUser.id,
          'requester_name': requesterName,
        },
      );
      return result == true;
    } catch (error) {
      debugPrint('Error sending profile information request: $error');
      return false;
    }
  }

  Future<({bool success, String message})> requestAccountDeletion({
    required String email,
    required String phone,
    required String profileId,
    required String userId,
    required String reason,
  }) async {
    try {
      final response = await client.functions.invoke(
        'account-deletion',
        body: {
          'action': 'request',
          'email': email,
          'phone': phone,
          'profile_id': profileId,
          'user_id': userId,
          'reason': reason,
        },
      );
      final data = response.data;
      final message = data is Map
          ? (data['message'] ?? data['error'] ?? '').toString()
          : '';
      return (
        success: response.status >= 200 && response.status < 300,
        message: message.isNotEmpty
            ? message
            : 'Unable to submit the deletion request.',
      );
    } catch (error) {
      return (
        success: false,
        message: 'Unable to submit the deletion request: $error',
      );
    }
  }

  Future<Map<String, dynamic>?> fetchPartnerPreferenceDetails(
    String profileUserId,
  ) async {
    try {
      final response = await client.rpc(
        'get_partner_preference_details',
        params: {'target_user_id': profileUserId},
      );
      return response is Map ? Map<String, dynamic>.from(response) : null;
    } catch (_) {
      return null;
    }
  }

  Future<bool> hasActivePremiumAccess() async {
    if (kTemporaryFullAccess) return true;
    return hasActiveMembershipPurchase();
  }

  Future<bool> hasActiveMembershipPurchase() async {
    final uid = currentUserId;
    if (uid == null) return false;
    try {
      final now = DateTime.now().toUtc().toIso8601String();
      final purchase = await client
          .from('premium_purchases')
          .select('user_id')
          .eq('user_id', uid)
          .eq('is_active', true)
          .or('valid_until.is.null,valid_until.gt.$now')
          .limit(1)
          .maybeSingle();
      return purchase != null;
    } catch (_) {
      return false;
    }
  }

  /// Saves the local security (passcode/biometric) settings to the backend so
  /// they can be recovered on another device. [passcodeHash] should already be
  /// hashed client-side (never send a plaintext passcode).
  Future<bool> updateSecuritySettings({
    String? passcodeHash,
    bool? biometricEnabled,
  }) async {
    final uid = currentUserId;
    if (uid == null) return false;
    final fields = <String, dynamic>{
      if (passcodeHash != null) 'passcode_hash': passcodeHash,
      if (biometricEnabled != null) 'biometric_enabled': biometricEnabled,
    };
    if (fields.isEmpty) return true;
    try {
      await client.from('matrimony_profiles').update(fields).eq('user_id', uid);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Update specific fields of the current user's matrimony profile.
  /// Returns true on success, false on failure.
  Future<bool> updateProfileFields(Map<String, dynamic> fields) async {
    final uid = currentUserId;
    if (uid == null) return false;
    try {
      final payload = Map<String, dynamic>.from(fields);
      for (final key in ['image_url', 'selfie_image_url']) {
        if (payload[key] is String) {
          payload[key] = _profilePhotoObjectPath(payload[key] as String);
        }
      }
      final rows = await client
          .from('matrimony_profiles')
          .update(payload)
          .eq('user_id', uid)
          .select('user_id');
      return rows.isNotEmpty;
    } on PostgrestException {
      return false;
    } catch (_) {
      return false;
    }
  }

  /// Permanently deletes the current user's app data and Auth account.
  Future<void> deleteCurrentUserData() async {
    if (currentUserId == null) {
      throw Exception('No signed-in user was found.');
    }
    try {
      await client.rpc('delete_my_account_data');
      try {
        await client.auth.signOut();
      } on AuthException {
        // The Auth user may already be invalidated by the deletion cascade.
      }
    } on PostgrestException catch (e) {
      throw Exception('Account deletion failed: ${e.message}');
    } on AuthException catch (e) {
      throw Exception('Account deletion failed: ${e.message}');
    }
  }

  // ─── Phone OTP Auth Methods ───────────────────────────────────────────────

  /// Send a phone OTP via Supabase Auth (SMS).
  /// [phone] must be in E.164 format, e.g. +919876543210
  /// Returns null on success, or an error message string on failure.
  Future<String?> sendPhoneOtp(String phone) async {
    try {
      await client.auth.signInWithOtp(phone: phone);
      return null; // success
    } on AuthException catch (e) {
      return e.message;
    } catch (e) {
      return e.toString();
    }
  }

  /// Verify the phone OTP entered by the user.
  /// Returns null on success, or an error message string on failure.
  Future<String?> verifyPhoneOtp(String phone, String token) async {
    try {
      await client.auth.verifyOTP(
        phone: phone,
        token: token,
        type: OtpType.sms,
      );
      return null; // success
    } on AuthException catch (e) {
      return e.message;
    } catch (e) {
      return e.toString();
    }
  }

  // ─── Email OTP Auth Methods ───────────────────────────────────────────────

  /// Send an email OTP via Supabase Auth.
  /// Returns null on success, or an error message string on failure.
  Future<String?> sendEmailOtp(String email) async {
    try {
      await client.auth.signInWithOtp(email: email);
      return null; // success
    } on AuthException catch (e) {
      return e.message;
    } catch (e) {
      return e.toString();
    }
  }

  /// Resolves an email or 10-digit mobile number to the account email.
  Future<String?> resolveLoginEmail(String identifier) async {
    final value = identifier.trim();
    if (value.contains('@')) return value;
    try {
      final result = await client.rpc(
        'login_email_for_phone',
        params: {'p_phone': value},
      );
      return result is String && result.isNotEmpty ? result : null;
    } catch (_) {
      return null;
    }
  }

  /// Claims a paid website order matching the signed-in email or supplied phone.
  Future<bool> claimMembership(String phone) async {
    try {
      final result = await client.rpc(
        'claim_membership',
        params: {'p_phone': phone},
      );
      return result == true;
    } catch (error, stackTrace) {
      debugPrint('Could not claim website membership: $error\n$stackTrace');
      return false;
    }
  }

  /// Verify the email OTP entered by the user.
  /// Returns null on success, or an error message string on failure.
  Future<String?> verifyEmailOtp(String email, String token) async {
    try {
      await client.auth.verifyOTP(
        email: email,
        token: token,
        type: OtpType.email,
      );
      return null; // success
    } on AuthException catch (e) {
      return e.message;
    } catch (e) {
      return e.toString();
    }
  }

  // ─── Email + Password Auth Methods ───────────────────────────────────────

  /// Sign in with email and password.
  /// Returns null on success, or an error message string on failure.
  Future<String?> signInWithPassword(String email, String password) async {
    try {
      await client.auth.signInWithPassword(email: email, password: password);
      return null;
    } on AuthException catch (e) {
      return e.message;
    } catch (e) {
      return e.toString();
    }
  }

  /// Send a password recovery email for an existing account.
  /// Returns null on success, or an error message string on failure.
  Future<String?> sendPasswordResetEmail(String email) async {
    // The recovery page opens in a browser that has no PKCE code verifier, so
    // the email must carry implicit-flow tokens instead of a ?code= link.
    final mainClient = Supabase.instance.client;
    final apiKey = mainClient.auth.headers['apikey'];
    if (apiKey == null || apiKey.isEmpty) {
      return 'Supabase API key is not configured.';
    }
    final recoveryClient = SupabaseClient(
      mainClient.rest.url.replaceFirst(RegExp(r'/rest/v1/?$'), ''),
      apiKey,
      authOptions: const AuthClientOptions(authFlowType: AuthFlowType.implicit),
    );
    try {
      await recoveryClient.auth.resetPasswordForEmail(
        email,
        redirectTo:
            'https://www.alliancematrimony.online/password-recovery.html',
      );
      return null;
    } on AuthException catch (e) {
      return e.message;
    } catch (e) {
      return e.toString();
    } finally {
      await recoveryClient.dispose();
    }
  }

  /// Sign up with email and password.
  /// Returns null on success, or an error message string on failure.
  Future<String?> signUpWithPassword(
    String email,
    String password, {
    Map<String, dynamic>? metadata,
  }) async {
    try {
      final response = await client.auth.signUp(
        email: email,
        password: password,
        data: metadata,
      );
      if (response.session == null) {
        return 'Please sign in or confirm your email before continuing signup.';
      }
      return null;
    } on AuthException catch (e) {
      return e.message;
    } catch (e) {
      return e.toString();
    }
  }

  // ─── Chat Methods ─────────────────────────────────────────────────────────

  /// Get or create a conversation between the current user and another user.
  Future<String?> getOrCreateConversation(String otherUserId) async {
    final uid = currentUserId;
    if (uid == null) return null;
    try {
      // Try to find existing conversation
      final existing = await client
          .from('chat_conversations')
          .select('id')
          .or(
            'and(participant_one.eq.$uid,participant_two.eq.$otherUserId),and(participant_one.eq.$otherUserId,participant_two.eq.$uid)',
          )
          .maybeSingle();

      if (existing != null) return existing['id'] as String;

      final created = await client
          .from('chat_conversations')
          .insert({'participant_one': uid, 'participant_two': otherUserId})
          .select('id')
          .single();

      return created['id'] as String;
    } on PostgrestException {
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<String?> requestChat(String otherUserId) async {
    try {
      return await client.rpc(
            'request_chat',
            params: {'target_user_id': otherUserId},
          )
          as String?;
    } catch (_) {
      return null;
    }
  }

  Future<bool> respondToChatRequest(
    String requestId, {
    required bool accept,
  }) async {
    try {
      return await client.rpc(
            'respond_chat_request',
            params: {'request_id': requestId, 'approve': accept},
          )
          as bool;
    } catch (_) {
      return false;
    }
  }

  Future<List<Map<String, dynamic>>> fetchChatRequests({
    required bool received,
  }) async {
    final uid = currentUserId;
    if (uid == null) return [];
    try {
      final response = await client
          .from('chat_requests')
          .select('*')
          .eq(received ? 'receiver_id' : 'sender_id', uid)
          .order('created_at', ascending: false);
      final enriched = <Map<String, dynamic>>[];
      for (final request in List<Map<String, dynamic>>.from(response)) {
        final otherId =
            (received ? request['sender_id'] : request['receiver_id'])
                as String;
        enriched.add({
          ...request,
          'other_user_id': otherId,
          'profile': await fetchConnectedProfile(otherId),
        });
      }
      return enriched;
    } catch (_) {
      return [];
    }
  }

  RealtimeChannel subscribeToChatRequests({required void Function() onUpdate}) {
    final uid = currentUserId;
    return client
        .channel('chat_requests_$uid')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'chat_requests',
          callback: (payload) {
            final row = payload.newRecord.isNotEmpty
                ? payload.newRecord
                : payload.oldRecord;
            if (row['sender_id'] == uid || row['receiver_id'] == uid) {
              onUpdate();
            }
          },
        )
        .subscribe();
  }

  /// Fetch all conversations for the current user, joined with the other participant's profile.
  Future<List<Map<String, dynamic>>> fetchConversations() async {
    final uid = currentUserId;
    if (uid == null) return [];
    try {
      final response = await client
          .from('chat_conversations')
          .select('*')
          .or('participant_one.eq.$uid,participant_two.eq.$uid')
          .order('last_message_at', ascending: false);

      final conversations = List<Map<String, dynamic>>.from(response);

      // Enrich each conversation with the other participant's profile
      final enriched = <Map<String, dynamic>>[];
      for (final conv in conversations) {
        final otherId = conv['participant_one'] == uid
            ? conv['participant_two'] as String
            : conv['participant_one'] as String;

        final profile = await fetchConnectedProfile(otherId);

        enriched.add({
          ...conv,
          'other_user_id': otherId,
          'other_name': profile != null
              ? '${profile['first_name'] ?? ''} ${profile['last_name'] ?? ''}'
                    .trim()
              : 'Unknown',
          'other_avatar': profile?['image_url'] ?? '',
        });
      }
      return enriched;
    } on PostgrestException {
      return [];
    } catch (_) {
      return [];
    }
  }

  /// Fetch messages for a conversation, ordered oldest first.
  Future<List<Map<String, dynamic>>> fetchMessages(
    String conversationId,
  ) async {
    try {
      final response = await client
          .from('chat_messages')
          .select('*')
          .eq('conversation_id', conversationId)
          .order('created_at', ascending: true);
      return List<Map<String, dynamic>>.from(response);
    } on PostgrestException {
      return [];
    } catch (_) {
      return [];
    }
  }

  Future<void> markReceivedMessagesRead(String conversationId) async {
    final uid = currentUserId;
    if (uid == null) return;
    try {
      await client
          .from('chat_messages')
          .update({
            'is_read': true,
            'read_at': DateTime.now().toIso8601String(),
          })
          .eq('conversation_id', conversationId)
          .neq('sender_id', uid)
          .eq('is_read', false);
    } catch (_) {}
  }

  static const int maxMessagesPerConversation = 50;

  Future<int?> countConversationMessages(String conversationId) async {
    try {
      final rows = await client
          .from('chat_messages')
          .select('id')
          .eq('conversation_id', conversationId)
          .limit(maxMessagesPerConversation);
      return (rows as List).length;
    } catch (_) {
      return null;
    }
  }

  Future<bool> deleteConversationMessages(String conversationId) async {
    try {
      return await client.rpc(
            'clear_chat_conversation_messages',
            params: {'target_conversation_id': conversationId},
          )
          as bool;
    } catch (_) {
      return false;
    }
  }

  /// Send a message in a conversation. Returns the inserted message or null.
  Future<Map<String, dynamic>?> sendMessage({
    required String conversationId,
    required String content,
  }) async {
    final uid = currentUserId;
    if (uid == null) return null;
    try {
      final message = await client
          .from('chat_messages')
          .insert({
            'conversation_id': conversationId,
            'sender_id': uid,
            'content': content,
          })
          .select()
          .single();

      // Update last_message on the conversation
      await client
          .from('chat_conversations')
          .update({
            'last_message': content,
            'last_message_at': DateTime.now().toIso8601String(),
          })
          .eq('id', conversationId);

      return message;
    } on PostgrestException {
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Edits the current user's own message. Returns the updated row or null.
  Future<Map<String, dynamic>?> editMessage({
    required String messageId,
    required String content,
  }) async {
    try {
      final row = await client.rpc(
        'edit_chat_message',
        params: {'target_message_id': messageId, 'new_content': content},
      );
      return Map<String, dynamic>.from(row as Map);
    } catch (_) {
      return null;
    }
  }

  /// Deletes the current user's own message for both participants.
  Future<bool> deleteMessageForEveryone(String messageId) async {
    try {
      await client.rpc(
        'delete_chat_message_for_everyone',
        params: {'target_message_id': messageId},
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Subscribe to new messages in a conversation.
  RealtimeChannel subscribeToMessages({
    required String conversationId,
    required void Function(Map<String, dynamic> message) onNewMessage,
    void Function(Map<String, dynamic> message)? onMessageUpdated,
  }) {
    final channel = client
        .channel('chat_messages_$conversationId')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'chat_messages',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'conversation_id',
            value: conversationId,
          ),
          callback: (payload) {
            onNewMessage(Map<String, dynamic>.from(payload.newRecord));
          },
        );
    if (onMessageUpdated != null) {
      channel.onPostgresChanges(
        event: PostgresChangeEvent.update,
        schema: 'public',
        table: 'chat_messages',
        filter: PostgresChangeFilter(
          type: PostgresChangeFilterType.eq,
          column: 'conversation_id',
          value: conversationId,
        ),
        callback: (payload) {
          onMessageUpdated(Map<String, dynamic>.from(payload.newRecord));
        },
      );
    }
    return channel.subscribe();
  }

  /// Subscribe to conversation list updates (last_message changes).
  RealtimeChannel subscribeToConversations({
    required void Function() onUpdate,
  }) {
    final uid = currentUserId;
    return client
        .channel('chat_conversations_$uid')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'chat_conversations',
          callback: (payload) => onUpdate(),
        )
        .subscribe();
  }

  // ─── Discovery, Shortlist, and Blocking ──────────────────────────────────

  Future<List<Map<String, dynamic>>> discoverProfiles({
    String? profileCode,
    bool throwOnError = false,
  }) async {
    if (currentUserId == null) {
      if (throwOnError) throw StateError('Sign in to discover profiles.');
      return [];
    }
    try {
      final results = await Future.wait<dynamic>([
        Future<dynamic>.value(
          client.rpc(
            'discover_matrimony_profiles',
            params: profileCode == null
                ? null
                : {'code_filter': profileCode.trim()},
          ),
        ),
        fetchHiddenUserIds(throwOnError: throwOnError),
      ]);
      final response = results[0];
      final hiddenUserIds = results[1] as Set<String>;
      final profiles = List<Map<String, dynamic>>.from(response).where((
        profile,
      ) {
        return !hiddenUserIds.contains((profile['user_id'] ?? '').toString());
      }).toList();
      await Future.wait([
        _addDiscoverProfileDistricts(profiles),
        _addRevealedProfilePhotos(profiles),
      ]);
      await _resolveProfileImageUrls(profiles);
      return profiles;
    } catch (error) {
      if (throwOnError) rethrow;
      debugPrint('Could not discover profiles: $error');
      return [];
    }
  }

  Future<void> _addDiscoverProfileDistricts(
    List<Map<String, dynamic>> profiles,
  ) async {
    if (profiles.isEmpty) return;
    try {
      final rows = await client.rpc(
        'get_discover_profile_districts',
        params: {
          'target_user_ids': profiles
              .map((profile) => profile['user_id'])
              .whereType<String>()
              .toList(),
        },
      );
      final districts = {
        for (final row in List<Map<String, dynamic>>.from(rows))
          row['user_id']: row['district'] ?? '',
      };
      for (final profile in profiles) {
        profile['district'] = districts[profile['user_id']] ?? '';
      }
    } on PostgrestException catch (error) {
      debugPrint('Could not load profile districts: ${error.message}');
    }
  }

  Future<Set<String>> fetchSavedProfileIds({bool throwOnError = false}) async {
    final uid = currentUserId;
    if (uid == null) return {};
    try {
      final response = await client
          .from('saved_profiles')
          .select('saved_user_id')
          .eq('user_id', uid);
      return List<Map<String, dynamic>>.from(
        response,
      ).map((row) => row['saved_user_id'] as String).toSet();
    } catch (error) {
      if (throwOnError) rethrow;
      debugPrint('Could not load saved profiles: $error');
      return {};
    }
  }

  Future<bool> setProfileSaved(String profileId, {required bool saved}) async {
    final uid = currentUserId;
    if (uid == null) return false;
    try {
      if (saved) {
        await client.from('saved_profiles').upsert({
          'user_id': uid,
          'saved_user_id': profileId,
        });
      } else {
        await client
            .from('saved_profiles')
            .delete()
            .eq('user_id', uid)
            .eq('saved_user_id', profileId);
      }
      savedProfileChanges.value = (id: profileId, saved: saved);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> blockUser(String blockedUserId) async {
    final uid = currentUserId;
    if (uid == null) return false;
    try {
      await client.from('blocked_users').upsert({
        'user_id': uid,
        'blocked_user_id': blockedUserId,
      });
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> hideProfile(String hiddenUserId) async {
    final uid = currentUserId;
    if (uid == null) return false;
    try {
      await client.from('hidden_profiles').upsert({
        'user_id': uid,
        'hidden_user_id': hiddenUserId,
      });
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> revealProfile(String hiddenUserId) async {
    final uid = currentUserId;
    if (uid == null) return false;
    try {
      await client
          .from('hidden_profiles')
          .delete()
          .eq('user_id', uid)
          .eq('hidden_user_id', hiddenUserId);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<Set<String>> fetchHiddenUserIds({bool throwOnError = false}) async {
    final uid = currentUserId;
    if (uid == null) return {};
    try {
      final response = await client
          .from('hidden_profiles')
          .select('hidden_user_id')
          .eq('user_id', uid);
      return List<Map<String, dynamic>>.from(
        response,
      ).map((row) => row['hidden_user_id'] as String).toSet();
    } catch (error) {
      if (throwOnError) rethrow;
      debugPrint('Could not load hidden profiles: $error');
      return {};
    }
  }

  Future<List<Map<String, dynamic>>> fetchHiddenProfiles() async {
    try {
      final response = await client.rpc('get_my_hidden_profiles');
      final profiles = List<Map<String, dynamic>>.from(response);
      await _resolveProfileImageUrls(profiles);
      return profiles;
    } catch (_) {
      return [];
    }
  }

  Future<bool> unblockUser(String blockedUserId) async {
    final uid = currentUserId;
    if (uid == null) return false;
    try {
      await client
          .from('blocked_users')
          .delete()
          .eq('user_id', uid)
          .eq('blocked_user_id', blockedUserId);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<Set<String>> fetchBlockedUserIds() async {
    final uid = currentUserId;
    if (uid == null) return {};
    try {
      final response = await client
          .from('blocked_users')
          .select('blocked_user_id')
          .eq('user_id', uid);
      return List<Map<String, dynamic>>.from(
        response,
      ).map((row) => row['blocked_user_id'] as String).toSet();
    } catch (_) {
      return {};
    }
  }

  Future<List<Map<String, dynamic>>> fetchBlockedProfiles() async {
    try {
      final response = await client.rpc('get_my_blocked_profiles');
      return List<Map<String, dynamic>>.from(response).map((profile) {
        return {...profile, 'user_id': profile['blocked_user_id']};
      }).toList();
    } catch (_) {
      return [];
    }
  }

  Future<bool> requestGenderChange({
    required String currentGender,
    required String requestedGender,
  }) async {
    final uid = currentUserId;
    if (uid == null) return false;
    try {
      await client.from('gender_change_requests').insert({
        'user_id': uid,
        'current_gender': currentGender,
        'requested_gender': requestedGender,
      });
      return true;
    } catch (_) {
      return false;
    }
  }

  // ─── Interests Methods ────────────────────────────────────────────────────

  /// Whether the current user already has a pending/accepted interest to [receiverId].
  Future<bool> hasSentInterest(String receiverId) async {
    final uid = currentUserId;
    if (uid == null) return false;
    try {
      final existing = await client
          .from('interests')
          .select('status')
          .eq('sender_id', uid)
          .eq('receiver_id', receiverId)
          .maybeSingle();
      return existing != null;
    } catch (_) {
      return false;
    }
  }

  final RateLimiter _interestLimiter = RateLimiter(
    maxEvents: 15,
    window: const Duration(minutes: 10),
  );

  Future<bool> sendInterest(String receiverId, {String message = ''}) async {
    final uid = currentUserId;
    if (uid == null) return false;
    if (!_interestLimiter.allow()) {
      unawaited(reportSuspiciousActivity('interest_flood', receiverId));
      return false;
    }
    try {
      final existing = await client
          .from('interests')
          .select('id, status')
          .eq('sender_id', uid)
          .eq('receiver_id', receiverId)
          .maybeSingle();
      if (existing != null) {
        if (existing['status'] != 'declined') return true;
        await client
            .from('interests')
            .update({'status': 'pending', 'message': message})
            .eq('id', existing['id'] as String)
            .eq('sender_id', uid);
        return true;
      }
      await client.from('interests').insert({
        'sender_id': uid,
        'receiver_id': receiverId,
        'message': message,
        'status': 'pending',
      });
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> withdrawInterest(String receiverId) async {
    final uid = currentUserId;
    if (uid == null) return false;
    try {
      final deleted = await client
          .from('interests')
          .delete()
          .eq('sender_id', uid)
          .eq('receiver_id', receiverId)
          .eq('status', 'pending')
          .select('id');
      return deleted.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  Future<List<Map<String, dynamic>>> fetchReceivedInterests() async {
    final uid = currentUserId;
    if (uid == null) return [];
    try {
      final response = await client
          .from('interests')
          .select('*')
          .eq('receiver_id', uid)
          .order('created_at', ascending: false);
      final enriched = <Map<String, dynamic>>[];
      for (final interest in List<Map<String, dynamic>>.from(response)) {
        final senderId = interest['sender_id'] as String;
        enriched.add({
          ...interest,
          'profile': await fetchConnectedProfile(senderId),
          'other_user_id': senderId,
        });
      }
      return enriched;
    } catch (_) {
      return [];
    }
  }

  Future<List<Map<String, dynamic>>> fetchSentInterests({
    bool throwOnError = false,
  }) async {
    final uid = currentUserId;
    if (uid == null) return [];
    try {
      final response = await client
          .from('interests')
          .select('*')
          .eq('sender_id', uid)
          .order('created_at', ascending: false);
      final enriched = <Map<String, dynamic>>[];
      for (final interest in List<Map<String, dynamic>>.from(response)) {
        final receiverId = interest['receiver_id'] as String;
        enriched.add({
          ...interest,
          'profile': await fetchConnectedProfile(receiverId),
          'other_user_id': receiverId,
        });
      }

      return enriched;
    } catch (error) {
      if (throwOnError) rethrow;
      debugPrint('Could not fetch sent interests: $error');
      return [];
    }
  }

  Future<Set<String>> fetchSentInterestIds({bool throwOnError = false}) async {
    final uid = currentUserId;
    if (uid == null) return {};
    try {
      final response = await client
          .from('interests')
          .select('receiver_id')
          .eq('sender_id', uid);
      return List<Map<String, dynamic>>.from(
        response,
      ).map((row) => row['receiver_id'] as String).toSet();
    } catch (error) {
      if (throwOnError) rethrow;
      debugPrint('Could not fetch sent interest IDs: $error');
      return {};
    }
  }

  Future<bool> acceptInterest(String interestId) async {
    final uid = currentUserId;
    if (uid == null) return false;
    try {
      final updated = await client
          .from('interests')
          .update({'status': 'accepted'})
          .eq('id', interestId)
          .eq('receiver_id', uid)
          .select('id')
          .maybeSingle();
      return updated != null;
    } catch (_) {
      return false;
    }
  }

  Future<bool> declineInterest(String interestId) async {
    final uid = currentUserId;
    if (uid == null) return false;
    try {
      final updated = await client
          .from('interests')
          .update({'status': 'declined'})
          .eq('id', interestId)
          .eq('receiver_id', uid)
          .select('id')
          .maybeSingle();
      return updated != null;
    } catch (_) {
      return false;
    }
  }

  Future<List<Map<String, dynamic>>> fetchMatches({
    bool throwOnError = false,
  }) async {
    final uid = currentUserId;
    if (uid == null) return [];
    try {
      final response = await client
          .from('interests')
          .select('*')
          .eq('status', 'accepted')
          .or('sender_id.eq.$uid,receiver_id.eq.$uid');
      final unique = <String, Map<String, dynamic>>{};
      for (final interest in List<Map<String, dynamic>>.from(response)) {
        final otherUserId = interest['sender_id'] == uid
            ? interest['receiver_id'] as String
            : interest['sender_id'] as String;
        unique.putIfAbsent(otherUserId, () => interest);
      }
      return await Future.wait(
        unique.entries.map((entry) async {
          return <String, dynamic>{
            ...entry.value,
            'profile': await fetchConnectedProfile(entry.key),
            'other_user_id': entry.key,
          };
        }),
      );
    } catch (_) {
      if (throwOnError) rethrow;
      return [];
    }
  }

  RealtimeChannel subscribeToInterests({required void Function() onUpdate}) {
    final uid = currentUserId;
    return client
        .channel('interests_$uid')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'interests',
          callback: (payload) => onUpdate(),
        )
        .subscribe();
  }

  // ─── Report Methods ───────────────────────────────────────────────────────

  /// Submit a report against another user. Returns true on success.
  Future<bool> reportUser({
    required String reportedUserId,
    required String reason,
    String message = '',
  }) async {
    final uid = currentUserId;
    if (uid == null) return false;
    try {
      await client.from('user_reports').insert({
        'reporter_id': uid,
        'reported_user_id': reportedUserId,
        'reason': reason,
        'message': message,
      });
      return true;
    } on PostgrestException {
      return false;
    } catch (_) {
      return false;
    }
  }

  String profilePhotoObjectPath(String value) => _profilePhotoObjectPath(value);

  Future<void> reportProfilePhoto({
    required String reportedUserId,
    required String photoPath,
    String message = '',
  }) async {
    await client.rpc(
      'report_profile_photo',
      params: {
        'target_user_id': reportedUserId,
        'photo_path': photoPath,
        'report_message': message,
      },
    );
  }

  // ─── Premium Purchases Methods ────────────────────────────────────────────

  /// Fetch all premium purchases for the current user.
  Future<List<Map<String, dynamic>>> fetchPurchases() async {
    final uid = currentUserId;
    if (uid == null) return [];
    try {
      final response = await client
          .from('premium_purchases')
          .select('*')
          .eq('user_id', uid)
          .order('purchased_at', ascending: false);
      return List<Map<String, dynamic>>.from(response);
    } on PostgrestException {
      return [];
    } catch (_) {
      return [];
    }
  }

  /// Fetch the active premium purchase for the current user.
  Future<Map<String, dynamic>?> fetchActivePurchase() async {
    final uid = currentUserId;
    if (uid == null) return null;
    try {
      final response = await client
          .from('premium_purchases')
          .select('*')
          .eq('user_id', uid)
          .eq('is_active', true)
          .order('purchased_at', ascending: false)
          .limit(1)
          .maybeSingle();
      return response;
    } on PostgrestException {
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Record a new premium purchase. Returns true on success.
  Future<bool> recordPurchase({
    required int amountInr,
    String purchaseType = 'full_access',
    String paymentReference = '',
  }) async {
    final uid = currentUserId;
    if (uid == null) return false;
    try {
      final now = DateTime.now().toUtc();
      final validUntil = DateTime.utc(
        now.year + 5,
        now.month,
        now.day,
        now.hour,
        now.minute,
        now.second,
        now.millisecond,
        now.microsecond,
      );
      final invoiceNumber =
          'INV-${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}-${now.millisecondsSinceEpoch.toString().substring(7)}';
      await client.from('premium_purchases').insert({
        'user_id': uid,
        'purchase_type': purchaseType,
        'amount_inr': amountInr,
        'payment_reference': paymentReference,
        'purchased_at': now.toIso8601String(),
        'valid_until': validUntil.toIso8601String(),
        'is_active': true,
        'invoice_number': invoiceNumber,
      });
      return true;
    } on PostgrestException {
      return false;
    } catch (_) {
      return false;
    }
  }

  // ─── Notifications Methods ────────────────────────────────────────────────

  Future<List<Map<String, dynamic>>> fetchLiveActivity({int limit = 60}) async {
    if (currentUserId == null) return [];
    final response = await client
        .from('live_activity_events')
        .select('id, event_type, created_at')
        .order('created_at', ascending: false)
        .limit(limit);
    return List<Map<String, dynamic>>.from(response);
  }

  RealtimeChannel subscribeToLiveActivity({required void Function() onUpdate}) {
    return client
        .channel('live_activity_events')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'live_activity_events',
          callback: (_) => onUpdate(),
        )
        .subscribe();
  }

  static bool _isPremiumNotification(Map<String, dynamic> row) {
    final text =
        '${row['type']} ${row['title']} ${row['body']} ${row['message']}'
            .toLowerCase();
    return text.contains('premium') || text.contains('referral_reminder');
  }

  Future<({String email, bool verified})> emailVerificationStatus() async {
    final result = await client.rpc('email_verification_status');
    if (result is! Map ||
        result['email'] is! String ||
        result['verified'] is! bool) {
      throw StateError('Unable to load email verification status.');
    }
    return (
      email: result['email'] as String,
      verified: result['verified'] as bool,
    );
  }

  Future<void> ensureEmailVerificationReminder() async {
    if (currentUserId == null) return;
    await client.rpc('ensure_email_verification_reminder');
  }

  Future<bool> snoozeEmailVerificationReminder() async {
    return await client.rpc('snooze_email_verification_reminder') == true;
  }

  Future<bool> emailVerificationAction(
    String action, {
    String? code,
    String? email,
  }) async {
    final response = await client.functions.invoke(
      'verify-email',
      body: {
        'action': action,
        if (code != null) 'code': code,
        if (email != null) 'email': email,
      },
    );
    final data = response.data;
    if (data is! Map || (data['sent'] != true && data['verified'] != true)) {
      throw StateError('Email verification returned an unexpected response.');
    }
    return data['verified'] == true;
  }

  Future<String?> sendSignupEmailVerificationCode(String email) =>
      _signupEmailVerificationAction('send', email: email);

  Future<String?> verifySignupEmailCode(String email, String code) =>
      _signupEmailVerificationAction('verify', email: email, code: code);

  Future<String?> _signupEmailVerificationAction(
    String action, {
    required String email,
    String? code,
  }) async {
    try {
      final response = await client.functions.invoke(
        'signup-email-verification',
        body: {
          'action': action,
          'email': email,
          if (code != null) 'code': code,
        },
      );
      final data = response.data;
      final expectedResult = action == 'send' ? 'sent' : 'verified';
      if (response.status >= 200 &&
          response.status < 300 &&
          data is Map &&
          data[expectedResult] == true) {
        return null;
      }
      if (data is Map && data['error'] is String) {
        return data['error'] as String;
      }
      return 'Email verification is unavailable. Please try again.';
    } on FunctionException catch (error) {
      final details = error.details;
      if (details is Map && details['error'] is String) {
        return details['error'] as String;
      }
      return 'Email verification is unavailable. Please try again.';
    } catch (error) {
      debugPrint('Signup email verification failed: $error');
      return 'Email verification is unavailable. Please try again.';
    }
  }

  /// Fetch notifications for the current user.
  Future<List<Map<String, dynamic>>> fetchNotifications({
    int limit = 50,
  }) async {
    final uid = currentUserId;
    if (uid == null) return [];
    final response = await client.rpc(
      'get_my_display_notifications',
      params: {'notification_limit': limit},
    );
    return List<Map<String, dynamic>>.from(
      response,
    ).where((row) => !_isPremiumNotification(row)).toList();
  }

  /// Count unread notifications for the current user.
  Future<int> fetchUnreadNotificationCount() async {
    final uid = currentUserId;
    if (uid == null) return 0;
    try {
      final response = await client
          .from('notifications')
          .select('type, title, body')
          .eq('user_id', uid)
          .eq('is_read', false);
      return List<Map<String, dynamic>>.from(
        response,
      ).where((row) => !_isPremiumNotification(row)).length;
    } on PostgrestException {
      return 0;
    } catch (_) {
      return 0;
    }
  }

  Future<void> savePushNotificationToken({
    required String token,
    required String platform,
  }) async {
    final uid = currentUserId;
    if (uid == null) throw StateError('A signed-in user is required.');
    await client.from('push_notification_tokens').upsert({
      'user_id': uid,
      'token': token,
      'platform': platform,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }, onConflict: 'user_id,token');
  }

  Future<void> removePushNotificationTokens() async {
    final uid = currentUserId;
    if (uid == null) return;
    await client.from('push_notification_tokens').delete().eq('user_id', uid);
  }

  Future<void> removePushNotificationToken(String token) async {
    final uid = currentUserId;
    if (uid == null) throw StateError('A signed-in user is required.');
    await client
        .from('push_notification_tokens')
        .delete()
        .eq('user_id', uid)
        .eq('token', token);
  }

  Future<bool> markNotificationRead(String notificationId) async {
    final uid = currentUserId;
    if (uid == null) return false;
    try {
      await client
          .from('notifications')
          .update({'is_read': true})
          .eq('id', notificationId)
          .eq('user_id', uid);
      return true;
    } on PostgrestException {
      return false;
    }
  }

  Future<void> deleteAllNotifications() async {
    final uid = currentUserId;
    if (uid == null) throw StateError('A signed-in user is required.');
    await client.from('notifications').delete().eq('user_id', uid);
  }

  /// Mark all notifications as read.
  Future<void> markAllNotificationsRead() async {
    final uid = currentUserId;
    if (uid == null) return;
    try {
      await client
          .from('notifications')
          .update({'is_read': true})
          .eq('user_id', uid)
          .eq('is_read', false);
    } catch (_) {}
  }

  /// Subscribe to new notifications for the current user.
  RealtimeChannel subscribeToNotifications({
    required void Function(Map<String, dynamic>) onNew,
  }) {
    final uid = currentUserId;
    return client
        .channel('notifications_$uid')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'notifications',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'user_id',
            value: uid ?? '',
          ),
          callback: (payload) {
            onNew(Map<String, dynamic>.from(payload.newRecord));
          },
        )
        .subscribe();
  }

  // ─── Referral Methods ─────────────────────────────────────────────────────

  /// Fetches everyone the current user has referred, enriched with the
  /// referred person's profile (name + email) and premium status.
  Future<List<Map<String, dynamic>>> fetchMyReferrals() async {
    final uid = currentUserId;
    if (uid == null) return [];
    try {
      final response = await client
          .from('referrals')
          .select('*')
          .eq('referrer_id', uid)
          .order('created_at', ascending: false);
      final enriched = <Map<String, dynamic>>[];
      for (final referral in List<Map<String, dynamic>>.from(response)) {
        final referredUserId = referral['referred_user_id'] as String;
        final profile = await client
            .from('matrimony_profiles')
            .select('first_name, last_name, email, is_paid, image_url')
            .eq('user_id', referredUserId)
            .maybeSingle();
        enriched.add({...referral, 'profile': profile});
      }
      return enriched;
    } catch (_) {
      return [];
    }
  }

  /// Sends the "Grab the Offer" reminder notification to a referred friend
  /// who hasn't gone premium yet. Returns true on success.
  Future<bool> sendReferralReminder(String referralId) async {
    try {
      final result = await client.rpc(
        'send_referral_reminder',
        params: {'p_referral_id': referralId},
      );
      return result == true;
    } catch (_) {
      return false;
    }
  }

  /// Claims the 5-year free premium referral offer for the current user.
  Future<bool> claimReferralOffer(String referralId) async {
    try {
      final result = await client.rpc(
        'claim_referral_offer',
        params: {'p_referral_id': referralId},
      );
      return result == true;
    } catch (_) {
      return false;
    }
  }

  /// Submits a payout request for the current user's referral credits.
  Future<bool> requestPayout({
    required int amountInr,
    required String payoutMethod,
    required String payoutDestination,
  }) async {
    final uid = currentUserId;
    if (uid == null) return false;
    try {
      await client.from('payout_requests').insert({
        'user_id': uid,
        'amount_inr': amountInr,
        'payout_method': payoutMethod,
        'payout_destination': payoutDestination,
      });
      return true;
    } catch (_) {
      return false;
    }
  }
}
