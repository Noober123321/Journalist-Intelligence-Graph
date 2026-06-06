import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';
import '../models/models.dart';

/// Fetches real graph data from the FastAPI backend and populates [AppData].
class DataService {
  static const String baseUrl = 'http://localhost:8000';

  /// Loads journalists, articles, entities and topics from the backend.
  /// Returns `true` on success, `false` if the backend is unreachable.
  static Future<bool> loadAllData() async {
    try {
      // Clear previous data so maps are rebuilt cleanly
      AppData.clear();

      await Future.wait([
        _loadJournalists(),
        _loadArticles(),
        _loadEntities(),
        _loadTopics(),
      ]);

      // Single-pass post-processing: build entity connections and topics
      // in O(A) instead of O(E * A).
      final entityTopicMap = <String, Set<String>>{};
      final entityArticleMap = <String, List<String>>{};

      for (final a in AppData.articles) {
        for (final e in a.mentionedEntities) {
          entityArticleMap.putIfAbsent(e.name, () => []).add(a.id);
          entityTopicMap.putIfAbsent(e.name, () => {}).add(a.topic);
        }
      }

      for (final entity in AppData.entities) {
        entity.articleIds = entityArticleMap[entity.name] ?? [];
        entity.topics = entityTopicMap[entity.name]?.toList() ?? [];
      }

      // Build O(1) lookup maps and pre-computed collections
      AppData.rebuildMaps();
      AppData.isLoaded = true;
      return true;
    } catch (e) {
      AppData.isLoaded = true;
      return false;
    }
  }

  static Future<void> _loadJournalists() async {
    final response = await http.get(Uri.parse('$baseUrl/api/journalists'));
    if (response.statusCode == 200) {
      final List<dynamic> data = jsonDecode(response.body);
      AppData.journalists = data.map((j) {
        return Journalist(
          id: j['id'] as String,
          name: j['name'] as String,
          articleCount: j['total_articles'] as int,
          avgSentiment: (j['avg_sentiment'] as num).toDouble(),
          topics: List<String>.from(j['topics'] as List<dynamic>? ?? []),
        );
      }).toList();
    } else {
      throw Exception('Failed to load journalists: ${response.statusCode}');
    }
  }

  static Future<void> _loadArticles() async {
    final response = await http.get(Uri.parse('$baseUrl/api/articles'));
    if (response.statusCode == 200) {
      final List<dynamic> data = jsonDecode(response.body);
      // Deduplicate by article ID and merge all unique authors.
      final articleMap = <String, Article>{};
      for (final a in data) {
        final id = a['id'] as String? ?? '';
        if (id.isEmpty) continue;

        final entities = (a['entities'] as List<dynamic>? ?? []).map((e) {
          return MentionedEntity(
            name: e['name'] as String,
            type: e['type'] as String,
          );
        }).toList();

        final authors = (a['authors'] as List<dynamic>? ?? []).map((auth) {
          return ArticleAuthor(
            id: auth['id'] as String? ?? 'Unknown',
            name: auth['name'] as String? ?? 'Unknown',
            sentiment: (auth['sentiment'] as num?)?.toDouble() ?? 0.0,
          );
        }).toList();

        final dateStr = a['date'] as String? ?? '';
        final date = DateTime.tryParse(dateStr) ?? DateTime(1970, 1, 1);

        final topics = (a['topics'] as List<dynamic>? ?? []);
        final topic = topics.isNotEmpty ? topics.first as String : 'Unknown';

        if (articleMap.containsKey(id)) {
          // Merge authors: keep unique ones by ID
          final existing = articleMap[id]!;
          final mergedAuthors = <String, ArticleAuthor>{};
          for (final auth in existing.authors) {
            mergedAuthors[auth.id] = auth;
          }
          for (final auth in authors) {
            if (!mergedAuthors.containsKey(auth.id)) {
              mergedAuthors[auth.id] = auth;
            }
          }
          final uniqueAuthors = mergedAuthors.values.toList();
          final firstAuthor = uniqueAuthors.isNotEmpty ? uniqueAuthors.first : null;
          articleMap[id] = Article(
            id: id,
            title: existing.title,
            authorId: firstAuthor?.id ?? existing.authorId,
            authorName: firstAuthor?.name ?? existing.authorName,
            publisher: existing.publisher,
            date: existing.date,
            sentiment: firstAuthor?.sentiment ?? existing.sentiment,
            topic: existing.topic,
            mentionedEntities: existing.mentionedEntities,
            url: existing.url,
            authors: uniqueAuthors,
          );
        } else {
          final firstAuthor = authors.isNotEmpty ? authors.first : null;
          articleMap[id] = Article(
            id: id,
            title: a['title'] as String? ?? 'Unknown',
            authorId: firstAuthor?.id ?? a['journalist_id'] as String? ?? 'Unknown',
            authorName: firstAuthor?.name ?? a['journalist_name'] as String? ?? 'Unknown',
            publisher: a['source'] as String? ?? 'Unknown',
            date: date,
            sentiment: firstAuthor?.sentiment ?? (a['sentiment'] as num?)?.toDouble() ?? 0.0,
            topic: topic,
            mentionedEntities: entities,
            url: a['url'] as String?,
            authors: authors,
          );
        }
      }
      AppData.articles = articleMap.values.toList();
    } else {
      throw Exception('Failed to load articles: ${response.statusCode}');
    }
  }

