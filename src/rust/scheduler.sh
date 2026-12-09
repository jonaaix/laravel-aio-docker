#!/bin/bash

# Laravel for Rust documents schedule:work only for its dev CLI, so the image runs schedule:run every minute itself.
while true; do
   sleep $((60 - $(date +%s) % 60))
   /app/app schedule:run &
done
