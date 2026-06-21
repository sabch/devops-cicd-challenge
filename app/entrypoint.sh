#!/bin/sh
set -e

# Name shown on the page — override at runtime with: -e CANDIDATE_NAME="Your Name"
NAME="${CANDIDATE_NAME:-YourName}"

# Date the container started — proves a fresh build/deploy ran
PAGE_DATE=$(date +"%Y-%m-%d %H:%M:%S")

sed "s/__NAME__/$NAME/; s/__DATE__/$PAGE_DATE/" \
  /usr/share/nginx/html/index.html.template > /usr/share/nginx/html/index.html

exec nginx -g 'daemon off;'
