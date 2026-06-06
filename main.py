from fastapi import FastAPI, HTTPException, UploadFile, File, BackgroundTasks, Response
from fastapi.responses import StreamingResponse
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel
from typing import List, Dict, Any
from neo4j import GraphDatabase
import asyncio
import logging
import os
import time
import tempfile
import shutil
from pipeline import JournalistGraphPipeline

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

# Singleton driver with connection pooling (reused across all requests)
driver = GraphDatabase.driver(NEO4J_URI, auth=(NEO4J_USER, NEO4J_PASSWORD))

# ---------------------------------------------------------------------------
# In-memory TTL cache for heavy read operations
# ---------------------------------------------------------------------------
_cache = {}
CACHE_TTL_SECONDS = 30


def _cache_get(key: str):
    entry = _cache.get(key)
    if entry is None:
        return None
    value, timestamp = entry
    if time.time() - timestamp > CACHE_TTL_SECONDS:
        del _cache[key]
        return None
    return value


def _cache_set(key: str, value: Any):
    _cache[key] = (value, time.time())


def _cache_clear():
    _cache.clear()


# ---------------------------------------------------------------------------
# Ensure Neo4j indexes exist for frequently matched properties
# ---------------------------------------------------------------------------
def _ensure_indexes():
    with driver.session() as session:
        indexes = [
            "CREATE INDEX journalist_id_idx IF NOT EXISTS FOR (j:Journalist) ON (j.id)",
            "CREATE INDEX article_id_idx IF NOT EXISTS FOR (a:Article) ON (a.id)",
            "CREATE INDEX article_date_idx IF NOT EXISTS FOR (a:Article) ON (a.date)",
            "CREATE INDEX entity_name_idx IF NOT EXISTS FOR (e:Entity) ON (e.name)",
            "CREATE INDEX topic_name_idx IF NOT EXISTS FOR (t:Topic) ON (t.name)",
        ]
        for idx in indexes:
            try:
                session.run(idx)
                logger.info(f"Index ensured: {idx}")
            except Exception as e:
                logger.warning(f"Index creation skipped: {e}")


_ensure_indexes()


# ---------------------------------------------------------------------------
# Async helpers that run blocking Neo4j calls in a thread pool
# ---------------------------------------------------------------------------
async def _execute_read(tx_func, **kwargs):
    with driver.session() as session:
        return await asyncio.to_thread(session.execute_read, tx_func, **kwargs)


async def _execute_write(tx_func, **kwargs):
    with driver.session() as session:
        return await asyncio.to_thread(session.execute_write, tx_func, **kwargs)


# ---------------------------------------------------------------------------
# Pydantic models
# ---------------------------------------------------------------------------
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


# ---------------------------------------------------------------------------
# Transaction functions (used with execute_read / execute_write)
# ---------------------------------------------------------------------------
def _tx_fetch_journalists(tx):
    query = """
    MATCH (j:Journalist)
    OPTIONAL MATCH (j)-[r:WROTE]->(a:Article)
    WITH j, [x IN COLLECT(DISTINCT a) WHERE x IS NOT NULL] as articles,
              [x IN COLLECT(r.sentiment) WHERE x IS NOT NULL] as sentiments
    OPTIONAL MATCH (a:Article)-[:HAS_TOPIC]->(t:Topic)
    WHERE a IN articles
    WITH j, articles, sentiments, COLLECT(DISTINCT CASE WHEN t IS NOT NULL THEN t.name END) as topic_names
    WITH j, articles, sentiments, [name IN topic_names WHERE name IS NOT NULL] as topics
    RETURN j.id as id, j.name as name,
           SIZE(articles) as total_articles,
           CASE WHEN SIZE(sentiments) > 0 THEN
             REDUCE(sum=0.0, x IN sentiments | sum + x) / SIZE(sentiments)
           ELSE 0.0 END as avg_sentiment,
           topics
    ORDER BY total_articles DESC
    """
    return [record for record in tx.run(query)]


