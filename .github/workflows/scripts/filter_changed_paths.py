#!/usr/bin/env python3
# Copyright 2026, the Chromium project authors.  Please see the AUTHORS file
# for details. All rights reserved. Use of this source code is governed by a
# BSD-style license that can be found in the LICENSE file.
"""Evaluates dorny/paths-filter-style glob rules using git diff (stdlib only)."""

from __future__ import annotations

import os
import re
import subprocess
import sys


def parse_filters(raw: str) -> dict[str, list[str]]:
  """Parses a YAML mapping of filter name -> list of globs (with &/* anchors)."""
  anchors: dict[str, list[str]] = {}
  filters: dict[str, list[str]] = {}
  current_key: str | None = None
  current_anchor: str | None = None

  for raw_line in raw.splitlines():
    line = raw_line.split('#', 1)[0].rstrip()
    if not line.strip():
      continue
    if not line.startswith((' ', '\t')):
      m = re.match(r'^([A-Za-z0-9_-]+):\s*(?:&([A-Za-z0-9_-]+))?\s*$', line)
      if not m:
        raise ValueError(f'Unsupported filter header line: {raw_line!r}')
      current_key = m.group(1)
      current_anchor = m.group(2)
      items: list[str] = []
      filters[current_key] = items
      if current_anchor:
        anchors[current_anchor] = items
      continue

    if current_key is None:
      raise ValueError(f'List item before filter key: {raw_line!r}')
    stripped = line.lstrip()
    if not stripped.startswith('- '):
      raise ValueError(f'Unsupported filter entry: {raw_line!r}')
    value = stripped[2:].strip()
    if value.startswith('*'):
      alias = value[1:]
      if alias not in anchors:
        raise ValueError(f'Unknown YAML alias *{alias}')
      filters[current_key].extend(anchors[alias])
    else:
      if (len(value) >= 2 and value[0] == value[-1] and value[0] in ("'", '"')):
        value = value[1:-1]
      filters[current_key].append(value)

  return filters


def glob_to_regex(pattern: str) -> re.Pattern[str]:
  """Converts a POSIX path glob (supporting **, *, ?) into a regex."""
  i = 0
  n = len(pattern)
  out = ['^']
  while i < n:
    ch = pattern[i]
    if ch == '*':
      if i + 1 < n and pattern[i + 1] == '*':
        if i + 2 < n and pattern[i + 2] == '/':
          out.append('(?:.*/)?')
          i += 3
        else:
          out.append('.*')
          i += 2
      else:
        out.append('[^/]*')
        i += 1
    elif ch == '?':
      out.append('[^/]')
      i += 1
    else:
      out.append(re.escape(ch))
      i += 1
  out.append('$')
  return re.compile(''.join(out))


def changed_files(base_ref: str) -> list[str] | None:
  """Returns files changed between origin/<base_ref> and HEAD, or None on error."""
  if not base_ref:
    return None
  target = f'origin/{base_ref}'
  probe = subprocess.run(
      ['git', 'rev-parse', '--verify', target],
      capture_output=True,
      text=True,
      check=False,
  )
  if probe.returncode != 0:
    return None
  diff = subprocess.run(
      ['git', 'diff', '-z', '--name-only', '--no-renames', f'{target}...HEAD'],
      capture_output=True,
      encoding='utf-8',
      errors='surrogateescape',
      check=False,
  )
  if diff.returncode != 0:
    return None
  return [path for path in diff.stdout.split('\0') if path]


def main() -> int:
  raw_filters = os.environ.get('PATH_FILTERS', '')
  if not raw_filters.strip():
    print('PATH_FILTERS environment variable is required.', file=sys.stderr)
    return 1

  filters = parse_filters(raw_filters)
  base_ref = os.environ.get('BASE_REF', '').strip()
  files = changed_files(base_ref)
  if files is None:
    reason = f'origin/{base_ref}' if base_ref else 'unset BASE_REF'
    print(
        f'::warning::Could not resolve git diff against {reason}; '
        'defaulting all path filters to true.'
    )
  else:
    print(f'Evaluated {len(files)} changed file(s) against origin/{base_ref}.')

  output_path = os.environ.get('GITHUB_OUTPUT')
  lines: list[str] = []
  for name, patterns in filters.items():
    if files is None:
      matched = True
    else:
      compiled = [glob_to_regex(p) for p in patterns]
      matched = any(rx.match(path) for path in files for rx in compiled)
    val = 'true' if matched else 'false'
    lines.append(f'{name}={val}')
    print(f'{name}: {val}')

  if output_path:
    with open(output_path, 'a', encoding='utf-8') as out_f:
      for line in lines:
        out_f.write(f'{line}\n')
  return 0


if __name__ == '__main__':
  raise SystemExit(main())
