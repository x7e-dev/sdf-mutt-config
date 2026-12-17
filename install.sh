#!/bin/sh
# ==============================================================================
# install.sh — Drop-in installer for sdf-mutt-config on SDF (NetBSD / ARPA)
#
# Uses strictly POSIX /bin/sh and base NetBSD utilities (mkdir, cp, chmod, cmp,
# date) so it runs cleanly within SDF's shell toolset without GNU extensions,
# rsync, or package managers.
#
# Safety guarantees:
#   - Never touches or overwrites ~/mail/*, ~/Mail/*, or ~/mbox
#   - Backs up any modified existing config files before replacing them
#   - Never overwrites existing local.muttrc, signature, or aliases
#
# Usage:
#   ./install.sh [--dry-run] [--force]
# ==============================================================================

set -eu
umask 077

SCRIPT_DIR="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd -P)"
TARGET_HOME="${HOME}"
DRY_RUN=0
FORCE=0
STAMP="$(date '+%Y%m%d-%H%M%S')"
BACKUP_DIR="${TARGET_HOME}/.cache/mutt/backup-${STAMP}"
BACKUPS=0

usage() {
	cat <<'EOF'
Usage: ./install.sh [options]

Install sdf-mutt-config into your SDF home directory (~/.config/mutt/).

Options:
  --dry-run   Show what would be installed without making any changes
  --force     Overwrite modified managed config files without prompting (still backs up)
  -h, --help  Show this help message
EOF
}

while [ "$#" -gt 0 ]; do
	case "$1" in
		--dry-run) DRY_RUN=1 ;;
		--force)   FORCE=1 ;;
		-h|--help)
			usage
			exit 0
			;;
		*)
			printf 'install.sh: unknown option: %s\n' "$1" >&2
			usage >&2
			exit 2
			;;
	esac
	shift
done

INTERACTIVE=0
[ -t 0 ] && INTERACTIVE=1

say_ok()   { printf '  [OK]      %s\n' "$1"; }
say_info() { printf '  [INFO]    %s\n' "$1"; }
say_warn() { printf '  [WARN]    %s\n' "$1"; }
say_dry()  { printf '  [DRY-RUN] %s\n' "$1"; }

confirm_overwrite() {
	_target="$1"
	if [ "$FORCE" -eq 1 ] || [ "$INTERACTIVE" -eq 0 ]; then
		return 0
	fi
	printf '  Overwrite existing ~/%s? (backup will be saved) [Y/n]: ' "$_target"
	if ! IFS= read -r _ans; then
		return 0
	fi
	case "$_ans" in
		[Nn]|[Nn][Oo]) return 1 ;;
		*)             return 0 ;;
	esac
}

ensure_dir() {
	_dir="$1"
	_mode="$2"
	if [ -d "$_dir" ]; then
		if [ "$DRY_RUN" -eq 0 ] && [ "$_mode" = "700" ]; then
			chmod 700 "$_dir"
		fi
		return 0
	fi
	if [ "$DRY_RUN" -eq 1 ]; then
		say_dry "mkdir -m ${_mode} ${_dir}"
	else
		mkdir -p "$_dir"
		chmod "$_mode" "$_dir"
	fi
}

