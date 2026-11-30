# ELK Search Logs Pipeline

![Elasticsearch](https://img.shields.io/badge/Elasticsearch-8.15.3-005571?logo=elasticsearch&logoColor=white)
![Logstash](https://img.shields.io/badge/Logstash-8.15.3-005571?logo=logstash&logoColor=white)
![Kibana](https://img.shields.io/badge/Kibana-8.15.3-005571?logo=kibana&logoColor=white)
![Docker Compose](https://img.shields.io/badge/Docker_Compose-Enabled-2496ED?logo=docker&logoColor=white)

A containerized **ELK Stack** data engineering pipeline built on a **3-node Elasticsearch cluster** to ingest, validate, normalize, deduplicate, and visualize search service logs (`18,186` raw JSONL records) with strict schema enforcement and dead-letter error routing.

![Kibana Search Logs Analytics Dashboard](docs/dashboard.png)

---

## Architecture

1. **Elasticsearch (3-Node Cluster — `es01`, `es02`, `es03`):**
   - Multi-node cluster configuration with automated peer discovery (`discovery.seed_hosts`) and replica allocation achieving `green` cluster health.
   - Pre-provisioned indices enforcing `"dynamic": "strict"` and `"coerce": false` on numeric fields to eliminate silent schema drift and implicit type casting.
2. **Logstash (One-Time Batch ETL):**
   - Runs under an isolated Docker Compose profile (`profiles: ["ingest"]`) in `read` mode so ingestion executes only after strict index mappings are initialized.
   - Parses mixed timestamp formats into UTC `@timestamp`, validates data types and numeric bounds via Ruby, normalizes categorical fields (`city`, `platform`), deduplicates records using deterministic `request_id` document IDs, and routes malformed events to a dedicated error index.
3. **Kibana (Analytics & Observability):**
   - Configured with a `search-logs-clean` Data View and a 4-panel Lens dashboard monitoring total traffic, P90 response latency, geographic search distribution, and 10-minute request trends.

---

## Repository Structure

```text
elk-search-logs-pipeline/
├── data/
│   └── search_logs.jsonl          # Raw search service logs (18,186 JSONL lines)
├── docs/
│   ├── dashboard.png              # Kibana dashboard screenshot
│   └── elk-search-logs-report.pdf # Technical report (Persian)
├── elasticsearch/
│   └── init_indices.sh            # Strict mapping initialization script
├── kibana/
│   └── dashboard.ndjson           # Exported Kibana dashboard & Data View
├── logstash/
│   └── pipeline/
│       └── logstash.conf          # Parsing, validation, normalization & routing pipeline
├── .gitignore
├── docker-compose.yml             # 3-node Elasticsearch + Kibana + one-time Logstash
└── README.md
```

---

## Data Quality & Ingestion Breakdown

Before indexing, Logstash inspects every record against structural, type, and domain rules. Valid HTTP operational errors (`400`, `500`, `503`, `504`) are preserved in `search-logs-clean`, while corrupted or schema-violating records are isolated in `search-logs-errors` with explicit `error_reason` tags.

| Target Index / Error Category | Records | Share | Resolution & Rule Applied |
| :--- | :---: | :---: | :--- |
| **`search-logs-clean`** | **17,908** | **98.47%** | Validated, normalized, deduplicated records (`177` duplicate `request_id` updates merged) |
| **`search-logs-errors`** — `invalid_type_response_ms` | **67** | **0.37%** | Non-integer or string values in `response_ms` (e.g., `"N/A"`, `""`, `"110"`) |
| **`search-logs-errors`** — `negative_value_response_ms` | **16** | **0.09%** | Negative latency values (`response_ms < 0`) |
| **`search-logs-errors`** — `negative_value_results_count` | **12** | **0.07%** | Negative search hit counts (`results_count < 0`) |
| **`search-logs-errors`** — `invalid_json` | **6** | **0.03%** | Truncated or malformed JSON lines caught via `_jsonparsefailure` |
| **Total Input Lines Processed** | **18,186** | **100%** | **0 mapping rejections** |

### Transformations Applied
- **Timestamp Standardization:** Parses both `yyyy-MM-dd HH:mm:ss` and `dd/MM/yyyy HH:mm:ss` formats into ISO-8601 UTC `@timestamp`.
- **Categorical Normalization:** Applies `strip` and `lowercase` on `city` and `platform` (e.g., `"QOM"`, `" qom "`, `"Tehran"`, `"Shiraz"`, `"Android"`) to prevent fragmented aggregations.
- **Deduplication:** Sets `document_id => "%{request_id}"` in the Elasticsearch output plugin to guarantee idempotent writes.

---

## Quick Start

### 1. Clone the Repository
```bash
git clone [https://github.com/nikanmafakheri/elk-search-logs-pipeline.git](https://github.com/nikanmafakheri/elk-search-logs-pipeline.git)
cd elk-search-logs-pipeline
```

### 2. Configure Virtual Memory (Linux)
```bash
sudo sysctl -w vm.max_map_count=262144
```

### 3. Start the 3-Node Elasticsearch Cluster & Kibana
```bash
docker compose up -d
```

Verify all 3 nodes are online and cluster health is `green`:
```bash
curl -s http://localhost:9200/_cluster/health?pretty
curl -s http://localhost:9200/_cat/nodes?v
```

### 4. Initialize Strict-Mapped Indices
```bash
chmod +x elasticsearch/init_indices.sh
./elasticsearch/init_indices.sh
```

### 5. Run the One-Time Logstash Ingestion Job
```bash
docker compose --profile ingest run --rm logstash
```

Verify document counts and error aggregations:
```bash
curl -s "http://localhost:9200/_cat/indices/search-logs-*?v"
```

### 6. Import the Kibana Dashboard
1. Open Kibana at `http://localhost:5601`.
2. Navigate to **Management → Stack Management → Saved Objects → Import**.
3. Select `kibana/dashboard.ndjson` (with **Automatically overwrite conflicts** enabled) and click **Import**.
4. Open **Analytics → Dashboards → Search Logs Analytics** and set the time range to **`2026-11-03 00:00:00` – `2026-11-04 04:00:00`**.

---

## Dashboard Panels

| Panel | Visualization | Configuration |
| :--- | :--- | :--- |
| **Total Requests** | Metric Card | `Count` of unique clean records (`17,908`) |
| **P90 Response Time** | Metric Card | `90th Percentile` of `response_ms` |
| **Search Distribution by City** | Pie Chart | Slice by Top 10 `city` values, sized by `Count` |
| **Requests Trend (10m Windows)** | Line Chart | X-axis: `@timestamp` (`10m` interval), Y-axis: `Count` |
