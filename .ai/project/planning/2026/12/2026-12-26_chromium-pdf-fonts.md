# Chromium PDFs without text

## Goal

PDFs printed by Chromium in the Alpine images contain their text when a page uses a standard font (Arial, serif,
sans-serif, monospace). Finished when the published images pass the check: `fc-match Arial file` names no `.pfb`, and
`pdffonts` lists embedded fonts.

## Milestones

- [x] Reproduced in `1.3-php8.5-fpm`; Debian images checked
- [x] `apk del ghostscript-fonts` in `src/php-{fpm,frankenphp,roadrunner,openswoole}/Dockerfile`, CHANGELOG
- [x] `fpm` and `frankenphp` built locally and checked
- [x] Released 2026-12-26 for PHP 8.5; all four published tags pass the check on arm64, `fpm` also on amd64

## State

- Done; the published PHP 8.5 Alpine images contain the fix.

## Decisions

- Remove the package instead of a fontconfig rule: it restores what the images had before the installer changed,
  and Ghostscript and Imagick still draw text without it.
- Debian images stay as they are: fontconfig prefers Liberation and DejaVu there, PDFs contain text.

## Open

- Nothing.
