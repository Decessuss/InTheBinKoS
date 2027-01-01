"""0.7.2 validation: protocol v2 and raid-free UI. Legacy v1/raid tests retained for history."""
import runpy
from pathlib import Path
runpy.run_path(str(Path(__file__).resolve().parent / 'test_no_raid.py'))
