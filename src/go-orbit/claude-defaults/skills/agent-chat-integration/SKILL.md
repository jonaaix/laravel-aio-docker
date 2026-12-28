---
name: agent-chat-integration
description: How Orbit, the agent chat beside the Laravel for Go app in this container, reaches people — the chat panel on the app's pages, and the two ways to sign in: by Orbit's own links where the app carries no Orbit code, or through the app in an integrated workspace. Use when asked about the chat panel or chat button, signing someone in to the chat, integrating or removing the chat, or when the chat answers "Unauthorized".
---

# Agent chat integration

Orbit, the agent chat, runs beside the Laravel for Go app in this container, on its own port. How people sign in depends
on the project:

- **Standalone:** the app carries no Orbit code. Orbit's own links sign people in.
- **Integrated workspace:** the app's user is the Orbit user. One route in the app says who is signed in and whether
  they may use Orbit.

Add the panel or integrate an app only when the user explicitly asks for it.

## Running Orbit

In the compose file, for both ways:

- `ENABLE_AGENT_CHAT=true` starts the chat, and port 3000 must be published.
- `AGENT_CHAT_URL` is the chat's public address. `orbit-link` prints its links with it. Ask the user for it if it is not
  set.
- A changed variable takes effect once the container is recreated.

## Standalone

`orbit-link <name>` in the container prints a sign-in link. It works once, for about a minute, and signs in the
browser that opens it. The first person ever to sign in becomes Orbit's admin. The same name always signs in as the
same person, so `orbit-link` is also the way back in for someone who lost access.

Everyone else comes in through Orbit: an admin invites them or makes them a new sign-in link (Settings → Admin →
People), and a signed-in person adds devices with "Sign in another device" (Settings → Remote control).

A sign-in link lets anyone in as that person. Create one only when the user asks for it, for the name they give.

## The chat panel

A button at the bottom right of a page opens the chat in a panel on the right. This container has no web server in front
of the app, so it does not add the panel by itself: the app's root HTML template carries the tag, right before `</body>`,
with the value of `AGENT_CHAT_URL` in place of `<chat url>`:

```html
<script src="<chat url>/overlay.js" defer></script>
```

- Standalone, everyone who can open the page sees the button, and the panel shows Orbit's sign-in to whoever is not
  signed in. In an integrated workspace only people the app permits see it.
- If the app sends a `Content-Security-Policy`, it must allow the chat's address in `script-src`, `connect-src` and
  `frame-src`, and `'unsafe-inline'` in `style-src`.
- A chat admin can switch the panel off in Orbit (Admin → Website widget).

## Integrated workspace

The panel asks the app at `/_orbit-agent/sign-in` who is signed in, and opens the same route to sign that person in to
Orbit. For another path, name it on the tag: `data-door="/team/orbit"`.

Which people may use Orbit is the project's decision. If it is not clear, ask the user before writing the route.

The route needs the session and must never sit behind a middleware that answers guests itself. It has two answers:

- **Asked for JSON:** always `200` with `{"orbit": true, "person": <id or null>, "session": <ref or null>}`. Both are
  `null` for guests and for people without permission.
- **Opened as a page:** guests go to the app's login, people without permission get `403`. For a permitted person the app
  requests a link and redirects to the chat's public address followed by the returned `path`.

The link comes from `POST http://localhost:3000/api/auth/links` with the bearer token from
`/home/laravel/.config/agent-chat/chat-key` and a JSON body of `name`, `userRef`, `sessionRef` and optionally
`avatarUrl`.

- `person` and `userRef` are the same stable user id.
- `session` and `sessionRef` are the same value: 32 to 256 characters nobody can guess, such as an HMAC of the session id
  with the app key, never the session id itself. Without it, signing out of the app leaves the person signed in to Orbit.
- The key is a secret: it never reaches the browser and is never committed, logged or shown in a reply.
- The link works once and only for about a minute. Request it only when the route is opened, never cache or store it.
- The route opens in a frame of the app's own page, so `X-Frame-Options: DENY` or `frame-ancestors 'none'` make the
  sign-in fail.

Besides `200` the chat answers: `401` the key is wrong. `403` a chat admin blocked the person: tell the user, do not
retry. `409` the name belongs to another person in the chat: tell the user, never retry under another name on your own.
`422` the name or `userRef` is missing, or `sessionRef` has the wrong length.
