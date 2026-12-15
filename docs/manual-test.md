# Manual Test Checklist

Use a disposable config directory when a case should not affect normal routes:

```bash
export CHOOSIUM_CONFIG="$(mktemp -d)/config.toml"
```

## Installation And Panel

- [ ] `omarchy plugin validate .` succeeds.
- [ ] The plugin installs and enables with `omarchy plugin add <repo> --enable`.
- [ ] The bar icon follows the current Omarchy theme.
- [ ] The panel opens by pointer and `omarchy-shell shell toggle io.github.filipechagas.choosium`.
- [ ] Escape closes the editor before it closes the panel.
- [ ] The panel fits on a narrow display and scrolls without clipped dropdowns.
- [ ] Opening it on each monitor anchors the panel to that monitor's bar.

## Browser Setup

- [ ] Every installed visible browser appears once with its executable name.
- [ ] Changing the unmatched-link destination persists after reopening.
- [ ] A Chromium-family destination shows a **Profile** picker listing its profiles by name; Firefox-family destinations do not.
- [ ] Choosing another destination browser resets the profile to **Last used**.
- [ ] **Set Choosium as your Default browser** makes Choosium the default.
- [ ] The default-browser action is hidden while Choosium is active.
- [ ] Changing only one web default makes the default-browser action reappear.
- [ ] Removing or changing the generated desktop entry makes the default-browser action reappear.
- [ ] The bar status changes from standby to routing.
- [ ] A missing or invalid custom browser command produces an actionable error.

## Add Workflow

- [ ] The source-app picker lists current `hyprctl -j clients` classes.
- [ ] The focused class appears first and is marked **Focused now**.
- [ ] Duplicate windows are collapsed and show their window count.
- [ ] Search filters by class, title, and workspace description.
- [ ] Refresh notices a newly opened or closed app.
- [ ] Multiple app classes can be selected.
- [ ] A closed app class can be added manually.
- [ ] A full website URL is reduced to its hostname.
- [ ] Edit, delete, move up, and move down persist after reopening.

## Routing

- [ ] A link opened from a configured app reaches that app's browser.
- [ ] A link opened while the routed browser is on another workspace switches to that browser's window with the new tab.
- [ ] A link opened from a background Herdr pane follows its `herdr` or terminal route while another app is focused.
- [ ] A link opened by an agent inside a configured terminal follows the terminal route even when the agent process is the nearest ancestor.
- [ ] A link opened by a `#!/usr/bin/env bash` script started from the Omarchy shell follows a route whose app pattern matches the script's file name.
- [ ] A configured exact domain reaches its browser.
- [ ] A subdomain reaches the parent-domain route's browser.
- [ ] An app route wins when the URL also matches a website route.
- [ ] Earlier rules win when partial app patterns overlap.
- [ ] An unmatched link reaches the configured default destination.
- [ ] With a default profile set, an unmatched link opens in that profile while another profile of the same browser is open.
- [ ] A route with a profile opens its links in that profile.
- [ ] A browser already running receives the link without a duplicate profile.
- [ ] `omarchy-launch-browser https://example.com` opens the link in the routed browser.
- [ ] `omarchy-launch-browser --private https://example.com` opens a private window in the routed browser.
- [ ] **Open the sign-in page again** in the Omarchy agents panel's **Add Claude Code account** opens a private window.
- [ ] A malformed config reports an error rather than silently replacing it.

## Migration And Direct Editing

- [ ] With no Choosium config, an existing Hyprchoosy config appears in the UI.
- [ ] The migration notice is visible.
- [ ] Saving creates the Choosium config and does not modify the old file.
- [ ] Rule order from the old file is retained.
- [ ] A valid hand edit is visible after **Refresh**.
- [ ] A hand edit made while the panel is open causes the next stale UI save to conflict.
- [ ] Reloading after the conflict preserves the hand edit.

## Removal

- [ ] Set another browser as the default before removal.
- [ ] Removing the plugin unloads its bar widget and service.
- [ ] The optional config and desktop-entry cleanup commands remove all Choosium-owned files.
