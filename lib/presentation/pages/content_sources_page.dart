import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers/cartoons_provider.dart';

/// Documentary attribution in the family/about area. The source address
/// identifies the original video page, not a declaration of reuse rights.
class ContentSourcesPage extends ConsumerWidget {
  const ContentSourcesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catalog = ref.watch(cartoonsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('منابع ویدیوها')),
      body: SafeArea(
        child: catalog.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, __) =>
              const Center(child: Text('نمایش فهرست منابع ممکن نشد.')),
          data: (titles) {
            final sources = [
              for (final title in titles)
                for (final episode in title.activeEpisodes)
                  if (episode.hasValidAparatHash)
                    (title: title.title, episode: episode),
            ];
            return ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: sources.length + 1,
              itemBuilder: (context, index) {
                if (index == 0) {
                  return const Padding(
                    padding: EdgeInsets.only(bottom: 12),
                    child: Text(
                      'ویدیوها از صفحهٔ اصلی در آپارات پخش می‌شوند. '
                      'نام بارگذار و لینک صفحهٔ هر قسمت در پایین آمده است. '
                      'حقوق هر اثر متعلق به صاحبان آن است؛ نام بارگذار '
                      'لزوماً نام صاحب اثر یا نشانهٔ مجوز استفاده نیست.',
                    ),
                  );
                }
                final row = sources[index - 1];
                final episode = row.episode;
                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(row.title,
                            style: Theme.of(context).textTheme.titleMedium),
                        if (row.title != episode.title) Text(episode.title),
                        if (episode.sourcePublisher != null)
                          Text('بارگذار: ${episode.sourcePublisher}'),
                        SelectableText(episode.videoUrl,
                            textDirection: TextDirection.ltr),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
