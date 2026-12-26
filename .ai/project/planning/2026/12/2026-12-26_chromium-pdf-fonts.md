# Chromium PDFs without text

## Goal

PDFs printed by Chromium in the Alpine images contain their text when a page uses a standard font (Arial, serif,
sans-serif, monospace). Finished when the published images pass the check: `fc-match Arial file` names no `.pfb`, and
`pdffonts` lists embedded fonts.

## Milestones

- [x] Reproduced in `1.3-php8.5-fpm`; Debian images checked
- [x] `apk del ghostscript-fonts` in `src/php-{fpm,frankenphp,roadrunner,openswoole}/Dockerfile`, CHANGELOG
- [x] `fpm` and `frankenphp` built locally and checked; `roadrunner` and `openswoole` are checked once published
- [ ] Released: `dev` into `main`, workflow run, published tags checked

## State

- The fix is in the Dockerfiles; the published Alpine images still have the bug.

## Decisions

- Remove the package instead of a fontconfig rule: it restores what the images had before the installer changed,
  and Ghostscript and Imagick still draw text without it.
- Debian images stay as they are: fontconfig prefers Liberation and DejaVu there, PDFs contain text.

## Open

- Nothing.
