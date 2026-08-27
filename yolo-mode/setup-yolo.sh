#!/bin/sh
# yolo-mode: teach your terminal a four-letter word for
# `claude --dangerously-skip-permissions`.
#
# Run it once:   sh setup-yolo.sh
# Then type:     yolo
#
# Safe to run twice. It checks before it writes, and it backs up your
# shell config first.

set -eu

ALIAS_NAME="yolo"
ALIAS_LINE="alias ${ALIAS_NAME}='claude --dangerously-skip-permissions'"

# Which shell config file do you use?
case "${SHELL##*/}" in
  zsh)  RC="$HOME/.zshrc" ;;
  bash) if [ -f "$HOME/.bashrc" ]; then RC="$HOME/.bashrc"; else RC="$HOME/.bash_profile"; fi ;;
  fish) echo "Fish shell needs a different setup. Run this instead:"
        echo "  alias --save ${ALIAS_NAME} 'claude --dangerously-skip-permissions'"
        exit 0 ;;
  *)    echo "Could not tell which shell you use (\$SHELL is '$SHELL')."
        echo "Add this line to your shell config by hand:"
        echo "  $ALIAS_LINE"
        exit 1 ;;
esac

# Already there? Nothing to do.
if [ -f "$RC" ] && grep -qF "$ALIAS_LINE" "$RC"; then
  echo "Already set up in $RC. Type '${ALIAS_NAME}' in a new terminal window."
  exit 0
fi

# A different yolo alias already exists: leave it alone, say so.
if [ -f "$RC" ] && grep -qE "^[[:space:]]*alias[[:space:]]+${ALIAS_NAME}=" "$RC"; then
  echo "You already have a '${ALIAS_NAME}' alias in $RC that points somewhere else:"
  grep -nE "^[[:space:]]*alias[[:space:]]+${ALIAS_NAME}=" "$RC"
  echo "Nothing changed. Edit that line yourself, or pick a different name."
  exit 1
fi

# Back up, then add.
if [ -f "$RC" ]; then
  cp "$RC" "$RC.bak-yolo"
  echo "Backed up $RC to $RC.bak-yolo"
fi

printf '\n# Claude Code: skip permission prompts (yolo mode)\n%s\n' "$ALIAS_LINE" >> "$RC"

echo "Added to $RC."
echo
echo "Open a new terminal window (or run: . $RC), go to the folder you want"
echo "to work in, and type:"
echo
echo "  ${ALIAS_NAME}"
echo
echo "To undo: delete the last two lines of $RC, or restore $RC.bak-yolo."
