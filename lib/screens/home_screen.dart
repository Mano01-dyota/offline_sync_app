import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/article.dart';
import '../providers/app_providers.dart';
import '../services/firebase_backend.dart';
import '../services/sync_service.dart';
import 'article_detail_screen.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final articlesAsync = ref.watch(articlesProvider);
    final queueSize = ref.watch(pendingQueueSizeProvider);
    final syncStats = ref.watch(syncStatsProvider);
    final isOnline = ref.watch(connectivityProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Offline Sync Demo'),
        actions: [
          isOnline.when(
            data: (online) => Chip(
              label: Text(online ? 'Online' : 'Offline'),
              backgroundColor: online ? Colors.green.shade100 : Colors.orange.shade100,
            ),
            loading: () => const SizedBox.shrink(),
            error: (_, __) => const SizedBox.shrink(),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          // Observability panel
          Container(
            color: Colors.grey.shade200,
            padding: const EdgeInsets.all(8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Observability',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                queueSize.when(
                  data: (size) => Text('Pending queue: $size'),
                  loading: () => const Text('Pending queue: ...'),
                  error: (_, __) => const Text('Pending queue: -'),
                ),
                syncStats.when(
                  data: (stats) => Text(stats, style: const TextStyle(fontSize: 12)),
                  loading: () => const SizedBox.shrink(),
                  error: (_, __) => const SizedBox.shrink(),
                ),
                if (FirebaseBackend.isMockMode)
                  TextButton.icon(
                    icon: const Icon(Icons.bug_report, size: 16),
                    label: Text(
                      FirebaseBackend.simulateTransientFailure
                          ? 'Retry test: ON (next sync will fail once)'
                          : 'Enable retry test (simulate 1 failure)',
                    ),
                    onPressed: () {
                      FirebaseBackend.simulateTransientFailure =
                          !FirebaseBackend.simulateTransientFailure;
                      if (FirebaseBackend.simulateTransientFailure) {
                        FirebaseBackend.resetMockFailureCounter();
                      }
                      ref.invalidate(syncStatsProvider);
                    },
                  ),
              ],
            ),
          ),
          Expanded(
            child: articlesAsync.when(
              data: (articles) {
                if (articles.isEmpty) {
                  return const Center(child: Text('No articles. Pull to refresh.'));
                }
                return RefreshIndicator(
                  onRefresh: () async {
                    await SyncService.forceRefreshArticles();
                    ref.invalidate(articlesProvider);
                  },
                  child: ListView.builder(
                    itemCount: articles.length,
                    itemBuilder: (context, i) {
                      final a = articles[i];
                      return _ArticleTile(article: a);
                    },
                  ),
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, st) => Center(child: Text('Error: $e')),
            ),
          ),
        ],
      ),
    );
  }
}

class _ArticleTile extends ConsumerWidget {
  final Article article;

  const _ArticleTile({required this.article});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ListTile(
      title: Text(article.title),
      subtitle: Text(article.content),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            icon: Icon(
              article.isLiked ? Icons.favorite : Icons.favorite_border,
              color: article.isLiked ? Colors.red : null,
            ),
            onPressed: () {
              if (article.isLiked) {
                SyncService.unlikeArticle(article.id);
              } else {
                SyncService.likeArticle(article.id);
              }
              ref.invalidate(articlesProvider);
            },
          ),
          IconButton(
            icon: Icon(
              article.isSaved ? Icons.bookmark : Icons.bookmark_border,
              color: article.isSaved ? Colors.blue : null,
            ),
            onPressed: () {
              if (article.isSaved) {
                SyncService.unsaveArticle(article.id);
              } else {
                SyncService.saveArticle(article.id);
              }
              ref.invalidate(articlesProvider);
            },
          ),
          IconButton(
            icon: const Icon(Icons.note_add),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ArticleDetailScreen(article: article),
                ),
              ).then((_) => ref.invalidate(articlesProvider));
            },
          ),
        ],
      ),
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ArticleDetailScreen(article: article),
          ),
        ).then((_) => ref.invalidate(articlesProvider));
      },
    );
  }
}
