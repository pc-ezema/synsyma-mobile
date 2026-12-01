import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

import '../../core/network/api_client.dart';
import '../../core/network/api_error.dart';

/// A social media or other link set in the admin dashboard (Support contacts > Social media and links).
class SocialLink {
  const SocialLink({required this.id, required this.type, required this.url, this.label});

  final String id;
  final String type; // facebook | instagram | x | tiktok | linkedin | youtube | telegram | other
  final String url;
  final String? label;

  static const _order = ['facebook', 'instagram', 'x', 'tiktok', 'linkedin', 'youtube', 'telegram', 'other'];

  static const _names = {
    'facebook': 'Facebook',
    'instagram': 'Instagram',
    'x': 'X (Twitter)',
    'tiktok': 'TikTok',
    'linkedin': 'LinkedIn',
    'youtube': 'YouTube',
    'telegram': 'Telegram',
  };

  /// "Instagram", or the admin's own name for an "other" link.
  String get platform => _names[type] ?? (label?.isNotEmpty == true ? label! : 'Link');

  /// The name the admin gave it, falling back to the platform.
  String get title => label?.isNotEmpty == true ? label! : platform;

  /// A Font Awesome icon. Draw it with FaIcon(...), not Icon(...) (font_awesome_flutter 11+).
  FaIconData get icon => switch (type) {
        'facebook' => FontAwesomeIcons.facebookF,
        'instagram' => FontAwesomeIcons.instagram,
        'x' => FontAwesomeIcons.xTwitter,
        'tiktok' => FontAwesomeIcons.tiktok,
        'linkedin' => FontAwesomeIcons.linkedinIn,
        'youtube' => FontAwesomeIcons.youtube,
        'telegram' => FontAwesomeIcons.telegram,
        _ => FontAwesomeIcons.globe,
      };

  factory SocialLink.fromJson(Map<String, dynamic> j) => SocialLink(
        id: j['id'] as String,
        type: (j['type'] as String?) ?? 'other',
        url: j['url'] as String,
        label: j['label'] as String?,
      );

  static int compare(SocialLink a, SocialLink b) => _order.indexOf(a.type).compareTo(_order.indexOf(b.type));
}

/// Active social links. If this fails the Help screen simply does not show the "Follow us" card.
final socialLinksProvider = FutureProvider.autoDispose<List<SocialLink>>((ref) async {
  final Dio dio = ref.watch(dioProvider);
  try {
    final res = await dio.get<dynamic>('/users/support/social');
    final json = res.data;
    final list = json is Map && json['data'] is List ? json['data'] as List : const [];
    final links = list
        .map((e) => SocialLink.fromJson(Map<String, dynamic>.from(e as Map)))
        .where((l) => l.url.startsWith('https://'))
        .toList()
      ..sort(SocialLink.compare);
    return links;
  } on DioException catch (e) {
    throw ApiError.from(e);
  }
});