install_file() {
	_rel="$1"
	_mode="$2"
	_src="${SCRIPT_DIR}/${_rel}"
	_dst="${TARGET_HOME}/${_rel}"

	if [ -f "$_dst" ] && [ ! -L "$_dst" ] && cmp -s "$_src" "$_dst"; then
		[ "$DRY_RUN" -eq 0 ] && chmod "$_mode" "$_dst"
		say_ok "unchanged ~/${_rel}"
		return 0
	fi

	if [ -e "$_dst" ] || [ -L "$_dst" ]; then
		if [ "$DRY_RUN" -eq 0 ] && ! confirm_overwrite "$_rel"; then
			say_info "skipped   ~/${_rel} (kept existing)"
			return 0
		fi
		if [ -f "$_dst" ]; then
			if [ "$DRY_RUN" -eq 1 ]; then
				say_dry "backup    ~/${_rel} -> ${BACKUP_DIR}/${_rel}"
			else
				_bparent="$(dirname -- "${BACKUP_DIR}/${_rel}")"
				mkdir -p "$_bparent"
				cp -p "$_dst" "${BACKUP_DIR}/${_rel}"
				BACKUPS=$((BACKUPS + 1))
			fi
		fi
		if [ -L "$_dst" ] && [ "$DRY_RUN" -eq 0 ]; then
			rm -f "$_dst"
		fi
	fi

	if [ "$DRY_RUN" -eq 1 ]; then
		say_dry "install   ~/${_rel} (mode ${_mode})"
		return 0
	fi

	cp "$_src" "$_dst"
	chmod "$_mode" "$_dst"
	say_ok "installed ~/${_rel} (mode ${_mode})"
}

printf 'sdf-mutt-config installer\n'
printf '  Source : %s\n' "$SCRIPT_DIR"
printf '  Target : %s\n\n' "$TARGET_HOME"

# 1. Create required directories (never touches existing files in ~/mail)
ensure_dir "${TARGET_HOME}/.config" 755
ensure_dir "${TARGET_HOME}/.config/mutt" 700
ensure_dir "${TARGET_HOME}/.config/mutt/themes" 700
ensure_dir "${TARGET_HOME}/.cache" 755
ensure_dir "${TARGET_HOME}/.cache/mutt" 700
ensure_dir "${TARGET_HOME}/.cache/mutt/headers" 700
ensure_dir "${TARGET_HOME}/.cache/mutt/tmp" 700
ensure_dir "${TARGET_HOME}/.local" 755
ensure_dir "${TARGET_HOME}/.local/bin" 700
ensure_dir "${TARGET_HOME}/.vim" 755
ensure_dir "${TARGET_HOME}/.vim/after" 755
ensure_dir "${TARGET_HOME}/.vim/after/ftplugin" 755
ensure_dir "${TARGET_HOME}/mail" 700

# 2. Install managed Mutt configuration files, themes, filter, and helpers
for _f in \
	.config/mutt/muttrc \
	.config/mutt/settings.muttrc \
	.config/mutt/bindings.muttrc \
	.config/mutt/colors.muttrc \
	.config/mutt/mailcap \
	.urlview; do
	install_file "$_f" 600
done

for _theme in "${SCRIPT_DIR}/.config/mutt/themes/"*.muttrc; do
	[ -f "$_theme" ] || continue
	_base="$(basename -- "$_theme")"
	install_file ".config/mutt/themes/${_base}" 600
done

install_file ".local/bin/mail-filter" 700
install_file ".vim/after/ftplugin/mail.vim" 644

# 3. Seed user-owned files only if missing (never overwritten on re-install)
_local_rc="${TARGET_HOME}/.config/mutt/local.muttrc"
if [ -f "$_local_rc" ]; then
	say_ok "kept existing ~/.config/mutt/local.muttrc"
elif [ "$DRY_RUN" -eq 1 ]; then
	say_dry "create    ~/.config/mutt/local.muttrc (from local.muttrc.example)"
else
	cp "${SCRIPT_DIR}/.config/mutt/local.muttrc.example" "$_local_rc"
	# If ~/mbox already exists and is non-empty, enable it in the sidebar
	if [ -s "${TARGET_HOME}/mbox" ]; then
		printf '\n# Detected existing ~/mbox during install\nmailboxes -label "mbox" "~/mbox"\n' >> "$_local_rc"
	fi
	chmod 600 "$_local_rc"
	say_ok "created   ~/.config/mutt/local.muttrc (edit realname inside)"
fi

_sig="${TARGET_HOME}/.config/mutt/signature"
if [ -f "$_sig" ]; then
	say_ok "kept existing ~/.config/mutt/signature"
elif [ "$DRY_RUN" -eq 1 ]; then
	say_dry "create    ~/.config/mutt/signature (mode 600)"
