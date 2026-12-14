"""Imported first by the CLIs: re-executes the current command with the toolkit venv
(~/.venvs/chaleur-audio: numpy, scipy, mido, pedalboard) when the running python
lacks those packages, then puts tools/music on sys.path."""
import os
import sys

VENV = os.path.expanduser("~/.venvs/chaleur-audio")
try:
    import mido, pedalboard, scipy  # noqa: F401,E401
except ImportError:
    if os.path.exists(VENV) and os.path.realpath(sys.prefix) != os.path.realpath(VENV):
        py = os.path.join(VENV, "bin", "python")
        os.execv(py, [py] + sys.argv)
    raise
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