  static Future<void> _loadEntities() async {
    final response = await http.get(Uri.parse('$baseUrl/api/entities'));
    if (response.statusCode == 200) {
      final List<dynamic> data = jsonDecode(response.body);
      AppData.entities = data.map((e) {
        final name = e['name'] as String;
        final type = e['type'] as String;
        final id = '${type}_$name'.replaceAll(' ', '_');
        return Entity(
          id: id,
          name: name,
          type: type,
          mentions: e['mentioned_count'] as int? ?? 0,
        );
      }).toList();
    } else {
      throw Exception('Failed to load entities: ${response.statusCode}');
    }
  }

  static Future<bool> deleteJournalist(String id) async {
    try {
      final response = await http.delete(Uri.parse('$baseUrl/api/journalists/$id'));
      return response.statusCode == 200;
    } catch (e) {
      return false;
    }
  }

  static Future<void> _loadTopics() async {
    final response = await http.get(Uri.parse('$baseUrl/api/topics'));
    if (response.statusCode == 200) {
      final List<dynamic> data = jsonDecode(response.body);
      AppData.topics = data.map((t) {
        final name = t['name'] as String;
        return Topic(
          id: 't_${name.replaceAll(" ", "_")}',
          name: name,
          articleCount: t['article_count'] as int? ?? 0,
        );
      }).toList();
    } else {
      throw Exception('Failed to load topics: ${response.statusCode}');
    }
  }

  /// Upload a CSV file to the backend for Neo4j import.
  /// Returns the server response JSON on success, throws on failure.
  static Future<Map<String, dynamic>> uploadCsv(
    String fileName,
    Uint8List fileBytes, {
    bool clearExisting = false,
  }) async {
    final uri = Uri.parse(
      '$baseUrl/api/upload-csv?clear_existing=$clearExisting',
    );
    final request = http.MultipartRequest('POST', uri);
    request.files.add(
      http.MultipartFile.fromBytes(
        'file',
        fileBytes,
        filename: fileName,
      ),
    );

    final streamedResponse = await request.send();
    final response = await http.Response.fromStream(streamedResponse);

    if (response.statusCode == 200) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    } else {
      final body = jsonDecode(response.body) as Map<String, dynamic>?;
      final detail = body?['detail'] as String? ?? 'Upload failed';
      throw Exception(detail);
    }
  }

  /// Download a blank CSV template from the backend.
  static Future<String> downloadTemplate() async {
    final response = await http.get(Uri.parse('$baseUrl/api/download-template'));
    if (response.statusCode == 200) {
      return response.body;
    } else {
      throw Exception('Failed to download template');
    }
  }

  /// Export all current Neo4j data as a CSV file.
  /// Opens the download URL in the browser.
  static Future<void> exportCsv() async {
    final uri = Uri.parse('$baseUrl/api/export-csv');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      throw Exception('Could not open export URL');
    }
  }
}
