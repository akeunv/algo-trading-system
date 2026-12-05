"""Prints the strategy names of each strategy file, for the start check of Start_Pipeline.ps1.

Usage: python -I strategy_names.py <file> [<file> ...]

The output is one JSON object with the given paths as keys. Each value is {"names": [...]}, with the
top-level keys whose values are tables, or {"error": "..."} when the file cannot be read.
"""

import json
import sys
import tomllib


def names_of(path: str) -> dict[str, object]:
    try:
        with open(path, "rb") as file:
            table = tomllib.load(file)
    except (OSError, ValueError) as error:  # ValueError covers TOMLDecodeError and UnicodeDecodeError
        return {"error": str(error)}

    return {"names": [name for name, value in table.items() if isinstance(value, dict)]}


if __name__ == "__main__":
    print(json.dumps({path: names_of(path) for path in sys.argv[1:]}))
