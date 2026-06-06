from fastapi import FastAPI, HTTPException
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel
from typing import List, Dict, Any
from neo4j import GraphDatabase
import logging
import os

logging.basicConfig(level=logging.INFO)
logger = logging.getLogger(__name__)

app = FastAPI()

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

NEO4J_URI = os.getenv("NEO4J_URI", "bolt://localhost:7687")
NEO4J_USER = os.getenv("NEO4J_USER", "neo4j")
NEO4J_PASSWORD = os.getenv("NEO4J_PASSWORD", "password")

driver = GraphDatabase.driver(NEO4J_URI, auth=(NEO4J_USER, NEO4J_PASSWORD))

class JournalistProfile(BaseModel):
    id: str
    name: str
    total_articles: int
    avg_sentiment: float
    topics: List[str]

class ArticleAuthor(BaseModel):
    id: str
    name: str
    sentiment: float

class ArticleData(BaseModel):
    id: str
    title: str
    url: str
    date: str
    sentiment: float = 0.0
    journalist_id: str = "Unknown"
    journalist_name: str = "Unknown"
    source: str
    topics: List[str]
    entities: List[Dict[str, str]]
    authors: List[ArticleAuthor] = []

class EntityData(BaseModel):
    name: str
    type: str
    mentioned_count: int

@app.get("/api/journalists", response_model=List[JournalistProfile])
async def get_journalists():
    session = driver.session()
    try:
        query = """
        MATCH (j:Journalist)
        OPTIONAL MATCH (j)-[r:WROTE]->(a:Article)
        OPTIONAL MATCH (a)-[:HAS_TOPIC]->(t:Topic)
        WITH j, COLLECT(DISTINCT a) as articles, COLLECT(r.sentiment) as sentiments, COLLECT(DISTINCT t.name) as topics
        RETURN j.id as id, j.name as name, 
               SIZE(articles) as total_articles,
               CASE WHEN SIZE(sentiments) > 0 THEN 
                 REDUCE(sum=0, x IN sentiments | sum + x) / SIZE(sentiments) 
               ELSE 0 END as avg_sentiment,
               topics
        ORDER BY total_articles DESC
        """
        result = session.run(query)
        journalists = []
        for record in result:
            journalists.append(JournalistProfile(
                id=record['id'],
                name=record['name'],
                total_articles=record['total_articles'],
                avg_sentiment=round(record['avg_sentiment'], 2),
                topics=record['topics'] or []
            ))
        return journalists
    finally:
        session.close()

@app.get("/api/journalists/{journalist_id}", response_model=Dict[str, Any])
async def get_journalist_detail(journalist_id: str):
    session = driver.session()
    try:
        query = """
        MATCH (j:Journalist {id: $journalist_id})
        OPTIONAL MATCH (j)-[r:WROTE]->(a:Article)
        OPTIONAL MATCH (a)-[:PUBLISHED_IN]->(s:Source)
        OPTIONAL MATCH (a)-[:HAS_TOPIC]->(t:Topic)
        OPTIONAL MATCH (a)-[:MENTIONS]->(e:Entity)
        WITH j, a, s, r, COLLECT(DISTINCT t.name) as topics, COLLECT(DISTINCT {name: e.name, type: e.type}) as entities
        RETURN j.id as journalist_id, j.name as journalist_name,
               COLLECT(DISTINCT {
                   id: a.id,
                   title: a.title,
                   url: a.url,
                   date: a.date,
                   sentiment: r.sentiment,
                   source: s.name,
                   journalist_name: j.name,
                   topics: topics,
                   entities: entities
               }) as articles
        """
        result = session.run(query, journalist_id=journalist_id)
        record = result.single()
        
        if not record:
            raise HTTPException(status_code=404, detail="Journalist not found")
        
        return {
            "id": record['journalist_id'],
            "name": record['journalist_name'],
            "articles": record['articles']
        }
    finally:
        session.close()

