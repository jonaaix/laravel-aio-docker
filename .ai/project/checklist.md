## PHP 8.6 <!-- chat:72bef9fa -->
- [ ] PHP-8.6-Build erneut versuchen 📅 2027-01-06
  fpm und fpm-orbit, sobald pcov 8.6 unterstützt; danach memcached, redis, imap, imagick und xdebug prüfen.

## Orbit tool mode <!-- chat:39a44b36 -->
- [ ] main pushen
  Erst wenn Orbit Einladungen, Geräte-Links und Admin-Neuverknüpfung hat; laut Jonas Voraussetzung für den Push.

## Playwright-MCP startet Chrome im Container nicht <!-- chat:c6544a4e -->

### Orbit
- [x] Images mit neuer Orbit-Anleitung bauen
  Erst zusammen mit oder nach dem nächsten Orbit-Server-Release: Ältere Orbit-Versionen fragen die neue Anmelde-Route nicht ab. Auf dev liegen dafür die Anleitung, AGENT_CHAT_SIGN_IN_PATH (dca937c) und der Supervisor-Start (2d0288f, 929f4a4). Vorher pushen und dev in main mergen.

### PHP 8.6
- [ ] PHP 8.6 erneut testen
  Sobald es für 8.6 fertige Versionen von xdebug, pcov, imagick, memcached und imap gibt. Alle anderen Erweiterungen inklusive OpenSwoole lassen sich mit PHP 8.6.1 installieren (Test vom 24.12.2026).

## robots.txt aus Laravel-Route kommt mit Status 404 <!-- chat:4726a12e -->

### Release
- [ ] Images mit robots.txt-Korrektur veröffentlichen
  Von Jonas noch nicht freigegeben. dev pushen, in main mergen, dann den Workflow "Build and Push Multi-Arch Images" für alle PHP-Varianten starten. Danach in iza-website-2026 das neue Image ziehen, Container neu erstellen und den Status von https://izaachen.de/robots.txt prüfen (erwartet: 200).
