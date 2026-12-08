<div align="center">
  <img src="assets/banner.svg" width="100%" alt="Journalist Intelligence Graph — media intelligence and graph analytics" />
  <br />
  <a href="https://www.python.org/"><img src="https://img.shields.io/badge/Python-3776AB?style=flat-square&logo=python&logoColor=white" alt="Python" /></a>
  <a href="https://fastapi.tiangolo.com/"><img src="https://img.shields.io/badge/FastAPI-009688?style=flat-square&logo=fastapi&logoColor=white" alt="FastAPI" /></a>
  <a href="https://flutter.dev/"><img src="https://img.shields.io/badge/Flutter_Web-02569B?style=flat-square&logo=flutter&logoColor=white" alt="Flutter Web" /></a>
  <a href="https://dart.dev/"><img src="https://img.shields.io/badge/Dart-0175C2?style=flat-square&logo=dart&logoColor=white" alt="Dart" /></a>
  <a href="https://neo4j.com/"><img src="https://img.shields.io/badge/Neo4j-4581C3?style=flat-square&logo=neo4j&logoColor=white" alt="Neo4j" /></a>
  <img src="https://img.shields.io/badge/Status-MVP-8B5CF6?style=flat-square" alt="MVP" />
  <p><b>A web application for exploring relationships between journalists, articles, topics and entities.</b></p>
  <p><a href="#overview">Overview</a> · <a href="#features">Features</a> · <a href="#architecture">Architecture</a> · <a href="#getting-started">Getting Started</a> · <a href="#api-reference">API</a></p>
</div>

---

## Overview

**Journalist Intelligence Graph** is a standalone full-stack MVP built to make connected media data easier to explore. Instead of manually searching through individual articles, users can inspect aggregated journalist profiles, discover related topics and entities, and navigate their connections through an interactive graph.

The application takes preprocessed article metadata from CSV files, transforms it into a Neo4j graph, and exposes the data through a FastAPI backend. A responsive Flutter Web interface provides searchable views, linked detail panels and interactive network visualization.

<p align="center">
  <img src="assets/screenshots/graph.png" width="100%" alt="Graph explorer with color-coded nodes and selected journalist details" />
  <br />
  <sub>Interactive graph explorer — screenshot from the project documentation, using illustrative article data.</sub>
</p>

## Features

| Feature | Description |
| --- | --- |
| Journalist profiles | Browse aggregated profiles with article counts, average sentiment scores and topics. |
| Interactive graph | Explore connected nodes with zoom, pan, filters and highlighted relationships. |
| Linked detail views | Navigate between journalists, articles, mentioned entities and topics. |
| CSV data management | Import preprocessed metadata, download a CSV template and export connected data. |
| Incremental imports | Normalize identifiers and merge records using Cypher; optionally replace the database contents. |
| Responsive interface | Browser-based navigation with desktop sidebar and mobile drawer. |
| Data refresh | Periodic refresh of application data and invalidation of the backend cache after imports. |

## Application screenshots

<table>
  <tr>
    <td width="50%" align="center"><a href="assets/screenshots/journalists.png"><img src="assets/screenshots/journalists.png" width="100%" alt="Journalist profile cards" /></a><br /><b>Journalist profiles</b><br /><sub>Search, sorting and profile summaries</sub></td>
    <td width="50%" align="center"><a href="assets/screenshots/detail.png"><img src="assets/screenshots/detail.png" width="100%" alt="Journalist detail overlay" /></a><br /><b>Profile details</b><br /><sub>Related articles, topics and sentiment</sub></td>
  </tr>
  <tr>
    <td colspan="2" align="center"><a href="assets/screenshots/import.png"><img src="assets/screenshots/import.png" width="85%" alt="CSV import and export screen" /></a><br /><b>Data pipeline interface</b><br /><sub>Upload CSV files, download the template or export data</sub></td>
  </tr>
</table>

## Architecture

<p align="center"><img src="assets/architecture.svg" width="100%" alt="Three-layer architecture: Flutter Web, FastAPI with cache and threaded database helpers, Neo4j and Python CSV pipeline" /></p>

| Layer | Responsibility |
| --- | --- |
| Presentation | Flutter Web / Dart — UI, local graph rendering, navigation and HTTP requests. |
| Application | FastAPI / Python — API endpoints, data retrieval, import and export coordination. |
| Persistence | Neo4j / Cypher — graph nodes, relationships and database queries over Bolt. |

Frequently requested read results are cached in memory for 30 seconds. Database read/write helpers use `asyncio.to_thread` to execute blocking driver operations. The Flutter graph is assembled and rendered client-side from the data retrieved through the REST API.

## Graph data model

<p align="center"><img src="assets/data-model.svg" width="100%" alt="Journalist WROTE Article; Article PUBLISHED_IN Source, HAS_TOPIC Topic and MENTIONS Entity" /></p>

The five node labels are `Journalist`, `Article`, `Source`, `Topic` and `Entity`. The `WROTE` relationship stores the publication date and sentiment score. Articles are matched by `article_id` rather than by their URL, allowing one article to be linked to multiple authors.

## Data import workflow

<p align="center"><img src="assets/import-flow.svg" width="100%" alt="CSV validation, normalization, graph upsert and cache refresh" /></p>

The import pipeline validates the CSV header, normalizes journalist and article IDs, parses entity metadata and uses Cypher `MERGE` to create or match nodes and relationships. It accepts both JSON entity lists and the simplified `Name|Type;Name|Type` format. Existing records can be merged incrementally; replacing the entire graph is optional.

