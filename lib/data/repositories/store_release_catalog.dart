import 'dart:convert';
import 'package:flutter/services.dart';
import '../models/cartoon_model.dart';
import '../models/content_source.dart';
import '../models/open_media_credit.dart';

const releaseManifestAsset = 'asset/catalog/store_release.json';

/// No fallback to legacy content. Malformed manifest fails the entire intake.
Future<List<CartoonModel>> loadReleaseCatalog() async =>
    parseReleaseCatalog(await rootBundle.loadString(releaseManifestAsset));

List<CartoonModel> parseReleaseCatalog(String raw) {
  Never invalid(String reason) =>
      throw FormatException('Release catalog: $reason');
  Map<String, dynamic> object(dynamic value) =>
      value is Map<String, dynamic> ? value : invalid('expected object');
  List<dynamic> list(dynamic value) =>
      value is List ? value : invalid('expected list');
  String field(Map<String, dynamic> map, String key) {
    final value = map[key];
    if (value is! String || value.trim().isEmpty || value != value.trim()) {
      invalid('missing $key');
    }
    return value;
  }

  String id(dynamic value) =>
      value is String && RegExp(r'^[a-z][a-z0-9_-]{2,79}$').hasMatch(value)
          ? value
          : invalid('invalid id');
  final root = object(jsonDecode(raw));
  if (root['schemaVersion'] != 1) invalid('unknown schema');
  final free = list(root['freeIds']).map(id).toList();
  if (free.toSet().length != free.length) invalid('duplicate free id');
  final ids = <String>{}, episodeIds = <String>{}, media = <String>{};
  final result = <CartoonModel>[];
  for (final item in list(root['titles'])) {
    final row = object(item);
    final titleId = id(row['id']);
    if (!ids.add(titleId)) invalid('duplicate title id');
    final episodes = <EpisodeModel>[];
    for (final value in list(row['episodes'])) {
      final ep = object(value);
      final epId = id(ep['id']);
      if (!episodeIds.add(epId)) invalid('duplicate episode id');
      final duration = ep['durationSeconds'];
      if (duration is! int || duration < 30 || duration > 14400) {
        invalid('invalid duration');
      }
      final license = ContentLicense.values.firstWhere(
          (l) => l.id == ep['license'],
          orElse: () => ContentLicense.unknown);
      final credit = OpenMediaCredit(
          creator: field(ep, 'creator'),
          sourceUrl: field(ep, 'sourceUrl'),
          license: license,
          licenseUrl: field(ep, 'licenseUrl'),
          rightsEvidenceUrl: field(ep, 'rightsEvidenceUrl'),
          changes: field(ep, 'changes'),
          reviewedOn: field(ep, 'reviewedOn'),
          editorialReview: field(ep, 'editorialReview'),
          rightsReview: field(ep, 'rightsReview'));
      final episode = EpisodeModel(
          id: epId,
          title: field(ep, 'title'),
          durationSeconds: duration,
          videoUrl: field(ep, 'videoUrl'),
          source: ContentSource.creativeCommons,
          license: license,
          verification: VerificationStatus.verified,
          openCredit: credit,
          sortOrder: episodes.length);
      final uri = episode.approvedDirectUri;
      if (uri == null || !media.add(uri.toString())) {
        invalid('unapproved or duplicate media: $epId');
      }
      episodes.add(episode);
    }
    if (episodes.isEmpty) invalid('empty title');
    result.add(CartoonModel(
        id: titleId,
        title: field(row, 'title'),
        originalTitle: field(row, 'originalTitle'),
        description: field(row, 'description'),
        category: field(row, 'category'),
        ageRange: field(row, 'ageRange'),
        duration: (episodes.first.durationSeconds / 60).ceil(),
        rating: 0,
        artworkEmoji: '🎬',
        artworkColorValue: 0xFF276BB7,
        episodes: List.unmodifiable(episodes),
        source: ContentSource.creativeCommons,
        verification: VerificationStatus.verified,
        isFeatured: result.length < 3,
        isNew: true,
        license: episodes.first.license,
        releaseFree: free.contains(titleId)));
  }
  if (!ids.containsAll(free)) invalid('unknown free id');
  if (result.isNotEmpty &&
      (result.length < 5 || free.length != (result.length / 5).round())) {
    invalid(
        'need at least five reviewed titles and approximately 20% explicit free titles');
  }
  return List.unmodifiable(result);
}
