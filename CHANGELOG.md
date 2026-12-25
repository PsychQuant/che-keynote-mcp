# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added

- 25 tools in six categories: presentations, slides, content, presenter notes,
  PDF/PNG export (whole deck or one slide) and playback (PsychQuant/macdoc#140).
- `--setup` asks for the Automation permission once; `--check-tcc` shows its state.
- `scripts/release.sh`: signed, notarized universal binary. The binary carries an
  Info.plist (`NSAppleEventsUsageDescription`) and the
  `com.apple.security.automation.apple-events` entitlement.
- `scripts/integration-driver.swift` runs every tool against real Keynote.
- Unit tests run on macOS in GitHub Actions.

### Fixed

- `save_presentation` returns the name the presentation has after saving. It
  returned the old one, which Keynote no longer finds once the file has a name.
- Exporting one slide is a single step for the server. Another call arriving
  meanwhile could save or change the temporary "skipped" states.
- A slide number past the end of the deck (AppleScript error -1719) is reported as
  such, not as a missing Automation permission.
