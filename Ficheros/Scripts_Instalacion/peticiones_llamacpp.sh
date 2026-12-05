#!/bin/bash
# peticiones.sh - versión 1 (05/12/26)
# Peticiones a llama-server

curl -s http://127.0.0.1:9931/v1/models | python3 -m json.tool | grep id

curl -X POST http://127.0.0.1:9931/v1/chat/completions \
     -H "Content-Type: application/json" \
     -d '{"model": "Llama-3.2-1B-Instruct-Q4_0","messages": [{"role": "user",
            "content": "Explica brevemente qué es un servidor LLM."} ],
   	    "max_tokens": 150, "stream": false}'
