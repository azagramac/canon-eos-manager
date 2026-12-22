#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
RULE_SRC="${SCRIPT_DIR}/../udev/99-canon-eos.rules"
RULE_DST="/etc/udev/rules.d/99-canon-eos.rules"

if [[ ! -f "${RULE_SRC}" ]]; then
  echo "Rule file not found: ${RULE_SRC}" >&2
  exit 1
fi

echo "Installing udev rule to ${RULE_DST}..."
rm -f /etc/udev/rules.d/99-canon-eos-*.rules
install -m 0644 "${RULE_SRC}" "${RULE_DST}"
udevadm control --reload-rules
udevadm trigger --action=add --attr-match=idVendor=04a9

echo "udev rule applied successfully."
