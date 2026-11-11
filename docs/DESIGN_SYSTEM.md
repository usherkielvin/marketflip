# MARKETFLIP: UI Components and Design System

> Status: approved plan (2026-11-10). The only visual reference is one portrait mockup. Colors below were picked by eye from it and are starting values: Milestone 0 turns them into the Theme, checks text contrast, and corrects this file.

## 1. Visual direction

- Polished, cozy 2D pixel art. Warm daylight, wood, awning stripes, plants, string lights.
- Clean mobile UI on top: wooden frames, cream panels, big candy-colored buttons.
- No emoji anywhere. Every icon is a pixel sprite.
- Nearest-neighbor filtering. No blur, no smooth gradients, no drop shadows beyond a hard 1-step shadow.

## 2. Grid and scale

| | |
|---|---|
| Design resolution | 720x1280 |
| Art pixel | 1 art pixel = 2 design pixels. World and UI art are drawn on a 360x640 grid |
| Spacing steps | 8, 16, 24, 32 design pixels |
| Screen margin | 16 |
| Minimum touch target | 88 tall, 88 wide for icon-only buttons |
| Gap between adjacent buttons | at least 16 |

## 3. Color tokens

| Token | Start value | Used for |
|---|---|---|
| `wood_dark` | `#5A3A22` | Frames, tab bar, header chips |
| `wood_mid` | `#8B5A2B` | Shelf, panel headers |
| `wood_light` | `#C99A5B` | Borders, dividers |
| `cream` | `#F6E7C8` | Panel bodies, cards |
| `ink` | `#3B2A1A` | Body text on cream |
| `paper_white` | `#FFF6E0` | Text on wood and on buttons |
| `positive` | `#3FA34D` | Buy and Sell buttons, estimated value, rising trend |
| `negative` | `#D64541` | Pass button, customer ask, falling trend |
| `action` | `#3B82C4` | Counter button, neutral actions |
| `highlight` | `#F2C94C` | Editable offer field, selected tab, REP bar |
| `disabled` | `#A89A85` | Disabled controls |

Rules: color never carries meaning alone (trend has an arrow and a word, buttons have an icon and a label). Text on a colored button is `paper_white` with a dark pixel outline.

## 4. Typography

One font family for the whole game: Nunito Sans (D18). It includes the `₱` sign, digits that are easy to tell apart, and basic Latin punctuation. The other fonts in `assets/ui/fonts/` (Monocraft, Pixelify Sans, VT323) are not used by the theme. If a future font lacks `₱`, a second font is attached as a fallback for that glyph.

| Style | Size | Used for |
|---|---|---|
| `title` | 48 | Logo text, screen titles |
| `heading` | 36 | Item names, panel headers |
| `price` | 40 | Prices in the trade dialog |
| `body` | 28 | Descriptions, dialogue |
| `label` | 24 | Field labels, chips. Nothing is smaller than this |

## 5. Theme

A single Theme resource at `assets/ui/theme.tres`, set as the project default. Screens never set colors or font sizes on individual nodes; they pick a theme type variation.

| Variation | Base | Look |
|---|---|---|
| `PanelCream` | PanelContainer | Cream body, wood border (nine-patch) |
| `PanelWood` | PanelContainer | Dark wood, used for bars and chips |
| `ButtonPositive` | Button | Green |
| `ButtonAction` | Button | Blue |
| `ButtonNegative` | Button | Red |
| `ButtonTab` | Button | Wood, highlight when selected |
| `LabelTitle`, `LabelHeading`, `LabelPrice`, `LabelBody`, `LabelCaption` | Label | The type styles above |

Every button has five visual states: normal, pressed, disabled, focused (for keyboard use on Windows) and busy (locked after a tap that starts a settlement).

## 6. Reusable components

Each is one scene in `scenes/ui/` with one script in `scripts/ui/`, and exposes typed setters and signals only.

| Component | Purpose | Interface |
|---|---|---|
| `PesoLabel` | Shows money through `Money.format` | `set_amount(pesos: int)`, optional count-up animation |
| `StatChip` | Icon plus value on dark wood (Day, Cash) | `set_icon(tex)`, `set_text(text)` |
| `ProgressChip` | Shop level with REP bar | `set_level(level)`, `set_progress(current, target)` |
| `PixelButton` | Icon, label and optional second line (a price) | `pressed`, `set_busy(on)` |
| `ItemCard` | Item icon with price tag, optional defect and verified badges | `set_item(item)`, `tapped(uid)` |
| `TrendBadge` | Arrow, percent and label | `set_trend(percent: float)` |
| `OfferStepper` | Left and right arrows around an editable price. Hold to accelerate. Clamped to the valid range | `set_range(min, max, step)`, `value_changed(price)` |
| `MoodIcon` | Happy, neutral, annoyed | `set_mood(level)` |
| `SpeechBubble` | Customer line above the scene | `say(text)` |
| `DialogueBox` | Name plate and text for story scenes, tap to advance | `play(lines)`, `finished` |
| `Toast` | Short refusal or confirmation message | `show_message(text)` |
| `ConfirmDialog` | Two-button confirmation | `ask(text)`, `confirmed`, `cancelled` |
| `TabBar` | Four tabs with icon and label | `tab_selected(id)` |
| `LedgerRow` | One line of the daily summary | `set_row(label, amount, kind)` |

## 7. Trade dialog details

- The accept button reads **Buy** with the customer's current asking price when the customer is selling, and **Sell** with the customer's current offer when the customer is buying. The mockup shows the player's offer on the Buy button; this plan changes that so the button always states the price that will actually be paid (P8).
- **Counter** sends the value in the offer stepper.
- **Inspect** is a small button beside the item icon showing its fee. After use it becomes a "Verified" or "Defect" badge.
- **Pass** sits on the right, separated from Buy by Counter, so the two are never adjacent.
- Customer price is `negative` red when the player is buying and `positive` green when selling. Estimated value is always `ink` with a small badge when verified.

## 8. Motion

Short and functional: 120 ms button press, 200 ms panel slide, a count-up on cash changes, a small bounce on the item card when it lands on the shelf. No motion is required to understand a result. A setting to reduce motion is not planned for the prototype.

## 9. Art assets

| Asset | Size on the art grid | Notes |
|---|---|---|
| Background | 360 wide, at least 880 tall | Extra ground at the bottom for tall phones |
| Characters | about 48x64 | Animations: walk (6 frames), idle (4), talk (4), happy (4), annoyed (4). Walk is mirrored for leaving |
| Customer variety | Same base, palette swaps and hat or hair overlays | One set of animations serves every archetype |
| Item icons | 32x32 | One per item definition, reused on cards and in the trade dialog |
| UI nine-patches | varies | Panels, buttons, chips, price tags |
| Icons | 16x16 and 24x24 | Tabs, cash, calendar, magnifier, arrows, moods |

Until Aseprite art exists, placeholders are flat-colored shapes at the final sizes, named with the final file names, so swapping art needs no scene changes.

## 10. Audio

One looping day theme, one menu theme, and short effects for: button tap, cash in, cash out, customer arrives, deal, walk-away, inspection result, day end. Volume for music and effects is in Settings.
