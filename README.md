# Click Cast Tooltip

<p align="center"><img src="docs/logo.png" alt="logo" width="160"></p>

See at a glance which mouse click casts which spell when you hover a unit frame (party, raid, target, focus…).

Click Cast Tooltip reads Blizzard's built-in **Click Casting** bindings and shows them, live, next to the frame you are about to click.

<!-- Screenshot: tooltip near the cursor over a party frame -->

## Features

For each click binding:

- the click and its modifiers: `LEFT`, `SHIFT + RIGHT`, `CTRL + BUTTON 4`…
- the spell name, or the macro name with the spell it currently casts;
- the spell actually cast when a talent replaces it;
- a color for the spell state on the hovered unit:
  - **red**: out of range;
  - **orange**: not usable right now;
  - **grey**: not learned;
- the resource cost, as a percentage of your maximum mana (`4 %`), as a short value (`5.5k`), or hidden;
- the remaining cooldown (`8 s`) and the charges (`1/2 6.9 s`).

The lines refresh ten times per second while you hover the frame. You can watch range and cooldowns change.

## Display modes

| Mode | Where the list appears |
|------|------------------------|
| Game tooltip | Added at the bottom of the usual unit tooltip |
| Near the cursor (default) | Separate tooltip below, above, left or right of the pointer |
| Fixed position | Separate tooltip at a place you choose on screen |

To place the fixed tooltip, type `/cct` or use the *Move the tooltip* button in the options. Drag the blue frame where you want it, then right-click it to finish.

<!-- Screenshot: options panel -->

## Options

*Esc > Options > AddOns > Click Cast Tooltip*

- **Spell display**: game tooltip, near the cursor, or fixed position.
- **Position near the cursor**: below, above, left or right.
- **Growth** (fixed position): the tooltip grows downwards or upwards.
- **Alignment** (fixed position): the tooltip is attached by its left or right edge.
- **Spell cost**: percentage of maximum mana, short value, or hidden. Other resources (rage, energy…) always show their value.
- **Show cooldown**: remaining cooldown and charges.
- **Tooltip text size**: from 8 to 20, for the separate tooltip only.
- **Shown shortcuts**: one checkbox per binding, to hide the ones you do not need.

Settings are saved per account (`ClickCastTooltipDB`).

## Requirements

You need click bindings in Blizzard's **Click Casting** window. Click Cast Tooltip only displays them: it does not create or change any binding.

## Compatibility

| Client | Interface |
|--------|-----------|
| World of Warcraft (Retail) | 12.1.0, 12.1.5, 12.1.7 |
| World of Warcraft Forever | 1.60 |

Works with Blizzard unit frames and with unit frame addons that set a `unit` on their frames.

## Installation

- With an addon manager: search for **Click Cast Tooltip** on CurseForge, Wago or WoWInterface.
- By hand: download the zip from the [GitHub releases](https://github.com/DyronBe/ClickCastTooltip/releases), then extract it into `World of Warcraft/_retail_/Interface/AddOns/` (or the folder of your client).

<!-- Links: CurseForge, Wago and WoWInterface pages once published -->

## Known limitations

- In combat, the game can return protected ("secret") values for cost, range or cooldown. They are skipped, so a line can lose its color or its cooldown until combat ends.
- The *Shown shortcuts* list in the options is built at login. After you change your click bindings, type `/reload` to see the new ones there. The tooltip itself is always up to date.
- Only mouse buttons 1 to 5 get a translated label. Other buttons show their raw name.

## Languages

English and French. Translations are welcome: open an issue or a pull request with a new block in `Locales.lua`.

## Bugs and suggestions

Open an issue on [GitHub](https://github.com/DyronBe/ClickCastTooltip/issues). Include the client (Retail or Forever), the display mode, and the Lua error if there is one (shown by BugSack, for example).

## License

[MIT](LICENSE)

---

## En français

Click Cast Tooltip affiche, au survol d'un portrait (groupe, raid, cible…), quel clic de souris lance quel sort. Il lit les raccourcis de la fenêtre **Click Casting** de Blizzard.

Pour chaque raccourci, il montre :

- le sort ou la macro ;
- le sort réellement lancé quand un talent le remplace ;
- une couleur selon l'état du sort sur l'unité survolée : rouge hors de portée, orange inutilisable, gris non appris ;
- le coût ;
- la recharge et les charges.

Il propose trois modes d'affichage :

- dans le tooltip du jeu ;
- près de la souris ;
- à une position fixe, qu'on règle avec `/cct`.

Les réglages sont dans *Échap > Options > AddOns > Click Cast Tooltip*. L'addon est traduit en français.
