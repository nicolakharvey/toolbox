# yolo-mode

Start Claude Code in YOLO mode by typing `yolo`.

**What you get.** Claude Code has a mode that skips every permission prompt, so it can build without stopping to ask "can I run this?" every few seconds. The official flag is a mouthful:

```
claude --dangerously-skip-permissions
```

This tip teaches your terminal a four-letter word for it.

**You need:** a Mac with the standard zsh shell, and Claude Code installed.

**Set it up.** Run this once:

```
echo "alias yolo='claude --dangerously-skip-permissions'" >> ~/.zshrc
source ~/.zshrc
```

**Use it.** In any terminal window, in the folder you want to work in:

```
yolo
```

**On Linux or an older Mac using bash:** put the same alias line in `~/.bashrc` instead.

**A caution before you lean on it.** YOLO mode turns off the checks that make Claude ask before running commands or changing files. That is the point of it, and also the risk of it. Use it in project folders where a mistake is cheap to undo, and start Claude the normal way for anything precious.

**Undo.** Delete the alias line from the end of `~/.zshrc` and open a new terminal window.
