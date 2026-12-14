# ![Kansō for JetBrains IDEs](screenshots/kanso.webp)

Three dark themes and one light theme, generated from
[kanso.nvim](https://github.com/webhooked/kanso.nvim). Each extends JetBrains'
Islands UI and selects a matching editor color scheme. Requires IntelliJ
Platform 2025.3 (build 253) or later.

[Download the plugin](https://github.com/midsorbet/kanso-jetbrains/releases/latest) ·
[Install](#install) · [How the colors are made](#how-the-colors-are-made)

> [!WARNING]
> **This project is entirely vibecoded.**
>
> LLMs (Anthropic Claude and OpenAI Codex, through the OMP coding agent)
> wrote the code, tests, and documentation. The owner steered the work and
> looked at the result in an IDE. Nobody has reviewed the code line by line.
> The tests check only the named properties. Use it at your own risk; see
> [LICENSE](LICENSE) for the provenance record and the LLM disclaimer.

## Themes

Compare the same [Scala file](tests/Swatch.scala) in IntelliJ IDEA 2026.3.1
(IU-263.8311.190) with Scala 2026.3.33. Select a screenshot to see it at full size.

| Kanso Zen · darkest | Kanso Ink · dark |
| :---: | :---: |
| [![Kanso Zen with a near-black editor and project tree](screenshots/zen.png)](screenshots/zen.png) | [![Kanso Ink with a charcoal editor and project tree](screenshots/ink.png)](screenshots/ink.png) |
| **Kanso Mist · lightest dark** | **Kanso Pearl · light** |
| [![Kanso Mist with a slate editor and project tree](screenshots/mist.png)](screenshots/mist.png) | [![Kanso Pearl with a warm white editor and project tree](screenshots/pearl.png)](screenshots/pearl.png) |

## Install

1. Download `kanso-jetbrains-<version>.jar` from the
   [latest release](https://github.com/midsorbet/kanso-jetbrains/releases/latest).
2. In **Settings → Plugins**, open the gear menu, choose **Install Plugin from
   Disk**, and select the JAR. Restart the IDE if prompted.
3. In **Settings → Appearance & Behavior → Appearance**, choose **Kanso Zen**,
   **Kanso Ink**, **Kanso Mist**, or **Kanso Pearl**.

To build from source instead, run `nix build` and install the JAR from `result/`.

## How the colors are made

- `palette/kanso.json` is exported from kanso.nvim with Neovim
  (`nix run .#export-palette`). It holds the palette and kanso.nvim's resolved
  roles for each variant: `ui`, `syn`, `diag`, `diff`, `vcs`, and `term`. The
  `palette` flake check fails when the file differs from the pinned kanso.nvim.
- `src/kanso_jetbrains/ui_theme.py` redefines the named colors and color ramps
  that the Islands themes paint with. Aliases follow the variant: tabs and tool
  windows match the editor, and selected buttons use the accent. Literal colors
  get the Kansō value of the closest ramp color. Text that would fall below
  4.5:1 on its background is moved toward Kansō's lightest or darkest color.
- `src/kanso_jetbrains/editor_scheme.py` maps kanso.nvim's highlight groups to
  IntelliJ attributes. Entries of the parent scheme (Default or Darcula, with
  the attributes that bundled plugins add) that the mapping does not cover
  inherit the matching `DEFAULT_*` attribute or get remapped colors. Code below
  3:1 is moved the same way; in Pearl this darkens the orange warning color.
- The Scala plugin is not bundled with the IDE, so its keys would fall back to
  Java's static-field and Darcula's type-parameter styles, and its own scheme
  additions to stock colors. The schemes set every key of its highlighter
  (`scala_attributes`), following kanso.nvim's tree-sitter groups.
  `intellij/<build>/scala-plugin.json` holds those keys and additions for the
  plugin release of the pinned build.
- A few UI choices are not in kanso.nvim: the accent color (the VS Code badge
  color for the dark variants, Pearl's function blue for Pearl), Pearl's
  selection color (the VS Code selection color), and tighter spacing in
  compact density (2 px between islands instead of 4, 10 px corners instead
  of 16).

## Tests

```sh
nix flake check
```

The flake checks do not open an IDE. `src/kanso_jetbrains/intellij.py` follows
the IDE's theme loading code (`UIThemeBean.kt`, `UITheme.kt`, `ColorMap.kt`):
it merges a theme over its parent chain and resolves color names. `intellij/<build>/` holds
the parent themes and schemes of the pinned IDE build. The tests check that,
after the merge:

- no stock JetBrains color remains in the UI or the editor;
- every foreground has 4.5:1 against its background in the UI and 3:1 in the
  editor (the ANSI color slots are exempt);
- every color name resolves (IntelliJ makes an unknown name transparent);
- the jar contains every file that `plugin.xml` and the themes reference.

`tests/test_contrast.py` checks the contrast repair with
[Hypothesis](https://hypothesis.readthedocs.io) for any colors, not only the
current palette: the result always reaches the minimum, readable pairs stay
unchanged, and in the editor Kansō's lightest or darkest color is enough on any
background. To run the tests outside Nix, use `nix develop`.

JetBrains' Plugin Verifier checks the plugin against an installed IDE:

```sh
nix run .#verify -- "/Applications/IntelliJ IDEA.app/Contents"
```

On x86_64 Linux with KVM and an `intellij-lab` checkout at the matching
IDE and Scala pins, run the optional desktop check:

```sh
nix build -L --impure -f tests/idea-vm.nix --arg lab ../ide-research/intellij-lab -o result-idea
```

The isolated NixOS guest opens `tests/Swatch.scala` with an offline Scala SDK
and switches through all four themes unattended. It waits for code analysis,
checks for editor errors, and compares the active scheme, Scala keyword color,
tabs, tool windows, frame, and selected button with the palette.

The gallery uses the resulting 2440 × 1600 screenshots. To refresh it, review
`result-idea/{zen,ink,mist,pearl}.png` for layout and stray dialogs, then copy
those four files to `screenshots/`. The images are not part of the plugin JAR.

## Updating

- kanso.nvim: change the `kanso-nvim` input revision, run
  `nix run .#export-palette`, and review the palette diff.
- IDE build: run `scripts/update-intellij.sh <build> <IDE home> [Scala plugin zip]`
  from the project root. The script checks the installed build and extracts
  the parent themes and schemes from it. Supply the locked Scala zip to refresh
  offline, or omit it to download a compatible release from Marketplace.
  Update `BUILD` in `src/kanso_jetbrains/intellij.py`, retire the old snapshot,
  and run the checks above. A new Scala key fails the tests until the schemes set it.

## License

Original project material is licensed under **`MIT OR LicenseRef-VIBE-1.0`**,
at your choice. See [LICENSE](LICENSE) and the full texts in
[LICENSES](LICENSES). Choosing MIT does not require VIBE's
modification-provenance disclosure. VIBE is not OSI-approved and has no SPDX
License List identifier.

The colors come from kanso.nvim (MIT). The files in `intellij/` are copied from
JetBrains IntelliJ IDEA (Apache-2.0); see `intellij/NOTICE`.
