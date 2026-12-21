"""runtests.py takes -q, as the sister addons' runners do.

    python tools/test_runtests.py

-q on its own used to be read as a suite's name, and the run stopped with
"no test files found".
"""

import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import runtests  # noqa: E402


def main() -> int:
    # One suite stands in for all of them, so the check stays quick.
    one = [path for path in runtests.test_files() if path.endswith("test_food.lua")]
    runtests.test_files = lambda: one
    for args, want in ((["-q"], 0), (["-q", "food"], 0), (["-q", "nosuchsuite"], 1)):
        sys.argv = ["runtests.py"] + args
        got = runtests.main()
        if got != want:
            print("runtests.py %s: exit code %s, not %s" % (" ".join(args), got, want))
            return 1
    print("test runner: -q works")
    return 0


if __name__ == "__main__":
    sys.exit(main())
