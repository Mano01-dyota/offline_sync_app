import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/article.dart';
import '../models/note.dart';
import '../providers/app_providers.dart';
import '../services/local_storage.dart';
import '../services/sync_service.dart';

class ArticleDetailScreen extends ConsumerStatefulWidget {
  final Article article;

  const ArticleDetailScreen({super.key, required this.article});

  @override
  ConsumerState<ArticleDetailScreen> createState() => _ArticleDetailScreenState();
}

class _ArticleDetailScreenState extends ConsumerState<ArticleDetailScreen> {
  final _noteController = TextEditingController();

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final article = LocalStorage.getArticle(widget.article.id) ?? widget.article;
    final notes = ref.watch(notesProvider).where((n) => n.articleId == article.id).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(article.title),
        actions: [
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
              setState(() {});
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
              setState(() {});
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(article.content),
            const SizedBox(height: 24),
            const Text('Notes', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            ...notes.map((n) => ListTile(
              title: Text(n.content),
              subtitle: Text(n.createdAt.toString()),
            )),
            const SizedBox(height: 16),
            TextField(
              controller: _noteController,
              decoration: const InputDecoration(
                labelText: 'Add note',
                border: OutlineInputBorder(),
              ),
              maxLines: 2,
            ),
            const SizedBox(height: 8),
            ElevatedButton(
              onPressed: () {
                final content = _noteController.text.trim();
                if (content.isEmpty) return;
                SyncService.addNote(article.id, content);
                _noteController.clear();
                ref.invalidate(articlesProvider);
                ref.invalidate(notesProvider);
                setState(() {});
              },
              child: const Text('Add Note'),
            ),
          ],
        ),
      ),
    );
  }
}
