#!/usr/bin/env python3
"""Append one stage's model, effort, and token count to the private run log."""

from __future__ import annotations

import argparse
import sys
from pathlib import Path

from onu_review_lib import append_jsonl, now_iso, store_for


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description="Log model, effort, and tokens")
    parser.add_argument("--repo", type=Path)
    parser.add_argument("--store", type=Path)
    parser.add_argument("--review-id", required=True)
    parser.add_argument("--stage", required=True)
    parser.add_argument("--model", default="")
    parser.add_argument("--effort", default="")
    parser.add_argument("--tokens", type=int, default=0)
    parser.add_argument("--input-tokens", type=int)
    parser.add_argument("--output-tokens", type=int)
    args = parser.parse_args(argv)
    root = args.store or store_for(args.repo)
    row = {
        "ts": now_iso(),
        "review_id": args.review_id,
        "stage": args.stage,
        "model": args.model,
        "effort": args.effort,
        "tokens": args.tokens,
    }
    if args.input_tokens is not None:
        row["input_tokens"] = args.input_tokens
    if args.output_tokens is not None:
        row["output_tokens"] = args.output_tokens
    append_jsonl(root / "runs.jsonl", row)
    print(f"logged {args.stage} tokens={args.tokens} model={args.model or '-'} effort={args.effort or '-'}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