def _tx_fetch_journalist_detail(tx, journalist_id: str):
    query = """
    MATCH (j:Journalist {id: $journalist_id})
    OPTIONAL MATCH (j)-[r:WROTE]->(a:Article)
    WITH j, a, r
    // Aggregate all sources per article first
    OPTIONAL MATCH (a)-[:PUBLISHED_IN]->(s:Source)
    WITH j, a, r, COLLECT(DISTINCT s.name) as sources
    OPTIONAL MATCH (a)-[:HAS_TOPIC]->(t:Topic)
    WITH j, a, r, sources, COLLECT(DISTINCT t.name) as topics
    OPTIONAL MATCH (a)-[:MENTIONS]->(e:Entity)
    WITH j, a, r, sources, topics, [x IN COLLECT(DISTINCT {name: e.name, type: e.type}) WHERE x.name IS NOT NULL] as entities
    // Collect articles per journalist, deduplicating by article id and filtering out NULLs
    RETURN j.id as journalist_id, j.name as journalist_name,
           [article IN COLLECT(DISTINCT CASE WHEN a IS NOT NULL THEN {
               id: a.id,
               title: a.title,
               url: a.url,
               date: a.date,
               sentiment: r.sentiment,
               source: [src IN sources WHERE src IS NOT NULL][0],
               journalist_name: j.name,
               topics: topics,
               entities: entities
           } END) WHERE article IS NOT NULL] as articles
    """
    return tx.run(query, journalist_id=journalist_id).single()


def _tx_fetch_articles(tx, limit: int):
    # Critical: limit articles BEFORE expanding relationships, then aggregate
    # all sources/authors/entities into lists so we return ONE row per article.
    query = """
    MATCH (a:Article)
    WITH a ORDER BY a.date DESC LIMIT $limit
    OPTIONAL MATCH (a)-[:PUBLISHED_IN]->(s:Source)
    WITH a, COLLECT(DISTINCT s.name) as sources
    OPTIONAL MATCH (a)-[:HAS_TOPIC]->(t:Topic)
    WITH a, sources, COLLECT(DISTINCT t.name) as topics
    OPTIONAL MATCH (a)-[:MENTIONS]->(e:Entity)
    WITH a, sources, topics, [x IN COLLECT(DISTINCT {name: e.name, type: e.type}) WHERE x.name IS NOT NULL] as entities
    OPTIONAL MATCH (j:Journalist)-[r:WROTE]->(a)
    WITH a, sources, topics, entities,
         COLLECT(DISTINCT CASE WHEN j IS NOT NULL THEN {id: j.id, name: j.name, sentiment: r.sentiment} END) as raw_authors
    RETURN a.id as id, a.title as title, a.url as url, a.date as date,
           [src IN sources WHERE src IS NOT NULL][0] as source,
           topics,
           entities,
           [auth IN raw_authors WHERE auth IS NOT NULL] as authors
    ORDER BY a.date DESC
    """
    return [record for record in tx.run(query, limit=limit)]


def _tx_fetch_article_detail(tx, article_id: str):
    query = """
    MATCH (a:Article {id: $article_id})
    OPTIONAL MATCH (a)-[:PUBLISHED_IN]->(s:Source)
    WITH a, COLLECT(DISTINCT s.name) as sources
    OPTIONAL MATCH (j:Journalist)-[r:WROTE]->(a)
    WITH a, sources, COLLECT(DISTINCT {id: j.id, name: j.name, sentiment: r.sentiment}) as authors
    OPTIONAL MATCH (a)-[:HAS_TOPIC]->(t:Topic)
    WITH a, sources, authors, COLLECT(DISTINCT t.name) as topics
    OPTIONAL MATCH (a)-[:MENTIONS]->(e:Entity)
    WITH a, sources, authors, topics, [x IN COLLECT(DISTINCT {name: e.name, type: e.type}) WHERE x.name IS NOT NULL] as entities
    RETURN a.id as id, a.title as title, a.url as url, a.date as date,
           [src IN sources WHERE src IS NOT NULL][0] as source,
           [auth IN authors WHERE auth IS NOT NULL] as authors,
           topics, entities
    """
    return tx.run(query, article_id=article_id).single()


def _tx_fetch_entity_mentions(tx, entity_name: str):
    # CRITICAL FIX: aggregate all authors and sources into lists per article,
    # so we return ONE row per article instead of one row per (author, source).
    query = """
    MATCH (e:Entity {name: $entity_name})
    OPTIONAL MATCH (a:Article)-[:MENTIONS]->(e)
    WITH a
    OPTIONAL MATCH (j:Journalist)-[r:WROTE]->(a)
    WITH a, COLLECT(DISTINCT {id: j.id, name: j.name, sentiment: r.sentiment}) as authors
    OPTIONAL MATCH (a)-[:PUBLISHED_IN]->(s:Source)
    WITH a, authors, COLLECT(DISTINCT s.name) as sources
    RETURN a.id as id, a.title as title, a.url as url, a.date as date,
           [auth IN authors WHERE auth IS NOT NULL][0].sentiment as sentiment,
           [auth IN authors WHERE auth IS NOT NULL][0].name as journalist_name,
           [auth IN authors WHERE auth IS NOT NULL] as all_authors,
           [src IN sources WHERE src IS NOT NULL][0] as source
    ORDER BY a.date DESC
    """
    return [record for record in tx.run(query, entity_name=entity_name)]