@app.get("/api/articles", response_model=List[ArticleData])
async def get_articles(limit: int = 10000):
    session = driver.session()
    try:
        query = """
        MATCH (a:Article)
        OPTIONAL MATCH (a)-[:PUBLISHED_IN]->(s:Source)
        OPTIONAL MATCH (a)-[:HAS_TOPIC]->(t:Topic)
        OPTIONAL MATCH (a)-[:MENTIONS]->(e:Entity)
        WITH a, s,
             COLLECT(DISTINCT t.name) as topics,
             COLLECT(DISTINCT {name: e.name, type: e.type}) as entities
        OPTIONAL MATCH (j:Journalist)-[r:WROTE]->(a)
        WITH a, s, topics, entities,
             COLLECT(CASE WHEN j IS NOT NULL THEN {id: j.id, name: j.name, sentiment: r.sentiment} END) as raw_authors
        RETURN a.id as id, a.title as title, a.url as url, a.date as date,
               s.name as source, topics, entities,
               [auth IN raw_authors WHERE auth IS NOT NULL] as authors
        ORDER BY a.date DESC
        LIMIT $limit
        """
        result = session.run(query, limit=limit)
        articles = []
        for record in result:
            authors = [a for a in (record['authors'] or []) if a and a.get('id')]
            first = authors[0] if authors else None
            articles.append(ArticleData(
                id=record['id'],
                title=record['title'],
                url=record['url'],
                date=record['date'],
                sentiment=round(first['sentiment'], 2) if first else 0.0,
                journalist_id=first['id'] if first else "Unknown",
                journalist_name=first['name'] if first else "Unknown",
                source=record['source'] or "Unknown",
                topics=record['topics'] or [],
                entities=record['entities'] or [],
                authors=authors
            ))
        return articles
    finally:
        session.close()

@app.get("/api/articles/{article_id}", response_model=Dict[str, Any])
async def get_article_detail(article_id: str):
    session = driver.session()
    try:
        query = """
        MATCH (a:Article {id: $article_id})
        OPTIONAL MATCH (j:Journalist)-[r:WROTE]->(a)
        OPTIONAL MATCH (a)-[:PUBLISHED_IN]->(s:Source)
        OPTIONAL MATCH (a)-[:HAS_TOPIC]->(t:Topic)
        OPTIONAL MATCH (a)-[:MENTIONS]->(e:Entity)
        WITH a, j, r, s, COLLECT(DISTINCT t.name) as topics, COLLECT(DISTINCT {name: e.name, type: e.type}) as entities
        RETURN a.id as id, a.title as title, a.url as url, a.date as date,
               r.sentiment as sentiment, j.name as journalist_name,
               s.name as source, topics, entities
        """
        result = session.run(query, article_id=article_id)
        record = result.single()
        if not record:
            raise HTTPException(status_code=404, detail="Article not found")
        return {
            "id": record['id'],
            "title": record['title'],
            "url": record['url'],
            "date": record['date'],
            "sentiment": round(record['sentiment'], 2) if record['sentiment'] else 0,
            "journalist_name": record['journalist_name'] or "Unknown",
            "source": record['source'] or "Unknown",
            "topics": record['topics'] or [],
            "entities": record['entities'] or []
        }
    finally:
        session.close()

@app.get("/api/entities/{entity_name}/mentions", response_model=List[Dict[str, Any]])
async def get_entity_mentions(entity_name: str):
    session = driver.session()
    try:
        query = """
        MATCH (e:Entity {name: $entity_name})
        OPTIONAL MATCH (a:Article)-[:MENTIONS]->(e)
        OPTIONAL MATCH (j:Journalist)-[r:WROTE]->(a)
        OPTIONAL MATCH (a)-[:PUBLISHED_IN]->(s:Source)
        WITH a, j, r, s
        RETURN a.id as id, a.title as title, a.url as url, a.date as date,
               r.sentiment as sentiment, j.name as journalist_name, s.name as source
        ORDER BY a.date DESC
        """
        result = session.run(query, entity_name=entity_name)
        articles = []
        for record in result:
            if record['id']:
                articles.append({
                    "id": record['id'],
                    "title": record['title'],
                    "url": record['url'],
                    "date": record['date'],
                    "sentiment": round(record['sentiment'], 2) if record['sentiment'] else 0,
                    "journalist_name": record['journalist_name'] or "Unknown",
                    "source": record['source'] or "Unknown"
                })
        return articles
    finally:
        session.close()

@app.get("/api/entities", response_model=List[EntityData])
async def get_entities():
    session = driver.session()
    try:
        query = """
        MATCH (e:Entity)
        OPTIONAL MATCH (e)<-[:MENTIONS]-(a)
        WITH e, COUNT(a) as mentioned_count
        RETURN e.name as name, e.type as type, mentioned_count
        ORDER BY mentioned_count DESC
        """
        result = session.run(query)
        entities = []
        for record in result:
            entities.append(EntityData(
                name=record['name'],
                type=record['type'],
                mentioned_count=record['mentioned_count']
            ))
        return entities
    finally:
        session.close()

