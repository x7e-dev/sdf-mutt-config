# sdf-mutt-config

A drop-in [Mutt](http://www.mutt.org/) configuration built specifically for **SDF Public Access UNIX System** (`tty.sdf.org` / `arpa.sdf.org`) shell accounts.

It works directly against SDF's local mail spool (`/mail/$USER`) and `~/mail` folders, sends through `/usr/sbin/sendmail`, and needs **no** `mbsync`, `msmtp`, `notmuch`, `abook`, or `rsync`.

## What You Get

- **Works out of the box on SDF**: Automatically uses `/mail/$USER` for your inbox, `$USER@sdf.org` for your address, `~/mail` for folders (`sent-mail`, `saved-messages`, `postponed-msgs`, `Trash`), and `/usr/sbin/sendmail -oem -oi` to send mail.
- **Safe for existing mail**: `set move = no` leaves read messages in `/mail/$USER` instead of moving them to `~/mbox`. The installer never touches `~/mail/*` or `~/mbox`, backs up any modified config files, and never overwrites your `local.muttrc`, `signature`, or `aliases`.
- **Clean plain-text mail**: Strict `text/plain` outbound mail (`send_multipart_alternative = no`, `text_flowed = no`), 72-column wrapping in Vim, bottom-posted `-- ` signatures, and an attachment-forget warning (`abort_noattach`).
- **Readable terminal pager**: Includes a pure-Perl `mail-filter` that strips untrusted ANSI codes, localizes `Date:` headers, removes invisible Unicode preheader junk, and highlights inline diffs, plus a terminal-only `mailcap` (`w3m` with `lynx` fallback).
- **Vi keybindings & 11 live themes**: Switch themes on the fly (`g1`–`g5`, `gT`/`gE`/`gD`/`gL`/`gA`/`gN`), jump between mailboxes (`gi`/`gs`/`gm`), or extract URLs (`Ctrl+u`).
- **POSIX installer**: `install.sh` uses only `/bin/sh` and base NetBSD utilities (`mkdir`, `cp`, `chmod`, `cmp`, `date`).

## Step-by-Step Setup (Right from Your SDF Shell)

### 1. Log in to SDF and get the files

SSH into your SDF shell (`tty.sdf.org` or `arpa.sdf.org`), then fetch the repository:

```sh
git clone https://github.com/x7e-dev/sdf-mutt-config.git ~/sdf-mutt-config
cd ~/sdf-mutt-config
```

**No `git` on your node?** Download a release tarball directly on SDF with NetBSD's built-in `ftp` (or `curl`), then unpack it:

```sh
ftp -o sdf-mutt-config.tar.gz <tarball-url>
mkdir -p ~/sdf-mutt-config
tar -xzf sdf-mutt-config.tar.gz -C ~/sdf-mutt-config --strip-components=1
cd ~/sdf-mutt-config
```

Or push it from your local computer over SSH (no `rsync` required):

```sh
tar -C /path/to/sdf-mutt-config -cf - . | ssh youruser@arpa.sdf.org 'mkdir -p ~/sdf-mutt-config && tar -C ~/sdf-mutt-config -xf -'
```

### 2. Preview and run the installer

From `~/sdf-mutt-config` on SDF:

```sh
./install.sh --dry-run
./install.sh
```

`install.sh` will:
- Install configs into `~/.config/mutt/` (`0700`/`0600`), `~/.local/bin/mail-filter`, `~/.vim/after/ftplugin/mail.vim`, and `~/.urlview`.
- Back up any modified existing config files to `~/.cache/mutt/backup-YYYYMMDD-HHMMSS/`.
- Create `~/.config/mutt/local.muttrc`, `~/.config/mutt/signature`, `~/.config/mutt/aliases`, and a baseline `~/.vimrc` (from `.vim/vimrc.example`, enabling `filetype plugin indent on` so `mail.vim` loads) only if they do not already exist.
- Automatically add `~/mbox` to your mailbox list in `local.muttrc` if you already have a non-empty `~/mbox`.

### 3. Check for a legacy `~/.muttrc`

Mutt loads `~/.muttrc` before `~/.config/mutt/muttrc`. If `install.sh` prints a warning that `~/.muttrc` exists, move it out of the way:

```sh
mv ~/.muttrc ~/.muttrc.bak
```

### 4. Set your name and signature

Set your display name in `~/.config/mutt/local.muttrc`:

```sh
${EDITOR:-vi} ~/.config/mutt/local.muttrc
```

Change the `realname` line:

```muttrc
set realname = "Your Name"
```

Then edit `~/.config/mutt/signature` with your own name, URL, or sign-off (Mutt adds the `-- ` line automatically):

```sh
${EDITOR:-vi} ~/.config/mutt/signature
```

### 5. Launch Mutt

```sh
mutt
```

Your inbox (`/mail/$USER`) opens immediately; press `gm` (or `y`) to browse your `~/mail` folders, `gi` for Inbox, and `gs` for Sent.

## Keybindings

| Key | Context | Action |
|---|---|---|
| `j` / `k` | Index, Pager | Next / previous message (index) or scroll line-by-line (pager) |
| `gg` / `G` | Index, Pager | Jump to top / bottom |
| `Space` | Index | Collapse / expand thread |
| `m` / `r` / `R` | Index, Pager | New mail / reply / group reply |
| `gr` | Index, Pager | Recall postponed draft |
| `gd` / `gt` | Index | Sort flat by date descending / threaded |
| `gi` / `gs` / `gm` | Index, Pager | Go to Inbox / Sent / browse all mailboxes |
| `g1`–`g5` | Index, Pager | Switch primary 256-color dark themes (`g5` = Cobalt Steel default) |
| `gT` `gE` `gD` `gL` `gA` `gN` | Index, Pager | Switch Twilight / Ember / Dark / Light / Adaptive / Tokyo Night (16-color) |
| `gp` / `gP` | Pager | Full-screen pager / 12-line split view |
| `gh` | Index, Pager | Toggle top help bar |
| `Ctrl+u` | Index, Pager | Extract and open URLs (`urlscan` or `urlview` -> `w3m`/`lynx`) |
| `v` then `V` | Attachment | Open HTML attachment interactively in `w3m` or `lynx` |
| `gv` | Index, Pager | Verify PGP / S/MIME signature on demand |

## Common SDF Tweaks

All personal tweaks go in `~/.config/mutt/local.muttrc` so re-running `./install.sh` never overwrites them.

- **Alpine / Pine coexistence**: Default `record` (`+sent-mail`) and `postponed` (`+postponed-msgs`) match Alpine's folder names inside `~/mail` so you don't end up with duplicate folders.
- **Different spool or MetaArray `~/Maildir`**: If your account uses `/var/mail/$USER` or `procmail` + `~/Maildir`, uncomment the Maildir block in `~/.config/mutt/local.muttrc` (see `.config/mutt/local.muttrc.example`).
- **No colors (`TERM=vt100`)**: SDF shell accounts often default to `TERM=vt100` (monochrome). Add `export TERM=xterm-256color` to your `~/.profile` on SDF (or run `TERM=xterm-256color mutt`) to enable the 256-color themes. If your SSH client is limited to 16 colors, press `gN` inside Mutt or add `source "~/.config/mutt/themes/tokyo-night.muttrc"` to `~/.config/mutt/local.muttrc`.
- **Custom editor**: `settings.muttrc` uses `vim` if available and falls back to `$EDITOR` or `vi`. Override it in `local.muttrc` with `set editor = "nano"` (or `mg`, `nvi`, etc.).

## License

0BSD (BSD Zero Clause License) — see [LICENSE](LICENSE).
