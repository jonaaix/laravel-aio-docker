#!/bin/bash

app=("$@")
[ ${#app[@]} -gt 0 ] || app=(/app/app)

# Laravel for Rust documents schedule:work only for its dev CLI, so the image runs schedule:run every minute itself.
while true; do
   sleep $((60 - $(date +%s) % 60))
   "${app[@]}" schedule:run &
done
