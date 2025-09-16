### StayAwakeOneShot - Beta (macOS menu bar app)

Adds a menu bar icon with an Arm/Disarm toggle. When Armed, the app prevents display sleep until the next user action (mouse move/click or key press), then Disarms and locks the screen.

Build and run:

```bash
cd /Users/jashvithlani/Desktop/J
make run
```

Notes:
- Uses IOKit power assertions to keep the display awake.
- Detects user activity via NSEvent monitors (local+global).
- Locks screen by emulating Control-Command-Q via AppleScript (grant Accessibility permission when macOS prompts).
- App is an LSUIElement accessory app (menu bar only).
