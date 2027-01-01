<p align="center">
  <img src="App/Assets.xcassets/AppIcon.appiconset/icon-1024.png" width="128" alt="Waterbox icon">
</p>

<h1 align="center">Waterbox</h1>

<p align="center">A small, native DNS-tunnel client for iPhone and iPad.<br>
iOS 15 or later (iPhone 6s, iPhone 7 and newer).</p>

<p align="center"><a href="../../releases/latest"><b>Download the latest IPA</b></a></p>

## Features

- Connects to [Soar](https://github.com/getlantern/soar) servers, including accounts from the WhiteDNS Soar panel
- Imports `soar://` links and HTTPS subscription URLs
- Local SOCKS5 and HTTP proxy, with one-tap Telegram setup
- Paste or import resolvers, and see which ones work, with ping and loss
- Light and Dark Mode

## Install

1. Download `Waterbox.ipa` from [Releases](../../releases/latest).
2. Connect your iPhone to a computer, open [Sideloadly](https://sideloadly.io), drag in
   the IPA, enter your Apple ID and press **Start**.
3. On the iPhone, open **Settings > General > VPN & Device Management** and trust your
   Apple ID. On iOS 16 or later, also turn on **Settings > Privacy & Security > Developer Mode**.

With a free Apple ID the app expires after 7 days. Install it again over the old one to
keep your servers.

## Connect

1. Get a `soar://` link or subscription URL from your server's owner.
2. Copy it, then in Waterbox tap **Add a Server > Import from Clipboard > Done**.
3. Tap **Connect**, then **Use in Telegram**.

## Limits

- Waterbox is a local proxy (SOCKS5 `127.0.0.1:10808`, HTTP `127.0.0.1:10809`), **not a
  system VPN**. It works with apps that have their own proxy setting, such as Telegram,
  and with Safari and some other apps on Wi-Fi through the manual HTTP proxy setting.
  Cellular traffic from other apps does not go through it.
- Only TCP is carried, so voice and video calls do not work.
- Soar servers allow only ports 80 and 443 by default.
- To keep working in the background the app plays silent audio, which uses extra battery.
  You can turn this off in Settings.

Keep your `soar://` link and subscription URL private: anyone who has them can use your
server.

## Credits

Built on [Soar](https://github.com/getlantern/soar) by the Lantern team (Apache-2.0).
License notices are included in the app. Waterbox is an independent app, not affiliated
with WhiteDNS or Lantern.
