#!/bin/bash
# peticiones_gpt4all.sh - versión 1 (06/12/26)
# Peticiones a chat de gpt4all

curl -s http://127.0.0.1:4891/v1/models | python3 -m json.tool | grep id

sleep(10)

curl -X POST http://127.0.0.1:4891/v1/chat/completions \
     -H "Content-Type: application/json" \
     -d '{"model": "Llama-3.2-1B-Instruct-Q4_0","messages": [{"role": "user",
            "content": "Explica brevemente qué es un servidor LLM."} ],
   	    "max_tokens": 150, "stream": false}'
