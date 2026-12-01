import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:share_plus/share_plus.dart';
import '../../../core/guest_profile_link.dart';
import '../browse_profiles_screen.dart';
import '../../../core/profile_date_utils.dart';
import '../../../services/app_localizations.dart';
import '../../../widgets/report_user_bottom_sheet.dart';
import '../../../widgets/profile_action_helpers.dart';
import '../../../widgets/copy_profile_code.dart';
import 'package:adithyamatrimony/theme/app_colors.dart';

class ProfileCardWidget extends StatelessWidget {
  final MatrimonyProfile profile;
  final Widget matchCheckAction;
  final bool hasInterest;
  final bool isSaved;
  final VoidCallback onInterest;
  final VoidCallback onTap;
  final VoidCallback onSave;
  final VoidCallback onBlock;
  final VoidCallback onHide;
  final VoidCallback? onChat;

  const ProfileCardWidget({
    super.key,
    required this.profile,
    required this.matchCheckAction,
    required this.hasInterest,
    required this.isSaved,
    required this.onInterest,
    required this.onTap,
    required this.onSave,
    required this.onBlock,
    required this.onHide,
    this.onChat,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.line10, width: 1),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              LayoutBuilder(
                builder: (context, constraints) => SizedBox(
                  height: (constraints.maxWidth / 1.1).clamp(0.0, 360.0),
                  child: _buildPhotoSection(context),
                ),
              ),
              _buildInfoSection(context),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPhotoSection(BuildContext context) {
    final loc = AppLocalizations();
    return Stack(
      fit: StackFit.expand,
      children: [
        CachedNetworkImage(
          imageUrl: profile.imageUrl,
          fit: BoxFit.cover,
          memCacheWidth: 600,
          fadeInDuration: const Duration(milliseconds: 150),
          placeholder: (_, __) => Container(color: AppColors.surfaceHigh),
          errorWidget: (_, __, ___) => Container(
            color: AppColors.surfaceHigh,
            child: Icon(
              Icons.person_rounded,
              size: 48,
              color: AppColors.muted2,
            ),
          ),
        ),
        Positioned(
          top: 8,
          left: 8,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  if (profile.isNew)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF7C3AED),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        loc.get('new_label').toUpperCase(),
                        style: const TextStyle(
                          fontFamily: 'Plus Jakarta Sans',
                          fontSize: 9,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        Positioned(left: 8, bottom: 8, child: matchCheckAction),
        Positioned(
          top: 6,
          right: 6,
          child: DecoratedBox(
            decoration: const BoxDecoration(
              color: Colors.black45,
              shape: BoxShape.circle,
            ),
            child: SizedBox(
              width: 30,
              height: 30,
              child: PopupMenuButton<String>(
                tooltip: 'Profile actions',
                color: AppColors.surface,
                padding: EdgeInsets.zero,
                icon: const Icon(
                  Icons.more_vert_rounded,
                  color: Colors.white,
                  size: 18,
                ),
                onSelected: (action) {
                  if (action == 'save') {
                    onSave();
                  } else if (action == 'block') {
                    onBlock();
                  } else if (action == 'hide') {
                    onHide();
                  } else if (action == 'report') {
                    ReportUserBottomSheet.show(
                      context,
                      reportedUserId: profile.id,
                      reportedUserName: profile.displayName,
                    );
                  } else if (action == 'share') {
                    if (normalizeGuestProfileCode(profile.profileCode) ==
                        null) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'This profile does not have a valid shareable code.',
                          ),
                        ),
                      );
                      return;
                    }
                    SharePlus.instance.share(
                      ShareParams(text: profile.shareText),
                    );
                  } else if (action == 'reveal_photos') {
                    showPhotoRevealDialog(context, profile.id);
                  }
                },
                itemBuilder: (_) => [
                  PopupMenuItem(
                    value: 'save',
                    child: Text(isSaved ? 'Remove from saved' : 'Save profile'),
                  ),
                  const PopupMenuItem(
                    value: 'reveal_photos',
                    child: Text('Reveal my photos'),
                  ),
                  const PopupMenuItem(
                    value: 'share',
                    child: Text('Share profile'),
                  ),
                  const PopupMenuItem(
                    value: 'hide',
                    child: Text('Hide profile'),
                  ),
                  const PopupMenuItem(
                    value: 'block',
                    child: Text('Block profile'),
                  ),
                  const PopupMenuItem(
                    value: 'report',
                    child: Text('Report profile'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildInfoSection(BuildContext context) {
    final loc = AppLocalizations();
    final height = formatHeightFeet(profile.heightCm);
    final name = profile.displayName.trim() == profile.profileCode.trim()
        ? ''
        : profile.displayName.trim();
    final nameAndAge = [
      if (name.isNotEmpty) name,
      if (profile.age > 0) '${profile.age} years',
    ].join(', ');
    final place = profile.place.trim().isNotEmpty
        ? profile.place
        : profile.currentCity;
    final messageColor = AppColors.isLight
        ? const Color(0xFF8A3B12)
        : const Color(0xFFE8A87C);
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (profile.profileCode.trim().isNotEmpty) ...[
            CopyProfileCode(
              code: profile.profileCode,
              label: 'Profile ID: ${profile.profileCode.trim()}',
              style: TextStyle(
                fontFamily: 'Plus Jakarta Sans',
                fontSize: 12,
                color: AppColors.muted,
              ),
            ),
            const SizedBox(height: 4),
          ],
          if (nameAndAge.isNotEmpty) ...[
            Row(
              children: [
                Flexible(
                  child: Text(
                    nameAndAge,
                    style: TextStyle(
                      fontFamily: 'Plus Jakarta Sans',
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppColors.text,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (profile.isVerified && name.isNotEmpty) ...[
                  const SizedBox(width: 6),
                  const Tooltip(
                    message: 'Photo accepted',
                    child: Icon(
                      Icons.verified_rounded,
                      size: 16,
                      color: Color(0xFF4ADE80),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 4),
          ],
          for (final detail in [height, profile.education, profile.job, place])
            if (detail.trim().isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: Text(
                  detail,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Plus Jakarta Sans',
                    fontSize: 13,
                    color: AppColors.muted,
                  ),
                ),
              ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                flex: 3,
                child: SizedBox(
                  height: 38,
                  child: ElevatedButton(
                    onPressed: () async {
                      if (!hasInterest &&
                          !await saveProfileForAction(context, profile.id)) {
                        return;
                      }
                      if (context.mounted) onInterest();
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: hasInterest
                          ? const Color(0xFF2E7D32)
                          : const Color(0xFFC8556A),
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: const Color(0xFF2E7D32),
                      disabledForegroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (hasInterest) ...[
                            const Icon(Icons.check_rounded, size: 15),
                            const SizedBox(width: 3),
                          ],
                          Text(
                            hasInterest
                                ? loc.get('interest_sent')
                                : loc.get('send_interest'),
                            maxLines: 1,
                            softWrap: false,
                            style: const TextStyle(
                              fontFamily: 'Plus Jakarta Sans',
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                flex: 2,
                child: SizedBox(
                  height: 38,
                  child: OutlinedButton(
                    onPressed: onChat == null
                        ? null
                        : () async {
                            if (!await saveProfileForAction(
                              context,
                              profile.id,
                            )) {
                              return;
                            }
                            if (context.mounted) onChat!();
                          },
                    style: OutlinedButton.styleFrom(
                      backgroundColor: AppColors.surfaceHigh,
                      foregroundColor: messageColor,
                      side: BorderSide(color: messageColor, width: 1),
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        'Message',
                        maxLines: 1,
                        softWrap: false,
                        style: TextStyle(
                          fontFamily: 'Plus Jakarta Sans',
                          fontSize: 11.25,
                          fontWeight: FontWeight.w700,
                          color: messageColor,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
