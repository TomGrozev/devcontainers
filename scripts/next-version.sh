#!/bin/bash
# Print the release tag that follows <last-tag>, judged by what changed in the
# images between that tag and HEAD. The reasons go to stderr.
#
# Usage: scripts/next-version.sh <last-tag>
#
# The largest change wins; README.md § Version numbers documents the rules.
# Only a `!` in a commit subject counts as breaking. BREAKING CHANGE footers are
# ignored because a squashed Renovate PR can quote upstream release notes, and a
# dependency must never raise the image's major version.
set -euo pipefail

cd "$(dirname "$0")/.."

last_tag="${1:-}"
if [[ ! "$last_tag" =~ ^v([0-9]+)\.([0-9]+)\.([0-9]+)$ ]]; then
  echo "Usage: $0 vX.Y.Z" >&2
  exit 2
fi
major="${BASH_REMATCH[1]}" minor="${BASH_REMATCH[2]}" patch="${BASH_REMATCH[3]}"

# Pins whose minor releases matter to the people using the images. Every other
# pin is a tool, where only a new major does.
toolchains=" ELIXIR_VERSION OTP_VERSION RUST_VERSION NODE_VERSION "

levels=(patch minor breaking)
level=0
record() {
  echo "${levels[$1]}: $2" >&2
  if (( $1 > level )); then level=$1; fi
}

# "NAME value" for each *_VERSION variable in docker-bake.hcl at a revision.
pins() {
  git show "$1:docker-bake.hcl" \
    | awk -F'"' '/^variable "[A-Z_]+_VERSION"/ { name = $2 }
                 name && /^ *default *=/ { print name, $2; name = "" }' \
    | LC_ALL=C sort
}

old_pins="$(pins "$last_tag")"
new_pins="$(pins HEAD)"
if [[ -z "$old_pins" || -z "$new_pins" ]]; then
  echo "Error: no version pins found in docker-bake.hcl" >&2
  exit 1
fi

while read -r name old new; do
  [[ "$old" == "$new" ]] && continue
  change="$name $old -> $new"
  IFS='.~-' read -r old_major old_minor _ <<< "${old#v}"
  IFS='.~-' read -r new_major new_minor _ <<< "${new#v}"
  if [[ "$old" == none || "$new" == none ]]; then
    record 1 "$change"
  elif [[ "$old_major" != "$new_major" ]]; then
    # For UBUNTU_VERSION (resolute-20260811.1) this field is the codename.
    record 1 "$change"
  elif [[ "$old_minor" != "$new_minor" && "$toolchains" == *" $name "* ]]; then
    record 1 "$change"
  else
    record 0 "$change"
  fi
done < <(LC_ALL=C join -a1 -a2 -e none -o 0,1.2,2.2 \
  <(echo "$old_pins") <(echo "$new_pins"))

breaking_re='^[a-z]+(\([^)]*\))?!:'
feature_re='^feat(\([^)]*\))?:'
subjects="$(git log --no-merges --format=%s "${last_tag}..HEAD" -- images shared docker-bake.hcl)"
while IFS= read -r subject; do
  if [[ "$subject" =~ $breaking_re ]]; then
    record 2 "$subject"
  elif [[ "$subject" =~ $feature_re ]]; then
    record 1 "$subject"
  fi
done <<< "$subjects"

# On 0.x a breaking change bumps the minor; v1.0.0 is tagged by hand.
if (( level == 2 && major > 0 )); then
  echo "v$((major + 1)).0.0"
elif (( level > 0 )); then
  echo "v${major}.$((minor + 1)).0"
else
  echo "v${major}.${minor}.$((patch + 1))"
fi
