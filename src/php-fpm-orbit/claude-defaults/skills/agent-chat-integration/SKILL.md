---
name: agent-chat-integration
description: How Orbit, the agent chat beside the Laravel app in this container, reaches people — the chat panel the container adds to the app's pages, and the two ways to sign in: through the app in an integrated workspace, or by Orbit's own links where the app carries no Orbit code. Use when asked about the chat panel or chat button, signing someone in to the chat, integrating or removing the chat, or when the chat answers "Unauthorized".
---

# Agent chat integration

Orbit, the agent chat, runs beside the Laravel app in this container. The container adds the chat panel to the app's
pages by itself. How people sign in depends on the project, not on the image:

- **Integrated workspace:** the app's user is the Orbit user. One route in the app says who is signed in and whether
  they may use Orbit. That route and `agent_chat` in `config/services.php` belong to the app: never remove them as
  leftovers.
- **Standalone:** the app carries no Orbit code. Orbit's own links sign people in.

Integrate an app only when the user explicitly asks for it. An app whose layout loads `overlay.js` with
`data-sign-in` is integrated the earlier way; see "Moving an earlier integration".

## Running Orbit

In `docker-compose.yml`, for both ways:

- `ENABLE_AGENT_CHAT=true` starts the chat, and port 3000 must be published.
- `AGENT_CHAT_URL` in the container's environment is the chat's public address and makes the container add the panel.
  Ask the user for it if it is not set. The Laravel app reads the same value through `env()`; it needs no entry in the
  app's `.env`, and one there is ignored.
- A changed variable takes effect once the container is recreated.

## The chat panel

A button at the bottom right of every HTML page opens the chat in a panel on the right. In an integrated workspace only
people the app permits see it. Standalone, everyone who can open the page sees it, and the panel shows Orbit's
sign-in to whoever is not signed in.

- A chat admin can switch the panel off in Orbit (Admin → Website widget).
- If the app sends a `Content-Security-Policy`, it must allow `AGENT_CHAT_URL` in `script-src`, `connect-src` and
  `frame-src`, and `'unsafe-inline'` in `style-src`. Without `connect-src`, signing out of the app leaves the person
  signed in to Orbit. That is a change to the app and needs the user's go-ahead.
- The agent is told which page of the app the person sees beside the panel, so "this page" in a message refers to it.
- Fixed elements of the app (sticky headers, toasts) do not move with the page when the panel opens. That is
  accepted; do not rework the app's layout for it.
- The button takes the app's colours when `:root` defines `--ai-3` (its text and icon colour), `--ai-gradient` and
  `--ai-fill` (the fill switched under the app's dark mode); without them it uses neutral defaults.
- A project that mounts its own Nginx vhost gets the panel only if that vhost has
  `include /etc/nginx/server.d/*.conf;` in its `server` block. Only where the container cannot add the panel does the
  layout carry the tag, right before `</body>` and without `data-sign-in`:
  `<script src="{{ config('services.agent_chat.url') }}/overlay.js" defer></script>`

## Integrated workspace

On every page the panel asks the app at `/_orbit-agent/sign-in` who is signed in. The same route signs that person in
to Orbit when they open the panel. Signing out of the app signs that browser out of Orbit as well.

Which people may use Orbit is the project's decision. If it is not clear, ask the user before writing the route.

```php
// config/services.php
'agent_chat' => [
    'internal_url' => env('AGENT_CHAT_INTERNAL_URL', 'http://localhost:3000'),
    'url' => env('AGENT_CHAT_URL'),
    'key' => trim((string) @file_get_contents('/home/laravel/.config/agent-chat/chat-key')),
],
```

The chat creates the key on its first start. It is a secret: it never reaches the browser and is never committed,
logged or shown in a reply.

```php
// routes/web.php
Route::get('/_orbit-agent/sign-in', function (Request $request) {
    $chat = config('services.agent_chat');
    $user = $request->user();
    $permitted = $user !== null && $user->can('use-orbit');
    $sessionRef = hash_hmac('sha256', $request->session()->getId(), config('app.key'));

    if ($request->expectsJson()) {
        return response()->json([
            'orbit' => true,
            'person' => $permitted ? (string) $user->getKey() : null,
            'session' => $permitted ? $sessionRef : null,
        ]);
    }

    if ($user === null) {
        return redirect()->guest(route('login'));
    }
    abort_unless($permitted, 403);

    $path = Http::withToken($chat['key'])
        ->acceptJson()
        ->post("{$chat['internal_url']}/api/auth/links", array_filter([
            'name' => $user->name,
            'userRef' => (string) $user->getKey(),
            'avatarUrl' => $user->avatar_url,
            'sessionRef' => $sessionRef,
        ]))
        ->throw()
        ->json('path');

    return redirect()->away($chat['url'].$path);
})->name('orbit.sign-in');
```

Replace `can('use-orbit')` with the project's own rule, and leave out `avatarUrl` if the app has no profile pictures.

- **Never put the route behind `auth`** or any middleware that answers guests itself. Asked for JSON it always answers
  `200`, with `null` for guests and people without permission. A `401`, a `404` or an HTML page counts as a standalone
  project, and then guests see the button too.
- The route needs the session, so it belongs in `routes/web.php`. If the app has several guards, use the one the
  permitted people sign in with.
- `person` and `userRef` are the same stable id. The same `userRef` always signs in as the same person.
- `session` and `sessionRef` are the same value: 32 to 256 characters nobody can guess, never the session id itself.
  Without `sessionRef`, signing out of the app leaves the person signed in to Orbit.
- The link works once and only for about a minute. Request it only when the route is opened, never cache or store it.
- The route opens in a frame of the app's own page. `X-Frame-Options: SAMEORIGIN` or `frame-ancestors 'self'` allow
  that; `DENY` or `frame-ancestors 'none'` make the sign-in fail.
- If the app already uses that path, choose another one and set it as `AGENT_CHAT_SIGN_IN_PATH` in the container's
  environment, for example `/team/orbit`. Otherwise leave the variable unset.

What `POST /api/auth/links` answers besides `200`: `401` the key is wrong. `403` a chat admin blocked the person: tell
the user, do not retry. `409` the name belongs to another person in the chat: tell the user, never retry under another
name on your own. `422` the name or `userRef` is missing, or `sessionRef` has the wrong length.

### Moving an earlier integration

An app whose layout loads `overlay.js` with `data-sign-in` keeps working as it is. Leave it alone until the user
orders the move, and until then keep `AGENT_CHAT_URL` out of the container's environment: older Orbit versions would show
a second panel. To move it:

1. Add the route above. Carry over who was allowed to see the tag as the permission.
2. Remove the tag from the layout. Point links to the old route, for example in the user menu, to the new one, then
   remove the old route.
3. Set `AGENT_CHAT_URL` in the container's environment, remove it from the app's `.env`, and have the container recreated.

The panel then appears on every page for permitted people, no longer only where the layout had the tag. Tell the user.

## Standalone

`orbit-link <name>` in the container prints a sign-in link. It works once, for about a minute, and signs in the
browser that opens it. The first person ever to sign in becomes Orbit's admin. The same name always signs in as the
same person, so `orbit-link` is also the way back in for someone who lost access.

Everyone else comes in through Orbit: an admin invites them or makes them a new sign-in link (Settings → Admin →
People), and a signed-in person adds devices with "Sign in another device" (Settings → Remote control).

A sign-in link lets anyone in as that person. Create one only when the user asks for it, for the name they give.
