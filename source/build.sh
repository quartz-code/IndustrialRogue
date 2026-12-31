#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
case "${1:-all}" in
  all|video)
    bash make
    bash reel 0 431 & a=$!
    bash reel 432 863 & b=$!
    wait "$a"
    wait "$b"
    if [ "${1:-all}" == video ]; then exit; fi
    python3 title/render.py
    bash encode
    bash qc
    ;;
  draft) bash make && bash preview ;;
  title) python3 title/render.py ;;
  cards) bash cards && python3 title/render.py --proof ;;
  audio) python3 sound/mix.py --stems ;;
  encode) bash encode ;;
  qc) bash qc ;;
  *) echo 'bash build.sh [all|video|draft|cards|title|audio|encode|qc]' >&2; exit 2 ;;
esac
