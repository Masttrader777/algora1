#!/bin/bash
# Starts Algora on port 5000 if it is not already running.
if ! curl -s -o /dev/null http://127.0.0.1:5000; then
  nohup uv run app.py > algora.log 2>&1 &
  echo "Algora is starting. Open the Ports tab and click the globe next to port 5000."
fi