def _tx_fetch_entities(tx):
    query = """
    MATCH (e:Entity)
    OPTIONAL MATCH (e)<-[:MENTIONS]-(a)
    WITH e, COUNT(a) as mentioned_count
    RETURN e.name as name, e.type as type, mentioned_count
    ORDER BY mentioned_count DESC
    """
    return [record for record in tx.run(query)]


def _tx_fetch_topics(tx):
    query = """
    MATCH (t:Topic)
    OPTIONAL MATCH (a:Article)-[:HAS_TOPIC]->(t)
    RETURN t.name as name, COUNT(a) as article_count
    ORDER BY article_count DESC
    """
    return [record for record in tx.run(query)]


def _tx_fetch_topic_articles(tx, topic_name: str):
    # Limit articles before expanding relationships, then aggregate everything
    query = """
    MATCH (t:Topic {name: $topic_name})
    OPTIONAL MATCH (a:Article)-[:HAS_TOPIC]->(t)
    WITH a ORDER BY a.date DESC LIMIT 1000
    OPTIONAL MATCH (a)-[:PUBLISHED_IN]->(s:Source)
    WITH a, COLLECT(DISTINCT s.name) as sources
    OPTIONAL MATCH (a)-[:MENTIONS]->(e:Entity)
    WITH a, sources, [x IN COLLECT(DISTINCT {name: e.name, type: e.type}) WHERE x.name IS NOT NULL] as entities
    OPTIONAL MATCH (j:Journalist)-[r:WROTE]->(a)
    WITH a, sources, entities,
         COLLECT(DISTINCT CASE WHEN j IS NOT NULL THEN {id: j.id, name: j.name, sentiment: r.sentiment} END) as raw_authors
    RETURN a.id as id, a.title as title, a.url as url, a.date as date,
           [src IN sources WHERE src IS NOT NULL][0] as source,
           [$topic_name] as topics, entities,
           [auth IN raw_authors WHERE auth IS NOT NULL] as authors
    ORDER BY a.date DESC
    """
    return [record for record in tx.run(query, topic_name=topic_name)]


def _tx_fetch_stats(tx):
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
    return tx.run(query).single()