else
	if [ -f "${SCRIPT_DIR}/.config/mutt/signature" ]; then
		cp "${SCRIPT_DIR}/.config/mutt/signature" "$_sig"
	else
		printf '%s\nsdf.org/~%s\n' "${USER:-youruser}" "${USER:-youruser}" > "$_sig"
	fi
	chmod 600 "$_sig"
	say_ok "created   ~/.config/mutt/signature (edit with your name/quote)"
fi

_aliases="${TARGET_HOME}/.config/mutt/aliases"
if [ -f "$_aliases" ]; then
	say_ok "kept existing ~/.config/mutt/aliases"
elif [ "$DRY_RUN" -eq 1 ]; then
	say_dry "create    ~/.config/mutt/aliases (mode 600)"
else
	: > "$_aliases"
	chmod 600 "$_aliases"
	say_ok "created   ~/.config/mutt/aliases"
fi

if [ -f "${SCRIPT_DIR}/.vim/vimrc.example" ]; then
	if [ -f "${TARGET_HOME}/.vimrc" ] || [ -f "${TARGET_HOME}/.vim/vimrc" ]; then
		say_ok "kept existing Vim config (~/.vimrc or ~/.vim/vimrc)"
	elif [ "$DRY_RUN" -eq 1 ]; then
		say_dry "create    ~/.vimrc (baseline from .vim/vimrc.example, mode 644)"
	else
		cp "${SCRIPT_DIR}/.vim/vimrc.example" "${TARGET_HOME}/.vimrc"
		chmod 644 "${TARGET_HOME}/.vimrc"
		say_ok "created   ~/.vimrc (baseline from .vim/vimrc.example, mode 644)"
	fi
fi

if [ "$BACKUPS" -gt 0 ]; then
	say_info "Backed up ${BACKUPS} modified file(s) to ${BACKUP_DIR}"
fi

# 4. Environment checks on SDF
printf '\nEnvironment check:\n'
if [ -f "${TARGET_HOME}/.muttrc" ]; then
	say_warn "~/.muttrc exists and shadows ~/.config/mutt/muttrc."
	say_info "Run: mv ~/.muttrc ~/.muttrc.bak"
fi

_term="${TERM:-unset}"
_colors="$(tput colors 2>/dev/null || echo 0)"
case "$_colors" in
	''|*[!0-9]*) _colors=0 ;;
esac
if [ "$_colors" -lt 256 ]; then
	say_warn "TERM=${_term} reports ${_colors} colors (SDF often defaults to vt100)."
	say_info "For 256-color themes, run: export TERM=xterm-256color (and add it to ~/.profile)"
else
	say_ok "TERM=${_term} (${_colors} colors)"
fi

_locale="${LC_ALL:-${LC_CTYPE:-${LANG:-C}}}"
case "$_locale" in
	*[Uu][Tt][Ff]-8*|*[Uu][Tt][Ff]8*)
		say_ok "locale=${_locale} (UTF-8)"
		;;
	*)
		say_warn "locale=${_locale} is not UTF-8 (Unicode thread trees may render as '?' or mojibake)."
		say_info "Add 'export LC_CTYPE=en_US.UTF-8' to ~/.profile, or 'set ascii_chars = yes' to ~/.config/mutt/local.muttrc"
		;;
esac

_spool="/mail/${USER:-}"
if [ -n "${USER:-}" ] && [ -e "$_spool" ]; then
	say_ok "mail spool found at ${_spool}"
else
	say_info "mail spool ${_spool} not found yet (created on first message, or override spoolfile in local.muttrc)"
fi

for _cmd in mutt vim vi perl w3m lynx urlview; do
	if command -v "$_cmd" >/dev/null 2>&1; then
		say_ok "$(printf '%-8s -> %s' "$_cmd" "$(command -v "$_cmd")")"
	fi
done

printf '\nNext steps:\n'
printf '  1. Edit ~/.config/mutt/local.muttrc  (set your realname)\n'
printf '  2. Edit ~/.config/mutt/signature     (customize your email signature)\n'
printf '  3. Launch: mutt\n'
