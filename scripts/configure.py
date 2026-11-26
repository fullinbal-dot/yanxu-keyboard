#!/usr/bin/env python3
"""Write the local Xcode build settings shared by the app and both extensions."""
import argparse
from pathlib import Path
import re

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('--bundle-id', help='Unique base identifier, e.g. com.yourname.logos')
parser.add_argument('--team', help='Your Apple development Team ID (not a password)')
parser.add_argument('--app-group', help='Defaults to group.<bundle-id>.shared')
parser.add_argument('--url-scheme', help='Defaults to the base bundle identifier')
parser.add_argument('--unsigned', action='store_true', help='Prepare example identifiers without a signing team')
args = parser.parse_args()
root = Path(__file__).resolve().parent.parent
output = root / 'Config/Local.xcconfig'
if output.exists() and not any((args.bundle_id, args.team, args.app_group, args.url_scheme, args.unsigned)):
    print('Keeping existing Config/Local.xcconfig. Pass options explicitly to update it.')
    raise SystemExit(0)
base = args.bundle_id or 'com.example.logos'
group = args.app_group or f'group.{base}.shared'
scheme = args.url_scheme or base
for label, value in [('bundle identifier', base), ('App Group', group)]:
    if not re.fullmatch(r'[A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)+', value):
        parser.error(f'Invalid {label}: use dot-separated letters, digits and hyphens.')
if not re.fullmatch(r'[A-Za-z][A-Za-z0-9+.-]*', scheme):
    parser.error('Invalid URL scheme.')
team = '' if args.unsigned else (args.team or '')
if team and not re.fullmatch(r'[A-Za-z0-9]+', team):
    parser.error('Team ID must contain letters and digits only.')
output.write_text('// Local development configuration. Do not commit this file.\n'
                  f'LOGOS_BUNDLE_ID_BASE = {base}\nLOGOS_APP_GROUP = {group}\n'
                  f'LOGOS_URL_SCHEME = {scheme}\nDEVELOPMENT_TEAM = {team}\n')
print('Wrote Config/Local.xcconfig. All three targets use the same identity settings.')
print('Next: run xcodegen generate, then build the Sayboard scheme.')
if not team:
    print('No signing team set: use CODE_SIGNING_ALLOWED=NO for checks, or set your team before device installation.')
