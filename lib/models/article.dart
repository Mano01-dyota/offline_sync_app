/// Article model - represents a content item that can be liked/saved
class Article {
  final String id;
  final String title;
  final String content;
  final bool isLiked;
  final bool isSaved;
  final DateTime? cachedAt;

  const Article({
    required this.id,
    required this.title,
    required this.content,
    this.isLiked = false,
    this.isSaved = false,
    this.cachedAt,
  });

  factory Article.fromJson(Map<String, dynamic> json) {
    return Article(
      id: json['id'] as String,
      title: json['title'] as String,
      content: json['content'] as String,
      isLiked: json['isLiked'] as bool? ?? false,
      isSaved: json['isSaved'] as bool? ?? false,
      cachedAt: json['cachedAt'] != null
          ? DateTime.tryParse(json['cachedAt'] as String)
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'content': content,
      'isLiked': isLiked,
      'isSaved': isSaved,
      'cachedAt': cachedAt?.toIso8601String(),
    };
  }

  Article copyWith({
    String? id,
    String? title,
    String? content,
    bool? isLiked,
    bool? isSaved,
    DateTime? cachedAt,
  }) {
    return Article(
      id: id ?? this.id,
      title: title ?? this.title,
      content: content ?? this.content,
      isLiked: isLiked ?? this.isLiked,
      isSaved: isSaved ?? this.isSaved,
      cachedAt: cachedAt ?? this.cachedAt,
    );
  }
}
