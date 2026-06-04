import 'package:flutter/material.dart';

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

  Article({
    required this.id,
    required this.title,
    required this.authorId,
    required this.authorName,
    required this.publisher,
    required this.date,
    required this.sentiment,
    required this.topic,
    this.mentionedEntities = const [],
    this.url,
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
  final List<String> articleIds;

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

class GraphNode {
  final String id;
  final String label;
  final String type; // journalist, article, entity
  final double x;
  final double y;

  GraphNode({
    required this.id,
    required this.label,
    required this.type,
    this.x = 0,
    this.y = 0,
  });
}

class GraphEdge {
  final String source;
  final String target;
  final double sentiment;

  GraphEdge({
    required this.source,
    required this.target,
    required this.sentiment,
  });
}

class GraphData {
  final List<GraphNode> nodes;
  final List<GraphEdge> edges;

  GraphData({
    required this.nodes,
    required this.edges,
  });
}

class AppData {
  static final List<Journalist> journalists = [
    Journalist(id: '1', name: 'Anna Mueller', articleCount: 3, avgSentiment: 0.69, topics: ['Finance', 'Technology']),
    Journalist(id: '2', name: 'Klaus Weber', articleCount: 2, avgSentiment: 0.61, topics: ['Climate', 'Energy']),
    Journalist(id: '3', name: 'Maria Schmidt', articleCount: 2, avgSentiment: 0.80, topics: ['Culture']),
    Journalist(id: '4', name: 'Thomas Hoffmann', articleCount: 2, avgSentiment: 0.39, topics: ['Politics']),
    Journalist(id: '5', name: 'Lisa Mueller', articleCount: 1, avgSentiment: 0.75, topics: ['Technology']),
  ];

  static final List<Article> articles = [
    Article(
      id: 'a1',
      title: 'Interview mit Filmregisseur Tom Tykwer',
      authorId: '3',
      authorName: 'Maria Schmidt',
      publisher: 'Berliner Zeitung',
      date: DateTime(2024, 3, 12),
      sentiment: 0.82,
      topic: 'Culture',
      mentionedEntities: [
        MentionedEntity(name: 'Berlin', type: 'Location'),
        MentionedEntity(name: 'National Gallery', type: 'Organization'),
      ],
      url: 'https://example.com/article1',
    ),
    Article(
      id: 'a2',
      title: 'Neue Solaranlagen in Bayern',
      authorId: '2',
      authorName: 'Klaus Weber',
      publisher: 'Die Zeit',
      date: DateTime(2024, 3, 5),
      sentiment: 0.68,
      topic: 'Energy',
      mentionedEntities: [
        MentionedEntity(name: 'Bayern', type: 'Location'),
        MentionedEntity(name: 'Siemens', type: 'Organization'),
      ],
    ),
    Article(
      id: 'a3',
      title: 'AI im Banking: Chancen und Risiken',
      authorId: '1',
      authorName: 'Anna Mueller',
      publisher: 'Der Spiegel',
      date: DateTime(2024, 3, 1),
      sentiment: 0.70,
      topic: 'Technology',
      mentionedEntities: [
        MentionedEntity(name: 'Deutsche Bank', type: 'Organization'),
        MentionedEntity(name: 'Frankfurt', type: 'Location'),
      ],
    ),
    Article(
      id: 'a4',
      title: 'Neueste Trends in KI und Machine Learning',
      authorId: '5',
      authorName: 'Lisa Mueller',
      publisher: 'Heise',
      date: DateTime(2024, 2, 28),
      sentiment: 0.75,
      topic: 'Technology',
      mentionedEntities: [
        MentionedEntity(name: 'Germany', type: 'Location'),
      ],
    ),
    Article(
      id: 'a5',
      title: 'Digitale Transformation des Bankensektors',
      authorId: '1',
      authorName: 'Anna Mueller',
      publisher: 'Der Spiegel',
      date: DateTime(2024, 2, 20),
      sentiment: 0.72,
      topic: 'Finance',
      mentionedEntities: [
        MentionedEntity(name: 'ECB', type: 'Organization'),
        MentionedEntity(name: 'Frankfurt', type: 'Location'),
      ],
    ),
    Article(
      id: 'a6',
      title: 'Wahlen in Europa 2024',
      authorId: '4',
      authorName: 'Thomas Hoffmann',
      publisher: 'Sueddeutsche Zeitung',
      date: DateTime(2024, 2, 15),
      sentiment: 0.42,
      topic: 'Politics',
      mentionedEntities: [
        MentionedEntity(name: 'EU', type: 'Organization'),
        MentionedEntity(name: 'European Parliament', type: 'Organization'),
        MentionedEntity(name: 'Brussels', type: 'Location'),
      ],
    ),
    Article(
      id: 'a7',
      title: 'Kunstszene Berlin nach der Pandemie',
      authorId: '3',
      authorName: 'Maria Schmidt',
      publisher: 'Berliner Zeitung',
      date: DateTime(2024, 2, 1),
      sentiment: 0.78,
      topic: 'Culture',
      mentionedEntities: [
        MentionedEntity(name: 'Berlin', type: 'Location'),
        MentionedEntity(name: 'National Gallery', type: 'Organization'),
      ],
      url: 'https://example.com/article5',
    ),
    Article(
      id: 'a8',
      title: 'Politische Krisen in Osteuropa',
      authorId: '4',
      authorName: 'Thomas Hoffmann',
      publisher: 'Sueddeutsche Zeitung',
      date: DateTime(2024, 1, 20),
      sentiment: 0.35,
      topic: 'Politics',
      mentionedEntities: [
        MentionedEntity(name: 'Poland', type: 'Location'),
        MentionedEntity(name: 'EU', type: 'Organization'),
      ],
    ),
  ];

  static final List<Entity> entities = [
    Entity(id: 'e1', name: 'Berlin', type: 'Location', mentions: 3, articleIds: ['a1', 'a7']),
    Entity(id: 'e2', name: 'ECB', type: 'Organization', mentions: 1, articleIds: ['a5']),
    Entity(id: 'e3', name: 'Deutsche Bank', type: 'Organization', mentions: 1, articleIds: ['a3']),
    Entity(id: 'e4', name: 'Frankfurt', type: 'Location', mentions: 1, articleIds: ['a3', 'a5']),
    Entity(id: 'e5', name: 'Greenpeace', type: 'Organization', mentions: 1, articleIds: []),
    Entity(id: 'e6', name: 'Germany', type: 'Location', mentions: 1, articleIds: ['a4']),
    Entity(id: 'e7', name: 'Bayern', type: 'Location', mentions: 1, articleIds: ['a2']),
    Entity(id: 'e8', name: 'Siemens', type: 'Organization', mentions: 1, articleIds: ['a2']),
    Entity(id: 'e9', name: 'National Gallery', type: 'Organization', mentions: 1, articleIds: ['a1', 'a7']),
    Entity(id: 'e10', name: 'Tom Tykwer', type: 'Person', mentions: 1, articleIds: ['a1']),
    Entity(id: 'e11', name: 'Poland', type: 'Location', mentions: 1, articleIds: ['a8']),
    Entity(id: 'e12', name: 'EU', type: 'Organization', mentions: 1, articleIds: ['a6', 'a8']),
    Entity(id: 'e13', name: 'European Parliament', type: 'Organization', mentions: 1, articleIds: ['a6']),
    Entity(id: 'e14', name: 'Brussels', type: 'Location', mentions: 1, articleIds: ['a6']),
  ];

  static final List<Topic> topics = [
    Topic(id: 't1', name: 'Finance', articleCount: 2),
    Topic(id: 't2', name: 'Culture', articleCount: 2),
    Topic(id: 't3', name: 'Politics', articleCount: 2),
    Topic(id: 't4', name: 'Technology', articleCount: 2),
    Topic(id: 't5', name: 'Climate', articleCount: 1),
    Topic(id: 't6', name: 'Energy', articleCount: 1),
  ];

  static List<Article> getArticlesByAuthor(String authorId) {
    return articles.where((a) => a.authorId == authorId).toList();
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
}
