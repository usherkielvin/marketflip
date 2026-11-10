# MARKETFLIP: Design System

> DRAFT from one mockup. Exact hex values, fonts, and sizes are **TBD**; derive them from the mockup in the Fable pass and record them here.

## Look

Bright, warm 2D pixel art, garage sale in a Filipino neighborhood. Nearest-neighbor filtering everywhere. Pixel-art made in Aseprite, exported as sprite sheets. No emoji in UI; use icon sprites.

## Layout (portrait 720x1280)

Top bar (logo, Day, Cash, Shop Level/REP) -> scene area -> Trade Offer panel -> inventory shelf -> bottom tab bar (Inventory, Prices/Trends, Supplies, Goals). Content must reflow on taller and shorter phones; scene area absorbs the difference.

## Components (from mockup)

- Header chips: Day, Cash (peso format), Shop Level with progress bar.
- Speech bubble (customer line).
- Trade Offer panel: item icon, name, description, demand trend badge (up/down arrow, percent, label), three value fields (Customer Ask, Your Offer with stepper arrows, Estimated Value).
- Action buttons: Buy (green, shows price), Counter (blue), Pass (red).
- Inventory shelf: horizontally scrolling item cards with price tags.
- Bottom tab bar: icon + label buttons.
- Dialogue box (name plate + text).

## Colors (indicative, to be sampled)

Wood brown panels, cream panel body, green positive, red negative, blue neutral action, gold highlight for the editable offer. Text must keep readable contrast on every panel. **TBD:** token names and values as Godot Theme resources.

## Typography

Pixel font with `₱` glyph support. **TBD:** font choice (confirm `₱` renders, otherwise import a font that has it).

## Touch

Minimum touch target about 48 dp equivalent. Buttons large and separated; Pass is never next to Buy without spacing.

## Assets

`assets/characters` (customer and player sprite sheets), `assets/items`, `assets/environments`, `assets/ui`, `assets/audio`. Placeholder colored shapes are acceptable until Aseprite art exists. Reusable scenes for customer and item cards.
