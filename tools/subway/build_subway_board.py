"""Builds core/subway_board.gd from the MTA's free GTFS subway schedule.

Usage (needs Python 3 with numpy):
    curl -LO https://rrgtfsfeeds.s3.amazonaws.com/gtfs_subway.zip
    mkdir gtfs && unzip gtfs_subway.zip -d gtfs
    python3 tools/subway/build_subway_board.py gtfs

Steps: gen.py merges stations into complexes and drops express skips, layout.py rotates the map and
relaxes it so dense areas spread out, emit.py picks the stops and routes, write_gd.py writes the board
and its tickets. The output is deterministic for the same GTFS data.
"""
import os, subprocess, sys, tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, '..', '..', 'core', 'subway_board.gd')
MAX_TICKET_COST = '16'
UNIT = '40'


def main() -> None:
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    gtfs = sys.argv[1]
    with tempfile.TemporaryDirectory() as tmp:
        layout, board = os.path.join(tmp, 'layout.pkl'), os.path.join(tmp, 'board.pkl')
        run = lambda script, *args: subprocess.run([sys.executable, os.path.join(HERE, script), *args], check=True,
            env=dict(os.environ, PYTHONHASHSEED='0'))  # set order decides ties, so pin it for a repeatable board
        run('layout.py', gtfs, layout)
        run('emit.py', gtfs, layout, UNIT, board)
        run('write_gd.py', os.path.normpath(OUT), MAX_TICKET_COST, board)


if __name__ == '__main__':
    main()