@app.get("/api/topics", response_model=List[Dict[str, Any]])
async def get_topics():
    session = driver.session()
    try:
        query = """
        MATCH (t:Topic)
        OPTIONAL MATCH (a:Article)-[:HAS_TOPIC]->(t)
        RETURN t.name as name, COUNT(a) as article_count
        ORDER BY article_count DESC
        """
        result = session.run(query)
        topics = []
        for record in result:
            topics.append({"name": record['name'], "article_count": record['article_count']})
        return topics
    finally:
        session.close()

@app.get("/api/topics/{topic_name}/articles", response_model=List[ArticleData])
async def get_topic_articles(topic_name: str):
    session = driver.session()
    try:
        query = """
        MATCH (t:Topic {name: $topic_name})
        OPTIONAL MATCH (a:Article)-[:HAS_TOPIC]->(t)
        OPTIONAL MATCH (a)-[:PUBLISHED_IN]->(s:Source)
        OPTIONAL MATCH (a)-[:MENTIONS]->(e:Entity)
        WITH a, s, COLLECT(DISTINCT {name: e.name, type: e.type}) as entities
        OPTIONAL MATCH (j:Journalist)-[r:WROTE]->(a)
        WITH a, s, entities,
             COLLECT(CASE WHEN j IS NOT NULL THEN {id: j.id, name: j.name, sentiment: r.sentiment} END) as raw_authors
        RETURN a.id as id, a.title as title, a.url as url, a.date as date,
               s.name as source, [$topic_name] as topics, entities,
               [auth IN raw_authors WHERE auth IS NOT NULL] as authors
        ORDER BY a.date DESC
        """
        result = session.run(query, topic_name=topic_name)
        articles = []
        for record in result:
            if record['id']:
                authors = [a for a in (record['authors'] or []) if a and a.get('id')]
                first = authors[0] if authors else None
                articles.append(ArticleData(
                    id=record['id'],
                    title=record['title'],
                    url=record['url'],
                    date=record['date'],
                    sentiment=round(first['sentiment'], 2) if first else 0.0,
                    journalist_id=first['id'] if first else "Unknown",
                    journalist_name=first['name'] if first else "Unknown",
                    source=record['source'] or "Unknown",
                    topics=[topic_name],
                    entities=record['entities'] or [],
                    authors=authors
                ))
        return articles
    finally:
        session.close()

@app.get("/api/stats")
async def get_stats():
    session = driver.session()
    try:
        query = """
        MATCH (j:Journalist)
        WITH COUNT(j) as journalists
        MATCH (a:Article)
        WITH journalists, COUNT(a) as articles
        MATCH (e:Entity)
        WITH journalists, articles, COUNT(e) as entities
        MATCH (t:Topic)
        RETURN journalists, articles, entities, COUNT(t) as topics
        """
        result = session.run(query)
        record = result.single()
        
        return {
            "journalists": record['journalists'],
            "articles": record['articles'],
            "entities": record['entities'],
            "topics": record['topics']
        }
    finally:
        session.close()

@app.delete("/api/journalists/{journalist_id}")
async def delete_journalist(journalist_id: str):
    """Delete a journalist, all their articles, and any orphaned entities."""
    session = driver.session()
    try:
        query = """
        MATCH (j:Journalist {id: $journalist_id})
        OPTIONAL MATCH (j)-[:WROTE]->(a:Article)
        WITH j, COLLECT(DISTINCT a) AS articles
        OPTIONAL MATCH (a)-[:MENTIONS]->(e:Entity)
        WHERE a IN articles
        WITH j, articles, COLLECT(DISTINCT e) AS entities
        DETACH DELETE j
        WITH articles, entities
        UNWIND articles AS article
        DETACH DELETE article
        WITH entities
        UNWIND entities AS entity
        OPTIONAL MATCH (entity)<-[:MENTIONS]-(remainingArticle:Article)
        WITH entity, COUNT(remainingArticle) AS remainingCount
        WHERE remainingCount = 0
        DETACH DELETE entity
        """
        result = session.run(query, journalist_id=journalist_id)
        summary = result.consume()
        if summary.counters.nodes_deleted == 0:
            raise HTTPException(status_code=404, detail="Journalist not found")
        return {"status": "deleted"}
    except HTTPException:
        raise
    except Exception as e:
        logger.error(f"Error deleting journalist: {e}")
        raise HTTPException(status_code=500, detail="Failed to delete journalist")
    finally:
        session.close()


@app.on_event("shutdown")
async def shutdown_event():
    driver.close()

if __name__ == "__main__":
    import uvicorn
    uvicorn.run(app, host="0.0.0.0", port=8000)
