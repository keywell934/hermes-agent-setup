     1|#!/usr/bin/env python3
     2|"""
     3|Batch Agent Runner
     4|
     5|This module provides parallel batch processing capabilities for running the agent
     6|across multiple prompts from a dataset. It includes:
     7|- Dataset loading and batching
     8|- Parallel batch processing with multiprocessing
     9|- Checkpointing for fault tolerance and resumption
    10|- Trajectory saving in the proper format (from/value pairs)
    11|- Tool usage statistics aggregation across all batches
    12|
    13|Usage:
    14|    python batch_runner.py --dataset_file=data.jsonl --batch_size=10 --run_name=my_run
    15|    
    16|    # Resume an interrupted run
    17|    python batch_runner.py --dataset_file=data.jsonl --batch_size=10 --run_name=my_run --resume
    18|    
    19|    # Use a specific toolset distribution
    20|    python batch_runner.py --dataset_file=data.jsonl --batch_size=10 --run_name=my_run --distribution=image_gen
    21|"""
    22|
    23|# IMPORTANT: hermes_bootstrap must be the very first import — UTF-8 stdio
    24|# on Windows.  No-op on POSIX.  See hermes_bootstrap.py for full rationale.
    25|try:
    26|    import hermes_bootstrap  # noqa: F401
    27|except ModuleNotFoundError:
    28|    # Graceful fallback when hermes_bootstrap isn't registered in the venv
    29|    # yet — happens during partial ``hermes update`` where git-reset landed
    30|    # new code but ``uv pip install -e .`` didn't finish.  Missing bootstrap
    31|    # means UTF-8 stdio setup is skipped on Windows; POSIX is unaffected.
    32|    pass
    33|
    34|import json
    35|import logging
    36|import os
    37|import time
    38|from pathlib import Path
    39|from typing import List, Dict, Any, Optional, Tuple
    40|from datetime import datetime
    41|from multiprocessing import Pool, Lock
    42|import traceback
    43|from rich.progress import Progress, SpinnerColumn, BarColumn, TextColumn, TimeRemainingColumn, MofNCompleteColumn
    44|from rich.console import Console
    45|
    46|logger = logging.getLogger(__name__)
    47|import fire
    48|
    49|from run_agent import AIAgent
    50|from toolset_distributions import (
    51|