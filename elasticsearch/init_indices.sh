#!/usr/bin/env bash
set -euo pipefail

ES_URL="${ES_URL:-http://localhost:9200}"

curl -fsS -X PUT "$ES_URL/search-logs-clean" \
  -H "Content-Type: application/json" \
  -d '{
  "settings": {
    "number_of_shards": 1,
    "number_of_replicas": 1
  },
  "mappings": {
    "dynamic": "strict",
    "properties": {
      "@timestamp":    { "type": "date" },
      "request_id":    { "type": "keyword" },
      "user_id":       { "type": "keyword" },
      "city":          { "type": "keyword" },
      "platform":      { "type": "keyword" },
      "app_version":   { "type": "keyword" },
      "query": {
        "type": "text",
        "fields": { "keyword": { "type": "keyword" } }
      },
      "results_count": { "type": "integer", "coerce": false },
      "status":        { "type": "integer", "coerce": false },
      "response_ms":   { "type": "integer", "coerce": false }
    }
  }
}'

echo ""

curl -fsS -X PUT "$ES_URL/search-logs-errors" \
  -H "Content-Type: application/json" \
  -d '{
  "settings": {
    "number_of_shards": 1,
    "number_of_replicas": 1
  },
  "mappings": {
    "dynamic": "strict",
    "properties": {
      "@timestamp":   { "type": "date" },
      "raw_message":  { "type": "text" },
      "error_reason": { "type": "keyword" },
      "tags":         { "type": "keyword" }
    }
  }
}'

echo ""
