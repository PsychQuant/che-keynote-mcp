# che-keynote-mcp

Swift-native MCP server for Apple Keynote — create, edit, and export
presentations through Claude, driven by in-process `NSAppleScript` (Apple's
supported automation path: TCC permission attributes to this signed binary,
not to an `osascript` subprocess).

Part of the che-mcps family (che-word-mcp / che-pptx-mcp / che-pdf-mcp /
che-logic-pro-mcp / che-ical-mcp).

## Status

Not released yet. The 25 tools of v1 are written and unit-tested; the first
release waits for a run against real Keynote (`docs/integration-testing.md`).
Spec: `keynote-mcp-server` capability in
[PsychQuant/macdoc](https://github.com/PsychQuant/macdoc) openspec;
tracking issue [PsychQuant/macdoc#140](https://github.com/PsychQuant/macdoc/issues/140).

## Tools

| Category | Tools |
| -------- | ----- |
| Presentation | `create_presentation`, `open_presentation`, `save_presentation`, `close_presentation`, `list_presentations`, `get_presentation_info` |
| Slides | `add_slide`, `delete_slide`, `duplicate_slide`, `move_slide`, `list_slides`, `get_slide_info`, `set_slide_skipped` |
| Content | `set_slide_title`, `set_slide_body`, `add_text_item`, `set_text_item`, `list_text_items`, `add_image` |
| Presenter notes | `set_presenter_notes`, `get_presenter_notes` |
| Export | `export_pdf`, `export_images` (whole deck or one slide) |
| Playback | `start_slideshow`, `stop_slideshow` |

Tools find an open presentation by its `document_name`. Keynote names a
presentation after its file, so saving it to a path changes that name: use the
`document_name` that `save_presentation` returns.

## First run

macOS asks once whether CheKeynoteMCP may control Keynote. The question only
appears for a program started from a terminal, so run this once and click Allow:

```bash
CheKeynoteMCP --setup       # asks for the permission
CheKeynoteMCP --check-tcc   # shows its state, never asks
```

## Baseline

macOS 26 + current Mac App Store Keynote. Older versions are not tested and
not promised (the AppleScript dictionary drifts across Keynote versions).

## v1 capability boundary (honest limits)

AppleScript-dictionary gaps — **not available in v1** and stated in tool
descriptions: shape fill color, slide background color, equation insertion,
hyperlink insertion, chart customization, direct `.key` parsing. Details and
sources: `docs/applescript-boundary.md`.

## References

`references/` is clone-on-demand (only its README is tracked) — see
`references/README.md` for the curated reference repos and the AGPL warning
about WorkKit.

## License

MIT
