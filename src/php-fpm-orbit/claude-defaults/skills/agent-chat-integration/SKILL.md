---
name: agent-chat-integration
description: How Orbit, the agent chat beside the Laravel app in this container, reaches people — the chat panel on the app's pages, sign-in links from the container, and, only on explicit request, Orbit built into the app for the app's own users. Use when asked about the chat panel or chat button, signing someone in to the chat, embedding or removing the chat, or when the chat answers "Unauthorized".
---

# Agent chat integration

Orbit, the agent chat, runs beside the Laravel app in this container. It is the team's tool for working on the
app, not part of the app: the app knows nothing about it and carries no Orbit code. Never add Orbit config,
routes, script tags, packages or `.env` entries to the app. They would ship to production, where no Orbit runs.

Only when the user explicitly asks to offer Orbit to the app's own users as a feature of the app, follow
"Orbit as a feature of the app" below.

## Orbit as the team's tool

The chat runs only when the container is started with `ENABLE_AGENT_CHAT=true`, and the browser reaches it only
if port 3000 is published in `docker-compose.yml`. Its public address is `AGENT_CHAT_URL` in the container's
environment in `docker-compose.yml`, not in the app's `.env` — ask the user for it if it is not set.

### The chat panel

With `AGENT_CHAT_URL` set, the container adds the chat panel to every HTML page of the app by itself: a button at
the bottom right opens the chat in a panel on the right. Nothing in the app is needed or changed for it.

- The panel works in a browser that is signed in to Orbit; otherwise it shows Orbit's sign-in.
- A chat admin can switch the panel off in Orbit (Admin → Website widget).
- If the app sends a `Content-Security-Policy`, the panel is blocked. Tell the user; allowing `AGENT_CHAT_URL` in
  `script-src` and `frame-src` is a change to the app and needs their go-ahead.
- The agent is told which page of the app the person sees beside the panel, so "this page" in a message refers to it.
- Fixed elements of the app (sticky headers, toasts) do not move with the page when the panel opens. That is
  accepted; do not rework the app's layout for it.

### Signing in

`orbit-link <name>` in the container prints a sign-in link. It works once, for about a minute, and signs in the
browser that opens it. The first person ever to sign in becomes Orbit's admin. The same name always signs in as the
same person, so `orbit-link` is also the way back in for someone who lost access.

A sign-in link lets anyone in as that person. Create one only when the user asks for it, for the name they give.

## Orbit as a feature of the app

Only on explicit request. The Laravel app becomes the door: for its signed-in user it asks the chat for a link and
sends the browser there. Opening the link signs that person in to that browser for good, until the chat's key
changes.

The app reaches the chat at `http://localhost:3000` inside this container and the browser at `AGENT_CHAT_URL`,
which the app reads from its own `.env`. The chat creates its key on its first start and keeps it in
`/home/laravel/.config/agent-chat/chat-key`; the app reads it from there.

```php
// config/services.php
'agent_chat' => [
    'internal_url' => env('AGENT_CHAT_INTERNAL_URL', 'http://localhost:3000'),
    'url' => env('AGENT_CHAT_URL'),
    'key' => trim((string) @file_get_contents('/home/laravel/.config/agent-chat/chat-key')),
],
```

The key is a secret. It never reaches the browser and is never committed, logged or shown in a reply.


### Requesting a sign-in link

Server-side only:

```http
POST http://localhost:3000/api/auth/links
Authorization: Bearer {chat key}
Content-Type: application/json

{ "name": "Ada Lovelace", "userRef": "42", "avatarUrl": "https://example.com/ada.png" }
```

- `name` is required. It is the name the person carries in the chat.
- `userRef` is required: the person's stable id in the app, usually the user's primary key. The same `userRef`
  always signs in as the same person. A name that already belongs to another `userRef` is refused.
- `avatarUrl` is optional. When present, the chat fetches the picture and uses it as the person's head.
- Answer `200`: `{ "path": "/?n=…&a=…&exp=…&nonce=…&sig=…" }`. The browser opens `{AGENT_CHAT_URL}{path}`.
- The link works once and only for about a minute. Request it at the moment the person clicks, never earlier,
  and never cache or store it.
