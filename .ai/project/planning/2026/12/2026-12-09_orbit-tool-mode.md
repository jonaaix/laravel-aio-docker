# fpm-orbit: Orbit as a tool of the container

## Goal

Orbit in `fpm-orbit` works as a development tool without a single line of Orbit code in the Laravel app: people sign
in without the app, and the chat panel appears on the app's pages through the image while `ENABLE_AGENT_CHAT=true`.
The app integration (Orbit as a feature for the app's own users) stays available, but only when the user explicitly
asks for it. Finished when a fresh app in `fpm-orbit` gets the panel and a sign-in without any change to its code, and
the same app in `fpm` shows no trace of Orbit.

## Milestones

- [x] Sign-in for others decided: invites for the first device, own devices added by the person
- [x] `orbit-link <name>` in the container prints a sign-in link signed with the chat key
- [x] nginx injects the overlay script before `</body>` of HTML responses, only with `ENABLE_AGENT_CHAT=true` and
      `AGENT_CHAT_URL` set
- [x] Guide rewritten: tool mode by default, Orbit code in the app only when asked for the feature
- [ ] Orbit side handed over (not in this repo): invites, "sign in another device" on servers, new link for an
      existing person
- [ ] Image built and checked in a container (user builds)

## State

- `src/php-fpm-orbit/container-bin/orbit-link` calls Orbit's `POST /api/auth/links` with `userRef`
  `container:<lowercased name>`; tested against a mock server.
- The shared fpm vhost template includes `/etc/nginx/server.d/*.conf`; only `fpm-orbit` creates that folder, and
  `render_agent_chat_overlay` (`services.sh`) writes the `sub_filter` snippet there on every boot or removes it.
  Config and injection verified with the official nginx image, not yet with the image's Debian nginx.
- Not built yet.

## Decisions

- Tool is the default, feature only on explicit request (user, 2a).
- In tool mode the image puts the panel into the app's pages (user, 3a); a chat admin switches it off in Orbit.
- `AGENT_CHAT_URL` for tool mode lives in the container's environment, not the app's `.env`: the panel and
  `orbit-link` are container concerns, and nginx is set up before the app's `.env` is read.
- Sign-in (user, 6a): the container command bootstraps the first admin and is the way back in; an admin invite
  (single use, valid for some days) lets a person in on the first device; further devices are added by the person
  through a link that is valid for 5 minutes (user); an admin can issue a new link for an existing person.
  A multi-use invite was rejected: whoever finds it becomes that person unnoticed.
- The URL is checked against a plain http(s) pattern before it goes into the nginx config.
- Orbit's own repo is not changed from here; its part is handed over.
- No push of `main` until Orbit's sign-in part is done (user, 2026-12-09): the image must not ship tool mode without a way to let others in.

## Open

- Nothing.
