# Waterbox

A small DNS-tunnel client for iPhone and iPad (iOS 15 or later, so iPhone 7 and up),
built on [Lantern Soar](https://github.com/getlantern/soar). It connects to a Soar
server, including one managed by the WhiteDNS Soar panel. It is an independent app,
not affiliated with WhiteDNS.

## 1. Put it on GitHub (on a Mac)

1. Install [GitHub Desktop](https://desktop.github.com) and sign in.
2. Unzip this project. In GitHub Desktop: File > Add Local Repository, choose the
   `waterbox` folder, then click "create a repository".
3. Commit, then Publish repository.

Use GitHub Desktop rather than dragging files onto the website: the website upload
easily misses the hidden `.github` folder, and then nothing builds.

## 2. Get the IPA

Every push to `main` starts the "Build IPA" action. When it turns green, the
`.ipa` is on the repository's **Releases** page. If it did not start, open the
**Actions** tab and run "Build IPA" by hand.

macOS runners are free for public repositories; private ones use up included
minutes quickly.

## 3. Install with Sideloadly

1. Download `Waterbox.ipa` from Releases.
2. Connect the iPhone by cable, open [Sideloadly](https://sideloadly.io), drag the
   IPA in, enter your Apple ID and press Start.
3. On the iPhone: Settings > General > VPN & Device Management, trust your Apple ID.
   On iOS 16 or later also turn on Settings > Privacy & Security > Developer Mode.

With a free Apple ID the app stops opening after 7 days; install it again (your
servers are kept if you install over it with the same Apple ID).

## 4. Connect

1. In your Soar panel open the account's **Link / QR** and copy the `soar://` link
   (or the HTTPS subscription URL).
2. In Waterbox: tap the server card > Import from Clipboard > Done > Connect.
3. Tap **Use in Telegram**.

## What it can and cannot do

Waterbox is a **local proxy** (SOCKS5 `127.0.0.1:10808`, HTTP `127.0.0.1:10809`),
not a system VPN: a system VPN needs Apple's Network Extension permission, which a
free Apple ID cannot sign. Apps with their own proxy setting (Telegram) work; Safari
and many apps can use it on Wi-Fi through the manual HTTP proxy setting. Other apps
and cellular traffic do not go through it. Only TCP is carried, so voice and video
calls will not work. Soar servers allow only ports 80 and 443 by default.

"Run in background" plays silent audio so iOS does not suspend the proxy. It costs
battery, and iOS may still close the app when memory is short.

Resolver addresses and subscription data come from your server; anyone with your
`soar://` link or subscription URL can use your server, so keep them private.

## Building locally

`brew install go@1.26 xcodegen`, then `bash scripts/build-ipa.sh`. The icon is generated
by `scripts/make_icon.py` from `scripts/icon.svg`.
