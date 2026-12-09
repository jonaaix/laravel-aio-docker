#!/bin/bash

[ "$SKIP_LARAVEL_BOOT" = "true" ] && exit 0

# Any answer below 500 counts: not every app has /up, and a 404 still proves the server responds.
status=$(curl -s -o /dev/null --max-time 5 -w '%{http_code}' "http://127.0.0.1:${HTTP_PORT:-8000}/up")
[ "$status" -ge 200 ] && [ "$status" -lt 500 ]
