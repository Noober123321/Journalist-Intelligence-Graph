import 'package:flutter/material.dart';

// ---------------------------------------------------------------------------
// Domain Models
// ---------------------------------------------------------------------------

class Journalist {
  final String id;
  final String name;
  final int articleCount;
  final double avgSentiment;
  final List<String> topics;

  Journalist({
    required this.id,
    required this.name,
    required this.articleCount,
    required this.avgSentiment,
    required this.topics,
  });

  String get initial => name.isNotEmpty ? name[0].toUpperCase() : '?';
}

class ArticleAuthor {
  final String id;
  final String name;
  final double sentiment;

  ArticleAuthor({
    required this.id,
    required this.name,
    required this.sentiment,
  });
}

class Article {
  final String id;
  final String title;
  final String authorId;
  final String authorName;
  final String publisher;
  final DateTime date;
  final double sentiment;
  final String topic;
  final List<MentionedEntity> mentionedEntities;
  final String? url;
  final List<ArticleAuthor> authors;

  Article({
    required this.id,
    required this.title,
    this.authorId = 'Unknown',
    this.authorName = 'Unknown',
    required this.publisher,
    required this.date,
    this.sentiment = 0.0,
    required this.topic,
    this.mentionedEntities = const [],
    this.url,
    this.authors = const [],
  });
}

class MentionedEntity {
  final String name;
  final String type;

  MentionedEntity({
    required this.name,
    required this.type,
  });
}

class Entity {
  final String id;
  final String name;
  final String type; // Location, Organization, Person
  final int mentions;
  List<String> articleIds;

  Entity({
    required this.id,
    required this.name,
    required this.type,
    required this.mentions,
    this.articleIds = const [],
  });

  IconData get icon {
    switch (type) {
      case 'Location':
        return Icons.location_on;
      case 'Organization':
        return Icons.business;
      case 'Person':
        return Icons.person;
      default:
        return Icons.label;
    }
  }
}

class Topic {
  final String id;
  final String name;
  final int articleCount;

  Topic({
    required this.id,
    required this.name,
    required this.articleCount,
  });
}

// ---------------------------------------------------------------------------
// Graph-Specific Models
// ---------------------------------------------------------------------------

enum NodeType { journalist, article, entity }

/// Enhanced model for a node inside the force-directed simulation.
/// Holds dynamic [position] and [velocity] so the engine can mutate them
/// without affecting the underlying domain objects.
class GraphNodeModel {
  final String id; // composite id, e.g. 'j_1', 'a_a1', 'e_e1'
  final String domainId; // original id from the domain model
  final String label;
  final NodeType type;

  /// Mutable physics state -- the engine updates these directly.
  Offset position;
  Offset velocity;

  /// Mass determines how strongly the node is pushed by repulsive forces.
  final double mass;

  /// Visual radius in logical pixels (used for hit-testing and spacing).
  final double radius;

  /// For articles: the parent journalist id.
  final String? parentId;

  /// For entities: the list of article ids this entity is mentioned in.
  final List<String> connectedArticleIds;

  /// For article nodes: sentiment score (used for edge coloring).
  final double sentiment;

  /// For entity nodes: subtype ('Location', 'Organization', 'Person').
  final String? entityType;

  /// Topics this node belongs to (used for filtering).
  final List<String> topics;

  /// For journalist nodes: the fixed "anchor" position they gravitate toward.
  Offset anchor;

  GraphNodeModel({
    required this.id,
    required this.domainId,
    required this.label,
    required this.type,
    required this.position,
    this.velocity = Offset.zero,
    required this.mass,
    required this.radius,
    this.parentId,
    this.connectedArticleIds = const [],
    this.sentiment = 0.0,
    this.entityType,
    this.topics = const [],
    this.anchor = Offset.zero,
  });

  bool get isJournalist => type == NodeType.journalist;
  bool get isArticle => type == NodeType.article;
  bool get isEntity => type == NodeType.entity;

  /// Whether this entity is mentioned in more than one article (bridge node).
  bool get isSharedEntity =>
      type == NodeType.entity && connectedArticleIds.length > 1;

  /// Helper to get the display icon data for entity subtypes.
  IconData get displayIcon {
    if (!isEntity || entityType == null) return Icons.label;
    switch (entityType!) {
      case 'Location':
        return Icons.location_on;
      case 'Organization':
        return Icons.business;
      case 'Person':
        return Icons.person;
      default:
        return Icons.label;
    }
  }
}

/// Represents a connection between two [GraphNodeModel] instances.
class GraphEdgeModel {
  final String sourceId;
  final String targetId;

  /// For journalist->article edges this carries the article sentiment.
  /// For article->entity edges this is -1 (neutral/gray).
  final double sentiment;

  GraphEdgeModel({
    required this.sourceId,
    required this.targetId,
    required this.sentiment,
  });
}

// ---------------------------------------------------------------------------
// Static Data Helpers
// ---------------------------------------------------------------------------

class AppData {
  static bool isLoaded = false;

  static List<Journalist> journalists = [];
  static List<Article> articles = [];
  static List<Entity> entities = [];
  static List<Topic> topics = [];

  static List<Article> getArticlesByAuthor(String authorId) {
    return articles.where((a) => a.authors.any((auth) => auth.id == authorId)).toList();
  }

  static List<Article> getArticlesByEntity(String entityName) {
    return articles.where((a) => a.mentionedEntities.any((e) => e.name == entityName)).toList();
  }

  static List<Article> getArticlesByTopic(String topicName) {
    return articles.where((a) => a.topic == topicName).toList();
  }

  static Journalist? getJournalistById(String id) {
    try {
      return journalists.firstWhere((j) => j.id == id);
    } catch (_) {
      return null;
    }
  }

  static Entity? getEntityByName(String name) {
    try {
      return entities.firstWhere((e) => e.name == name);
    } catch (_) {
      return null;
    }
  }

  static Article? getArticleById(String id) {
    try {
      return articles.firstWhere((a) => a.id == id);
    } catch (_) {
      return null;
    }
  }

  static Entity? getEntityById(String id) {
    try {
      return entities.firstWhere((e) => e.id == id);
    } catch (_) {
      return null;
    }
  }
}
