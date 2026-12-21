import 'content_source.dart';

/// The release manifest is bundled, never supplied by a user or remote API.
/// Exact host matching avoids accepting arbitrary or look-alike media origins.
const directMediaHosts = {'download.blender.org', 'upload.wikimedia.org'};
const provenanceHosts = {
  'download.blender.org',
  'studio.blender.org',
  'peach.blender.org',
  'www.blender.org',
  'blender.org',
  'commons.wikimedia.org',
  'upload.wikimedia.org',
  'creativecommons.org',
  'www.creativecommons.org',
  'fsfe.org',
  'www.fsfe.org',
  'morevnaproject.org',
  'www.morevnaproject.org',
};

Uri? _safeHttps(String value, Set<String> hosts) {
  final uri = Uri.tryParse(value);
  if (uri == null ||
      value != value.trim() ||
      uri.scheme != 'https' ||
      !hosts.contains(uri.host) ||
      uri.userInfo.isNotEmpty ||
      uri.hasPort ||
      uri.hasQuery ||
      uri.hasFragment ||
      uri.path.isEmpty ||
      value.contains('\\') ||
      RegExp(r'%2f|%5c|%2e|%00', caseSensitive: false).hasMatch(value) ||
      uri.pathSegments.any((s) => s == '.' || s == '..')) return null;
  return uri;
}

Uri? directMediaUri(String value) {
  final uri = _safeHttps(value, directMediaHosts);
  return uri != null &&
          RegExp(r'\.(mp4|webm)$', caseSensitive: false).hasMatch(uri.path)
      ? uri
      : null;
}

class OpenMediaCredit {
  const OpenMediaCredit(
      {required this.creator,
      required this.sourceUrl,
      required this.license,
      required this.licenseUrl,
      required this.rightsEvidenceUrl,
      required this.changes,
      required this.reviewedOn,
      required this.editorialReview,
      required this.rightsReview});
  final String creator,
      sourceUrl,
      licenseUrl,
      rightsEvidenceUrl,
      changes,
      reviewedOn,
      editorialReview,
      rightsReview;
  final ContentLicense license;

  bool get approved {
    final reviewDate = DateTime.tryParse(reviewedOn);
    if (creator.trim().isEmpty ||
        changes != 'none' ||
        editorialReview != 'approved' ||
        rightsReview != 'approved' ||
        !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(reviewedOn) ||
        reviewDate == null ||
        reviewDate.toIso8601String().substring(0, 10) != reviewedOn ||
        reviewDate.isAfter(DateTime.now()) ||
        _safeHttps(sourceUrl, provenanceHosts) == null ||
        _safeHttps(rightsEvidenceUrl, provenanceHosts) == null) return false;
    final licenseUri = _safeHttps(licenseUrl, {'creativecommons.org'});
    if (licenseUri == null) return false;
    switch (license) {
      case ContentLicense.ccBy:
        return RegExp(r'^/licenses/by/(2\.0|2\.5|3\.0|4\.0)/?$')
            .hasMatch(licenseUri.path);
      case ContentLicense.ccBySa:
        return RegExp(r'^/licenses/by-sa/(2\.0|2\.5|3\.0|4\.0)/?$')
            .hasMatch(licenseUri.path);
      case ContentLicense.cc0:
        return RegExp(r'^/publicdomain/zero/1\.0/?$').hasMatch(licenseUri.path);
      case ContentLicense.publicDomain:
        return RegExp(r'^/publicdomain/mark/1\.0/?$').hasMatch(licenseUri.path);
      default:
        return false;
    }
  }
}