def _tx_delete_journalist(tx, journalist_id: str):
    query = """
    MATCH (j:Journalist {id: $journalist_id})
    OPTIONAL MATCH (j)-[:WROTE]->(a:Article)
    WITH j, COLLECT(DISTINCT a) AS articles
    OPTIONAL MATCH (a:Article)-[:MENTIONS]->(e:Entity)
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
    result = tx.run(query, journalist_id=journalist_id)
    summary = result.consume()
    return summary


# ---------------------------------------------------------------------------
# API Endpoints
# ---------------------------------------------------------------------------
@app.get("/api/journalists", response_model=List[JournalistProfile])
async def get_journalists():
    cached = _cache_get("journalists")
    if cached:
        return cached
    records = await _execute_read(_tx_fetch_journalists)
    journalists = []
    for record in records:
        journalists.append(JournalistProfile(
            id=record['id'],
            name=record['name'],
            total_articles=record['total_articles'],
            avg_sentiment=round(record['avg_sentiment'], 2),
            topics=record['topics'] or []
        ))
    _cache_set("journalists", journalists)
    return journalists


@app.get("/api/journalists/{journalist_id}", response_model=Dict[str, Any])
async def get_journalist_detail(journalist_id: str):
    cached = _cache_get(f"journalist:{journalist_id}")
    if cached:
        return cached
    record = await _execute_read(_tx_fetch_journalist_detail, journalist_id=journalist_id)
    if not record:
        raise HTTPException(status_code=404, detail="Journalist not found")
    result = {
        "id": record['journalist_id'],
        "name": record['journalist_name'],
        "articles": record['articles']
    }
    _cache_set(f"journalist:{journalist_id}", result)
    return result


@app.get("/api/articles", response_model=List[ArticleData])
async def get_articles(limit: int = 10000):
    cache_key = f"articles:{limit}"
    cached = _cache_get(cache_key)
    if cached:
        return cached
    records = await _execute_read(_tx_fetch_articles, limit=limit)
    articles = []
    seen_ids = set()
    for record in records:
        article_id = record['id']
        if not article_id or article_id in seen_ids:
            continue
        seen_ids.add(article_id)
        authors = [a for a in (record['authors'] or []) if a and a.get('id')]
        first = authors[0] if authors else None
        articles.append(ArticleData(
            id=article_id,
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
    _cache_set(cache_key, articles)
    return articles


@app.get("/api/articles/{article_id}", response_model=Dict[str, Any])
async def get_article_detail(article_id: str):
    cached = _cache_get(f"article:{article_id}")
    if cached:
        return cached
    record = await _execute_read(_tx_fetch_article_detail, article_id=article_id)
    if not record:
        raise HTTPException(status_code=404, detail="Article not found")
    authors = [a for a in (record['authors'] or []) if a and a.get('id')]
    first = authors[0] if authors else None
    result = {
        "id": record['id'],
        "title": record['title'],
        "url": record['url'],
        "date": record['date'],
        "sentiment": round(first['sentiment'], 2) if first else 0,
        "journalist_name": first['name'] if first else "Unknown",
        "journalist_id": first['id'] if first else "Unknown",
        "source": record['source'] or "Unknown",
        "topics": record['topics'] or [],
        "entities": record['entities'] or [],
        "authors": authors
    }
    _cache_set(f"article:{article_id}", result)
    return result


@app.get("/api/entities/{entity_name}/mentions", response_model=List[Dict[str, Any]])
async def get_entity_mentions(entity_name: str):
    records = await _execute_read(_tx_fetch_entity_mentions, entity_name=entity_name)
    articles = []
    seen_ids = set()
    for record in records:
        article_id = record['id']
        if not article_id or article_id in seen_ids:
            continue
        seen_ids.add(article_id)
        authors = [a for a in (record['all_authors'] or []) if a and a.get('id')]
        first = authors[0] if authors else None
        articles.append({
            "id": article_id,
            "title": record['title'],
            "url": record['url'],
            "date": record['date'],
            "sentiment": round(first['sentiment'], 2) if first else 0,
            "journalist_name": first['name'] if first else "Unknown",
            "journalist_id": first['id'] if first else "Unknown",
            "source": record['source'] or "Unknown",
            "authors": authors
        })
    return articles


@app.get("/api/entities", response_model=List[EntityData])
async def get_entities():
    cached = _cache_get("entities")
    if cached:
        return cached
    records = await _execute_read(_tx_fetch_entities)
    entities = []
    for record in records:
        entities.append(EntityData(
            name=record['name'],
            type=record['type'],
            mentioned_count=record['mentioned_count']
        ))
    _cache_set("entities", entities)
    return entities


@app.get("/api/topics", response_model=List[Dict[str, Any]])
async def get_topics():
    cached = _cache_get("topics")
    if cached:
        return cached
    records = await _execute_read(_tx_fetch_topics)
    topics = []
    for record in records:
        topics.append({"name": record['name'], "article_count": record['article_count']})
    _cache_set("topics", topics)
    return topics


@app.get("/api/topics/{topic_name}/articles", response_model=List[ArticleData])
async def get_topic_articles(topic_name: str):
    cache_key = f"topic_articles:{topic_name}"
    cached = _cache_get(cache_key)
    if cached:
        return cached
    records = await _execute_read(_tx_fetch_topic_articles, topic_name=topic_name)
    articles = []
    seen_ids = set()
    for record in records:
        article_id = record['id']
        if not article_id or article_id in seen_ids:
            continue
        seen_ids.add(article_id)
        authors = [a for a in (record['authors'] or []) if a and a.get('id')]
        first = authors[0] if authors else None
        articles.append(ArticleData(
            id=article_id,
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
    _cache_set(cache_key, articles)
    return articles


@app.get("/api/stats")
async def get_stats():
    cached = _cache_get("stats")
    if cached:
        return cached
    record = await _execute_read(_tx_fetch_stats)
    result = {
        "journalists": record['journalists'],
        "articles": record['articles'],
        "entities": record['entities'],
        "topics": record['topics']
    }
    _cache_set("stats", result)
    return result


@app.delete("/api/journalists/{journalist_id}")
async def delete_journalist(journalist_id: str):
    """Delete a journalist, all their articles, and any orphaned entities."""
    summary = await _execute_write(_tx_delete_journalist, journalist_id=journalist_id)
    if summary.counters.nodes_deleted == 0:
        raise HTTPException(status_code=404, detail="Journalist not found")
    _cache_clear()
    return {"status": "deleted"}


@app.post("/api/clear-cache")
async def clear_cache():
    """Clear the in-memory read cache. Call this after importing new data."""
    _cache_clear()
    logger.info("Cache cleared via API")
    return {"status": "cache_cleared"}


@app.post("/api/upload-csv")
async def upload_csv(file: UploadFile = File(...), clear_existing: bool = False):
    """
    Upload a CSV file and import it into Neo4j via the pipeline.
    
    - **file**: CSV file with columns matching the pipeline schema.
    - **clear_existing**: If true, wipes the database before importing.
    """
    if not file.filename or not file.filename.lower().endswith('.csv'):
        raise HTTPException(status_code=400, detail="Only CSV files are allowed")
    
    # Save uploaded file to a temporary location
    suffix = os.path.splitext(file.filename)[1]
    with tempfile.NamedTemporaryFile(delete=False, suffix=suffix) as tmp:
        shutil.copyfileobj(file.file, tmp)
        tmp_path = tmp.name
    
    try:
        logger.info("Received CSV upload: %s (clear_existing=%s)", file.filename, clear_existing)
        pipeline = JournalistGraphPipeline(NEO4J_URI, NEO4J_USER, NEO4J_PASSWORD)
        pipeline.import_data(tmp_path, clear_existing=clear_existing)
        _cache_clear()
        logger.info("CSV import completed and cache cleared")
        return {
            "status": "imported",
            "filename": file.filename,
            "clear_existing": clear_existing,
        }
    except Exception as e:
        logger.exception("CSV import failed")
        raise HTTPException(status_code=500, detail=f"Import failed: {str(e)}")
    finally:
        try:
            os.unlink(tmp_path)
        except OSError:
            pass


@app.get("/api/download-template")
async def download_template():
    """Download a blank CSV template with the expected column headers."""
    headers = (
        "journalist_id,journalist_name,article_id,article_title,"
        "article_url,article_date,source_name,topic,sentiment_score,entities_json\n"
    )
    return Response(
        content=headers,
        media_type="text/csv",
        headers={"Content-Disposition": "attachment; filename=template.csv"},
    )


@app.get("/api/export-csv")
async def export_csv():
    """Export all current Neo4j data as a CSV file."""
    try:
        import tempfile
        with tempfile.NamedTemporaryFile(mode='w', delete=False, suffix='.csv', encoding='utf-8') as tmp:
            tmp_path = tmp.name
        pipeline = JournalistGraphPipeline(NEO4J_URI, NEO4J_USER, NEO4J_PASSWORD)
        pipeline.export_data(tmp_path)
        with open(tmp_path, 'r', encoding='utf-8') as f:
            content = f.read()
        os.unlink(tmp_path)
        return Response(
            content=content,
            media_type="text/csv",
            headers={"Content-Disposition": "attachment; filename=exported_data.csv"},
        )
    except Exception as e:
        logger.exception("CSV export failed")
        raise HTTPException(status_code=500, detail=f"Export failed: {str(e)}")


# Global SSE progress queue
_sse_queue = asyncio.Queue()

async def sse_event_generator():
    """Yield SSE events from the progress queue."""
    while True:
        try:
            msg = await asyncio.wait_for(_sse_queue.get(), timeout=30.0)
            if msg == "DONE":
                yield f"data: {msg}\n\n"
                break
            yield f"data: {msg}\n\n"
        except asyncio.TimeoutError:
            yield f"data: {{'status':'timeout'}}\n\n"
            break


@app.get("/api/upload-progress")
async def upload_progress():
    """Stream Server-Sent Events for CSV import progress."""
    return StreamingResponse(
        sse_event_generator(),
        media_type="text/event-stream",
        headers={"Cache-Control": "no-cache", "Connection": "keep-alive"},
    )


@app.on_event("shutdown")
async def shutdown_event():
    driver.close()


if __name__ == "__main__":
    import uvicorn
    uvicorn.run(app, host="0.0.0.0", port=8000)
