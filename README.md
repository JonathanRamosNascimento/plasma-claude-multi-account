# Claude Multi Account

A KDE Plasma 6 widget that shows Claude Code usage limits (5-hour session and
weekly) for **several accounts at once**, right in your panel. Handy if you keep
separate `CLAUDE_CONFIG_DIR` folders, for example one for work and one for
personal use.

*Widget para KDE Plasma 6 que mostra no painel o consumo do Claude Code de várias
contas ao mesmo tempo. A interface aparece em português quando o sistema está em
português.*

![Panel view and popup, with sample data](docs/screenshot.png)

> This is an unofficial project, not affiliated with or endorsed by Anthropic.
> "Claude" is a trademark of Anthropic. It relies on an undocumented endpoint
> that may change or stop working at any time.

## Features

- One line per account in the panel; extra accounts go into new columns
- Bars turn gradually from green to yellow, orange and red as you approach a limit
- Popup with reset times, per-model weekly limits and extra usage credits
- Add, remove and reorder accounts in the settings
- English and Brazilian Portuguese

## Requirements

- Linux with KDE Plasma 6 (developed on 6.8)
- Python 3, standard library only (developed on 3.14)
- Claude Code signed in with a Claude subscription in each folder you add

## Install

    git clone https://github.com/JonathanRamosNascimento/plasma-claude-multi-account.git
    cd plasma-claude-multi-account
    kpackagetool6 -t Plasma/Applet -i package

Then right-click the panel → *Add Widgets* → **Claude Multi Account**.

To update after pulling new changes:

    kpackagetool6 -t Plasma/Applet -u package
    systemctl --user restart plasma-plasmashell

To remove it:

    kpackagetool6 -t Plasma/Applet -r io.github.jonathanramosnascimento.claudemultiaccount

## Accounts

Open the popup and click **Configure accounts**. Each account has a folder (the
same one you set in `CLAUDE_CONFIG_DIR`), plus an optional name and panel tag.
Only `~/.claude` is configured by default. A second account can be created with:

    CLAUDE_CONFIG_DIR=~/.claude-work claude

## Privacy and behaviour

- For each folder, the widget reads the OAuth access token from
  `.credentials.json` and sends it only to
  `https://api.anthropic.com/api/oauth/usage`. It never writes that file.
- Results are cached in `~/.cache/plasma-claude-multi-account/`. The cache holds
  usage figures and account identifiers, not tokens.
- When a token has expired, no request is made: the last known value stays on
  screen, marked with ⚠. **Renew session** starts the `claude` CLI for that
  account in the background, types nothing, and stops it once the CLI has
  refreshed the token.
- When the API answers HTTP 429, the widget waits as long as it asks, even if you
  click *Refresh now*.

## Limitations

The layout is not adapted to vertical panels.

## Development

    python3 -B -m unittest discover -s tests
    QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input tests/tst_config.qml

The screenshot is rendered from sample data:

    QT_QPA_PLATFORM=offscreen QT_QPA_PLATFORMTHEME=kde QT_QUICK_CONTROLS_STYLE=org.kde.desktop \
    QT_SCALE_FACTOR=2 LANGUAGE=en LC_ALL=en_US.UTF-8 \
        qml6 tests/screenshot.qml -- docs/screenshot.png

Interface strings are written in English in the code; translations live in
`package/contents/ui/i18n.js`. The color scale is `usageHue` in
`package/contents/ui/format.js`. Code comments are in Portuguese.

## Acknowledgements

[izll/plasma-claude-usage](https://github.com/izll/plasma-claude-usage) showed how
to query usage from a Plasma widget and inspired this one.

## License

[MIT](LICENSE)
