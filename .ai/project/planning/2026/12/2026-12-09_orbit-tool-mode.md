# fpm-orbit: the chat panel and the two ways to sign in

## Goal

The image puts the chat panel on the app's pages while `ENABLE_AGENT_CHAT=true`. How people sign in depends on the
project: standalone through Orbit's own links, without a line of Orbit code in the app, or as an integrated workspace,
where one route in the app says who is signed in. Finished when both ways work from a published image and the same app
in `fpm` shows no trace of Orbit.

## Milestones

- [x] Sign-in for others decided: invites for the first device, own devices added by the person
- [x] `orbit-link <name>` in the container prints a sign-in link signed with the chat key
- [x] nginx injects the overlay script before `</body>` of HTML responses, only with `ENABLE_AGENT_CHAT=true` and
      `AGENT_CHAT_URL` set
- [x] `AGENT_CHAT_SIGN_IN_PATH` moves the sign-in route for apps that already use the default path
- [x] Guide rewritten: two ways per project, one route instead of a tag in the layout, moving an earlier integration
- [ ] Orbit server release that asks the app's sign-in route (not in this repo)
- [ ] Image with the new guide published together with or after that release

## State

- `src/php-fpm-orbit/container-bin/orbit-link` calls Orbit's `POST /api/auth/links` with `userRef`
  `container:<lowercased name>`.
- The shared fpm vhost template includes `/etc/nginx/server.d/*.conf`; only `fpm-orbit` creates that folder, and
  `render_agent_chat_overlay` (`services.sh`) writes the `sub_filter` snippet there on every boot or removes it.
- The guide's route and config ran verbatim in a Laravel app inside `fpm-orbit` with Orbit `91b8192c7`: guest, permitted
  person, person without permission, sign-out and change of person, in Chrome.
- Not tested: Safari and Firefox, an online instance, moving an earlier integration.

## Decisions

- The project decides the way, not the image. A new integration is built only on explicit request, and an earlier one
  (tag with `data-sign-in`) stays until the user orders the move.
- The panel always comes from the image (user, 3a); a chat admin switches it off in Orbit. The layout carries a tag
  only where the image cannot add the panel.
- The guide must not ship before the Orbit release above: older versions do not ask the route.
- `AGENT_CHAT_URL` lives in the container's environment for both ways: nginx is set up before the app's `.env` is read,
  and PHP-FPM and Octane pass the value on to Laravel, where it wins over `.env`.
- Standalone sign-in (user, 6a): the container command bootstraps the first admin and is the way back in; an admin invite
  (single use, valid for some days) lets a person in on the first device; further devices are added by the person
  through a link that is valid for 5 minutes (user); an admin can issue a new link for an existing person.
  A multi-use invite was rejected: whoever finds it becomes that person unnoticed.
- URL and sign-in path are checked against plain patterns before they go into the nginx config.
- Orbit's own repo is not changed from here; its part is handed over.

## Open

- Nothing.