The input already contains entity labels and sentiment scores. This MVP does **not** perform article scraping, named-entity recognition or sentiment inference on raw text.

<details>
<summary><b>Required CSV columns and example</b></summary>

```csv
journalist_id,journalist_name,article_id,article_title,article_url,article_date,source_name,topic,sentiment_score,entities_json
J001,Demo Author,A001,Example article,https://example.com/article1,2024-01-15,Example News,Technology,0.65,Example Organization|Organization
```

A sample file, [`articles_data.csv`](articles_data.csv), is included in the repository. Treat it as illustrative data rather than verified real-world journalist profiles.

</details>

## Project structure

```text
Journalist-Intelligence-Graph/
├── main.py                 # FastAPI backend and queries
├── pipeline.py             # CSV import and export pipeline
├── requirements.txt        # Python dependencies
├── .env.example            # Neo4j configuration template
├── articles_data.csv       # Example article metadata
├── frontend/
│   ├── pubspec.yaml        # Flutter dependencies
│   └── lib/
│       ├── app.dart        # Application shell and navigation
│       ├── models/         # Client-side data models
│       ├── pages/          # Application views
│       ├── services/       # API and data services
│       ├── state/          # Graph state and calculations
│       └── widgets/        # Reusable UI components
├── assets/                 # README graphics and screenshots
└── README.md
```

## Getting started

### Prerequisites

- Python 3.11 (recommended for the pinned Python dependencies)
- Flutter SDK with Dart 3.x and Chrome for web development
- A running Neo4j 5.x instance with Bolt enabled
- Git

The commands below assume a local development environment and an empty, dedicated Neo4j database.

### 1. Clone the repository

```bash
git clone https://github.com/Noober123321/Journalist-Intelligence-Graph.git
cd Journalist-Intelligence-Graph
```

### 2. Install backend dependencies

Run from the repository root — there is no separate backend directory.

**Windows (PowerShell)**

```powershell
py -3.11 -m venv .venv
.\.venv\Scripts\Activate.ps1
python -m pip install -r requirements.txt python-multipart
```

**macOS / Linux**

```bash
python3.11 -m venv .venv
source .venv/bin/activate
python -m pip install -r requirements.txt python-multipart
```

`python-multipart` is required by FastAPI's file-upload endpoint and is not currently listed in the repository's requirements file.

### 3. Configure the database

Start Neo4j and set the following environment variables in the same terminal that will start the backend. Replace the sample password with the password configured for your development database.

**Windows (PowerShell)**

```powershell
$env:NEO4J_URI = "bolt://localhost:7687"
$env:NEO4J_USER = "neo4j"
$env:NEO4J_PASSWORD = "your_actual_password"
```

**macOS / Linux**

```bash
export NEO4J_URI='bolt://localhost:7687'
export NEO4J_USER='neo4j'
export NEO4J_PASSWORD='your_actual_password'
```

The variable names are also listed in `.env.example`. The current Python code reads the process environment directly; merely copying the example file to `.env` does not load it automatically. Never commit actual credentials.

### 4. Start the backend

In the same terminal, from the repository root:

```bash
python -m uvicorn main:app --host 127.0.0.1 --port 8000
```

Open [http://localhost:8000/docs](http://localhost:8000/docs) for the interactive Swagger UI.

### 5. Start the frontend

Open a second terminal in the repository root:

```bash
cd frontend
flutter pub get
flutter run -d chrome
```

The frontend is configured to connect to `http://localhost:8000`. Keep the backend running while using the application.

### 6. Load example data

Open **Load Article Data** in the application, select `articles_data.csv` and start the import. Then open **Journalist Profiles** or **Graph** to explore the dataset.

Alternatively, in a terminal with the Python environment activated and the database variables set, run from the repository root:

```bash
python pipeline.py --file articles_data.csv
```

> [!WARNING]
> The optional `--clear` argument and the UI's clear-before-import option delete all nodes and relationships in the connected Neo4j database. Use a disposable development database. The current backend is a local MVP without authentication and must not be exposed publicly as-is.

## API reference

Selected routes from `main.py`:

| Method | Endpoint | Purpose |
| --- | --- | --- |
| GET | `/api/journalists` | Journalist profiles and aggregated statistics |
| GET | `/api/journalists/{journalist_id}` | Journalist details and associated articles |
| GET | `/api/articles` | Article list and linked metadata |
| GET | `/api/articles/{article_id}` | Individual article details |
| GET | `/api/entities` | Mentioned entities and counts |
| GET | `/api/entities/{entity_name}/mentions` | Articles mentioning an entity |
| GET | `/api/topics` | Topics and article counts |
| GET | `/api/topics/{topic_name}/articles` | Articles for a topic |
| GET | `/api/stats` | Graph record counts |
| POST | `/api/upload-csv` | Import a multipart CSV file; optional `clear_existing` query parameter |
| GET | `/api/download-template` | Download the CSV header template |
| GET | `/api/export-csv` | Export graph data as CSV |
| POST | `/api/clear-cache` | Invalidate the read cache |

See the generated OpenAPI documentation at `/docs` for the complete registered API.

## Testing & project scope

The original project documentation records manual checks of CSV import and error handling, API responses, search and filtering, detail views, graph interaction and responsive navigation in Chrome, Firefox and Edge. These are historical project checks, not a claim of automated test coverage or a fresh verification of this repository.

The application was created as an individual vocational final project within an 80-hour scope. It covers the data-import workflow, graph modeling, backend API and browser interface. A direct production data connection and native NLP processing remain outside the scope of this MVP.

---

<div align="center">
  <sub>Journalist Intelligence Graph · Full-stack application · 2026</sub>
</div>