- `403` means the person was blocked by a chat admin: tell the user so, do not retry.
- `401` means the key is wrong. `422` means the name or `userRef` is missing. `409` means the name already belongs
  to another person: show the user that their name is taken in the chat, never retry under another name on your own.

A route that signs the current user in and lands them in the chat:

```php
Route::get('/agent-chat', function (Request $request) {
    $chat = config('services.agent_chat');
    $user = $request->user();

    $link = Http::withToken($chat['key'])
        ->acceptJson()
        ->post("{$chat['internal_url']}/api/auth/links", array_filter([
            'name' => $user->name,
            'userRef' => (string) $user->getKey(),
            'avatarUrl' => $user->avatar_url,
        ]))
        ->throw()
        ->json('path');

    return redirect()->away($chat['url'].$link);
})->middleware('auth')->name('agent-chat');
```

Leave out `avatarUrl` if the app has no profile pictures. Link the route wherever the team wants the way into the
chat, for example in the user menu.

### Putting the chat panel into the app

The chat serves a script that adds a chat button at the bottom right of a page. The button opens the chat in a
panel on the right and pushes the page aside; on a phone the panel covers the page. The panel comes back after every page load the way it was left:
open or closed, its width, the open conversation and any unsent text.

The panel appears on exactly the pages whose HTML contains the script tag, so the app decides in its own code where
the chat is available. Put the tag right before `</body>` in the layout of the area that should have the chat,
usually the admin layout:

```blade
{{-- resources/views/layouts/admin.blade.php --}}
    @auth
        <script src="{{ config('services.agent_chat.url') }}/overlay.js" data-sign-in="{{ route('agent-chat') }}" defer></script>
    @endauth
</body>
```

If all pages share one layout, wrap the tag in a condition instead — any route name, role, permission or environment
check the app already has:

```blade
@if (request()->routeIs('admin.*') && auth()->user()?->can('viewAdmin'))
    <script src="{{ config('services.agent_chat.url') }}/overlay.js" data-sign-in="{{ route('agent-chat') }}" defer></script>
@endif
```

If it is not clear which area should get the chat, ask the user before adding the tag.

- The script takes care of itself: no build step, no styles, no Vite entry. It does nothing inside an iframe and
  never loads twice. The app's tag comes before the one the container adds, so its `data-sign-in` takes effect.
- A chat admin can switch the widget off in the chat's settings (Admin → Website widget); the tag then does nothing and
  the chat still works in its own tab. Leave the tag in place rather than removing it for that.
- The panel only loads the chat once it is opened. Moving between pages with and without the tag hides the panel
  and brings it back as it was on the next page that has it.
- `data-sign-in` points to the route above and is required whenever the app has a login. When the panel finds the
  person not yet signed in to the chat, it opens that route once inside the panel, and "Open in new tab" in the
  chat's header opens it in a new tab, so render the tag only for signed-in users. Without it the panel only works for a browser
  already signed in to the chat, and "Open in new tab" opens the chat itself.
- `data-title="{{ config('app.name') }}"` is optional and names the chat in the browser tab for everyone.
- The launcher takes the app's colours when `:root` defines `--ai-3` (its text and icon colour), `--ai-gradient` and
  `--ai-fill` (the fill switched under the app's dark mode); without them it uses neutral defaults.
- If the app sends a `Content-Security-Policy`, allow `AGENT_CHAT_URL` in `script-src` and `frame-src`.
- The panel signs in by showing the route inside a frame of the app's own page. `X-Frame-Options: SAMEORIGIN` or
  `frame-ancestors 'self'` allow that; `DENY` or `frame-ancestors 'none'` on that route make the sign-in fail.
- The agent is told which page of the app the person sees beside the panel, so "this page" in a message refers to it.
- Fixed elements of the app (sticky headers, toasts) do not move with the page when the panel opens. That is
  accepted; do not rework the app's layout for it.
