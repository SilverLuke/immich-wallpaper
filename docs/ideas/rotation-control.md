# Immich Wallpaper: Interactive Rotation Control

## Problem Statement
How might we give users explicit, intuitive control over when their wallpaper rotates—along with quick actions like pausing or favoriting—without overwhelming them with confusing configuration inputs?

## Recommended Direction: The "Interactive Engine" (Hybrid)
We will combine the clean configuration of Direction A with the immediate UI control of Direction B. The core rotation interval will be replaced by a clean dropdown menu (Manual Only, On Startup, Every Hour, Every Day), completely removing the ambiguous "0" input. 

In the popup panel, we will introduce a **Play/Pause button** that overrides the automatic schedule without forcing the user to open settings. Next to it, a **Favorite button** will allow users to instantly mark the current active wallpaper as a favorite via the Immich API.

Finally, because Lock/Unlock events are highly contextual, "Rotate on Lock/Unlock" will be a standalone checkbox in the settings. This allows users to combine it with other rules (e.g., *Rotate every day AND when I unlock my screen*).

## Key Assumptions to Validate
- [ ] **Lock/Unlock events:** We assume we can accurately detect desktop lock/unlock events from a background Lua widget without excessive polling. *Test: Write a quick bash wrapper or check Noctalia's native event API for DBus screen lock signals.*
- [ ] **Favorite API:** We assume the Immich API allows API keys to flag an asset as a favorite. *Test: Run a `curl` request against the `/assets/{id}` endpoint to toggle the `isFavorite` flag.*
- [ ] **State Persistence:** We assume we can quickly sync the Play/Pause state between the popup panel and the background widget. *Test: Implement a simple state file in `~/.cache/immich-wallpaper/state`.*

## MVP Scope
**In Scope:**
- Replace `immich_interval_minutes` with a `Rotation Trigger` dropdown (Manual, Startup, Hourly, Daily).
- Add a standalone "Rotate on Lock/Unlock" toggle in `plugin.toml`.
- Add a Play/Pause button to the popup panel.
- Add a Favorite (heart) button to the popup panel.

**Out of Scope for MVP:**
- Filtering the rotation to *only* show favorited images (we will fetch random images first, favoriting is just an outbound action for now).

## Not Doing (and Why)
- **Arbitrary minute intervals (e.g., every 17 minutes):** Too complex and unnecessary for 99% of users. Standardized T-shirt sizes (Hourly, Daily) keep the code simple.
- **Time-of-day matching:** Requires too much metadata parsing and complexity for the scope of a wallpaper rotator.
- **Complex UI checkboxes for every rule:** A single dropdown + one lock toggle prevents UI clutter.

## Open Questions
- If a user pauses the rotation in the panel, should that pause persist across reboots, or reset on startup?
