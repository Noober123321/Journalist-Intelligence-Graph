import csv
import json
import logging
import urllib.request
from neo4j import GraphDatabase
from typing import List, Dict, Any

logging.basicConfig(level=logging.INFO, format='%(asctime)s - %(levelname)s - %(message)s')
logger = logging.getLogger(__name__)


class JournalistGraphPipeline:
    def __init__(self, uri: str, username: str, password: str):
        self.driver = GraphDatabase.driver(uri, auth=(username, password))
        self.session = None
        logger.info("Connected to Neo4j at %s", uri)

    def close(self):
        if self.session:
            self.session.close()
        self.driver.close()
        logger.info("Connection closed")

    def create_session(self):
        self.session = self.driver.session()

    def clear_database(self) -> None:
        """Delete all existing nodes and relationships before importing fresh data."""
        logger.info("Clearing existing database...")
        # Use a larger batch size if needed; for small datasets DETACH DELETE is fine
        self.session.run("MATCH (n) DETACH DELETE n")
        # Force a commit by running a small read to ensure the transaction is visible
        self.session.run("MATCH (n) RETURN count(n) as cnt")
        logger.info("Database cleared")

    REQUIRED_COLUMNS = [
        'journalist_id', 'journalist_name', 'article_id', 'article_title',
        'article_url', 'article_date', 'source_name', 'topic',
        'sentiment_score', 'entities_json',
    ]

    def load_csv(self, file_path: str) -> List[Dict[str, Any]]:
        try:
            data = []
            with open(file_path, 'r', encoding='utf-8') as f:
                reader = csv.DictReader(f)
                if reader.fieldnames:
                    missing = [c for c in self.REQUIRED_COLUMNS if c not in reader.fieldnames]
                    if missing:
                        raise ValueError(f"Missing required columns: {', '.join(missing)}")
                for row in reader:
                    data.append(row)
            logger.info(f"Loaded {len(data)} rows from {file_path}")
            return data
        except Exception as e:
            logger.error(f"Error loading CSV: {e}")
            raise

    def _parse_entities(self, raw: str) -> List[Dict[str, str]]:
        """Parse entities from JSON or simplified 'Name|Type;Name|Type' format."""
        raw = raw.strip()
        if not raw:
            return []
        # Try JSON first
        try:
            parsed = json.loads(raw)
            if isinstance(parsed, list):
                return parsed
        except json.JSONDecodeError:
            pass
        # Fallback: simplified format
        entities = []
        for segment in raw.split(';'):
            segment = segment.strip()
            if not segment:
                continue
            if '|' in segment:
                parts = segment.split('|', 1)
                entities.append({"name": parts[0].strip(), "type": parts[1].strip()})
        return entities

    def normalize_row(self, row: Dict[str, Any]) -> Dict[str, Any]:
        normalized = {}
        # Normalize IDs to uppercase to prevent case-sensitive duplicates
        normalized['journalist_id'] = row['journalist_id'].strip().upper()
        normalized['journalist_name'] = row['journalist_name'].strip()
        normalized['article_id'] = row['article_id'].strip().upper()
        normalized['article_title'] = row['article_title'].strip()
        normalized['article_url'] = row['article_url'].strip()
        normalized['article_date'] = row['article_date'].strip()
        normalized['source_name'] = row['source_name'].strip()
        normalized['topic'] = row['topic'].strip()
        
        try:
            normalized['sentiment_score'] = float(row['sentiment_score'])
        except ValueError:
            normalized['sentiment_score'] = 0.5
        
        normalized['entities_json'] = self._parse_entities(row.get('entities_json', ''))
        
        return normalized

    def create_journalist_node(self, journalist_id: str, journalist_name: str) -> None:
        query = """
        MERGE (j:Journalist {id: $journalist_id})
        SET j.name = $journalist_name, j.bio = ""
        """
        self.session.run(query, journalist_id=journalist_id, journalist_name=journalist_name)

    def create_article_node(self, article_id: str, title: str, url: str, date: str) -> None:
        query = """
        MERGE (a:Article {id: $article_id})
        SET a.title = $title, a.url = $url, a.date = $date
        """
        self.session.run(query, article_id=article_id, title=title, url=url, date=date)

    def create_source_node(self, source_name: str) -> None:
        query = """
        MERGE (s:Source {name: $source_name})
        """
        self.session.run(query, source_name=source_name)

    def create_topic_node(self, topic_name: str) -> None:
        query = """
        MERGE (t:Topic {name: $topic_name})
        """
        self.session.run(query, topic_name=topic_name)

    def create_entity_node(self, entity_name: str, entity_type: str) -> None:
        query = """
        MERGE (e:Entity {id: $entity_id})
        SET e.name = $entity_name, e.type = $entity_type
        """
        entity_id = f"{entity_type}_{entity_name}".replace(" ", "_")
        self.session.run(query, entity_id=entity_id, entity_name=entity_name, entity_type=entity_type)

    def create_relationships(self, row: Dict[str, Any]) -> None:
        journalist_id = row['journalist_id']
        article_id = row['article_id']
        source_name = row['source_name']
        topic_name = row['topic']
        sentiment_score = row['sentiment_score']
        entities = row['entities_json']
        article_date = row['article_date']

        wrote_query = """
        MATCH (j:Journalist {id: $journalist_id})
        MATCH (a:Article {id: $article_id})
        MERGE (j)-[r:WROTE]->(a)
        SET r.sentiment = $sentiment_score, r.date = $date
        """
        self.session.run(wrote_query, journalist_id=journalist_id, article_id=article_id, 
                        sentiment_score=sentiment_score, date=article_date)

        published_query = """
        MATCH (a:Article {id: $article_id})
        MATCH (s:Source {name: $source_name})
        MERGE (a)-[:PUBLISHED_IN]->(s)
        """
        self.session.run(published_query, article_id=article_id, source_name=source_name)

        topic_query = """
        MATCH (a:Article {id: $article_id})
        MATCH (t:Topic {name: $topic_name})
        MERGE (a)-[:HAS_TOPIC]->(t)
        """
        self.session.run(topic_query, article_id=article_id, topic_name=topic_name)

        for entity in entities:
            entity_id = f"{entity['type']}_{entity['name']}".replace(" ", "_")
            mention_query = """
            MATCH (a:Article {id: $article_id})
            MATCH (e:Entity {id: $entity_id})
            MERGE (a)-[:MENTIONS]->(e)
            """
            self.session.run(mention_query, article_id=article_id, entity_id=entity_id)

    def clear_backend_cache(self, backend_url: str = "http://localhost:8000") -> None:
        """Clear the FastAPI backend cache so the app sees fresh data immediately."""
        try:
            req = urllib.request.Request(
                f"{backend_url}/api/clear-cache",
                method="POST",
                headers={"Content-Type": "application/json"}
            )
            with urllib.request.urlopen(req, timeout=5) as response:
                logger.info("Backend cache cleared: %s", response.read().decode())
        except Exception as e:
            logger.warning("Could not clear backend cache (backend may not be running): %s", e)

    def import_data(self, file_path: str, clear_existing: bool = False) -> None:
        """Import data from CSV. By default merges incrementally without clearing."""
        data = self.load_csv(file_path)
        self.create_session()

        if clear_existing:
            self.clear_database()

        logger.info("Creating nodes...")
        for row in data:
            normalized_row = self.normalize_row(row)
            self.create_journalist_node(normalized_row['journalist_id'], normalized_row['journalist_name'])
            self.create_article_node(normalized_row['article_id'], normalized_row['article_title'], 
                                    normalized_row['article_url'], normalized_row['article_date'])
            self.create_source_node(normalized_row['source_name'])
            self.create_topic_node(normalized_row['topic'])
            
            for entity in normalized_row['entities_json']:
                self.create_entity_node(entity['name'], entity['type'])

        logger.info("Creating relationships...")
        for row in data:
            normalized_row = self.normalize_row(row)
            self.create_relationships(normalized_row)

        self.close()
        self.clear_backend_cache()
        logger.info("Data import completed successfully")

    def export_data(self, file_path: str) -> None:
        """Export all data from Neo4j to a CSV file."""
        self.create_session()
        query = """
        MATCH (j:Journalist)-[r:WROTE]->(a:Article)
        OPTIONAL MATCH (a)-[:PUBLISHED_IN]->(s:Source)
        OPTIONAL MATCH (a)-[:HAS_TOPIC]->(t:Topic)
        OPTIONAL MATCH (a)-[:MENTIONS]->(e:Entity)
        WITH j, a, r, s, t,
             [x IN COLLECT(DISTINCT {name: e.name, type: e.type}) WHERE x.name IS NOT NULL] as entities
        RETURN j.id as journalist_id, j.name as journalist_name,
               a.id as article_id, a.title as article_title,
               a.url as article_url, a.date as article_date,
               s.name as source_name, t.name as topic,
               r.sentiment as sentiment_score,
               entities
        ORDER BY article_date DESC
        """
        records = self.session.run(query)
        
        with open(file_path, 'w', newline='', encoding='utf-8') as f:
            writer = csv.writer(f)
            writer.writerow([
                'journalist_id', 'journalist_name', 'article_id', 'article_title',
                'article_url', 'article_date', 'source_name', 'topic',
                'sentiment_score', 'entities_json'
            ])
            for record in records:
                entities = record['entities']
                # Export entities as JSON if list, or empty string
                entities_str = json.dumps(entities) if entities else '[]'
                writer.writerow([
                    record['journalist_id'],
                    record['journalist_name'],
                    record['article_id'],
                    record['article_title'],
                    record['article_url'],
                    record['article_date'],
                    record['source_name'] or '',
                    record['topic'] or '',
                    record['sentiment_score'] or 0.0,
                    entities_str,
                ])
        logger.info("Exported data to %s", file_path)
        self.close()


if __name__ == "__main__":
    import os
    import argparse
    
    parser = argparse.ArgumentParser(description="Import journalist data into Neo4j")
    parser.add_argument("--clear", action="store_true", 
                        help="Clear all existing data before importing (default: incremental merge)")
    parser.add_argument("--file", type=str, default="articles_data.csv",
                        help="Path to CSV file (default: articles_data.csv)")
    args = parser.parse_args()
    
    NEO4J_URI = os.getenv("NEO4J_URI", "bolt://localhost:7687")
    NEO4J_USER = os.getenv("NEO4J_USER", "neo4j")
    NEO4J_PASSWORD = os.getenv("NEO4J_PASSWORD", "password")
    
    if NEO4J_PASSWORD == "your_password_here":
        print("ERROR: Please update .env file with your Neo4j password")
        exit(1)
    
    pipeline = JournalistGraphPipeline(NEO4J_URI, NEO4J_USER, NEO4J_PASSWORD)
    pipeline.import_data(args.file, clear_existing=args.clear)
