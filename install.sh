#!/usr/bin/env bash
#
# Fedora installer for these dotfiles.
#
# Installs the packages the configurations need, the fonts and icon themes
# they reference, and then stows the dotfiles for the chosen window manager:
#
#   niri                  shared dotfiles + niri + DMS (Dux Modular Shell)
#   hyprland / jakoolit   shared dotfiles + JaKooLit Hyprland configuration
#   hyprland / hyde       shared dotfiles + HyDE Hyprland configuration
#
# Usage: ./install.sh [options]

set -Eeuo pipefail

DOTFILES_DIR=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
ICON_DIR="${HOME}/.local/share/icons"
FONT_DIR="${HOME}/.local/share/fonts"
BIN_DIR="${HOME}/.local/bin"

NERD_FONTS_VERSION="3.4.0"
BIBATA_VERSION="2.0.7"
RMPC_VERSION="0.12.0"

WM=""
FLAVOR=""
ASSUME_YES=0
DRY_RUN=0
SKIP_ICONS=0
SKIP_FONTS=0

COLOR_BLUE=$'\e[1;34m'
COLOR_YELLOW=$'\e[1;33m'
COLOR_RED=$'\e[1;31m'
COLOR_RESET=$'\e[0m'

log() { printf '%s==>%s %s\n' "$COLOR_BLUE" "$COLOR_RESET" "$*"; }
warn() { printf '%swarning:%s %s\n' "$COLOR_YELLOW" "$COLOR_RESET" "$*" >&2; }
die() { printf '%serror:%s %s\n' "$COLOR_RED" "$COLOR_RESET" "$*" >&2; exit 1; }

run() {
  if ((DRY_RUN)); then
    printf '    [dry-run] %s\n' "$*"
  else
    "$@"
  fi
}

usage() {
  cat <<'EOF'
Usage: ./install.sh [options]

Options:
  -y, --yes             Accept the defaults instead of prompting
      --wm WM           niri | hyprland
      --flavor FLAVOR   jakoolit | hyde (only used with --wm hyprland)
      --skip-icons      Do not download the icon/cursor themes
      --skip-fonts      Do not install fonts
      --dry-run         Print what would be done without changing anything
  -h, --help            Show this help
EOF
}

parse_args() {
  while (($#)); do
    case "$1" in
      -y | --yes) ASSUME_YES=1 ;;
      --wm) WM=${2:?--wm requires a value}; shift ;;
      --wm=*) WM=${1#*=} ;;
      --flavor) FLAVOR=${2:?--flavor requires a value}; shift ;;
      --flavor=*) FLAVOR=${1#*=} ;;
      --skip-icons) SKIP_ICONS=1 ;;
      --skip-fonts) SKIP_FONTS=1 ;;
      --dry-run) DRY_RUN=1 ;;
      -h | --help) usage; exit 0 ;;
      *) die "unknown option: $1 (try --help)" ;;
    esac
    shift
  done
}

require_fedora() {
  # shellcheck disable=SC1091
  source /etc/os-release
  [[ ${ID:-} == fedora ]] ||
    die "this installer targets Fedora, but the system reports '${PRETTY_NAME:-unknown}'"
}

require_normal_user() {
  ((EUID != 0)) || die "run this as your normal user, not as root (sudo is used for packages)"
}

choose() {
  local prompt=$1
  shift
  local -a options=("$@")
  local i choice

  {
    printf '\n%s\n' "$prompt"
    for i in "${!options[@]}"; do
      printf '  %d) %s\n' "$((i + 1))" "${options[$i]}"
    done
  } >&2

  while true; do
    read -r -p "Selection [1]: " choice || choice=1
    choice=${choice:-1}
    if [[ $choice =~ ^[0-9]+$ ]] && ((choice >= 1 && choice <= ${#options[@]})); then
      printf '%s\n' "${options[$((choice - 1))]}"
      return
    fi
    warn "enter a number from 1 to ${#options[@]}"
  done
}

select_target() {
  if [[ -z $WM ]]; then
    if ((ASSUME_YES)); then
      WM=niri
    else
      WM=$(choose "Which window manager?" niri hyprland)
    fi
  fi

  case $WM in
    niri) FLAVOR="" ;;
    hyprland)
      if [[ -z $FLAVOR ]]; then
        if ((ASSUME_YES)); then
          FLAVOR=jakoolit
        else
          FLAVOR=$(choose "Which Hyprland configuration?" jakoolit hyde)
        fi
      fi
      case $FLAVOR in
        jakoolit | hyde) ;;
        *) die "--flavor must be 'jakoolit' or 'hyde'" ;;
      esac
      ;;
    *) die "--wm must be 'niri' or 'hyprland'" ;;
  esac
}

enable_copr() {
  local copr=$1
  local id=${copr/\//:}
  local repo="/etc/yum.repos.d/_copr:copr.fedorainfracloud.org:${id}.repo"

  if [[ ! -f $repo ]]; then
    repo="/etc/yum.repos.d/_copr:copr.fedorainfracloud.org:${id,,}.repo"
  fi
  if [[ -f $repo ]] && grep -q '^enabled=1' "$repo"; then
    log "COPR already enabled: $copr"
    return
  fi

  log "enabling COPR: $copr"
  run sudo dnf -y copr enable "$copr"
}

dnf_install() {
  run sudo dnf install -y "$@"
}

download() {
  curl -fL --retry 3 --connect-timeout 15 -o "$2" "$1"
}

install_font_archive() {
  local name=$1 url=$2 target="${FONT_DIR}/$1"
  local tmp

  if [[ -d $target ]] && [[ -n $(ls -A "$target" 2>/dev/null) ]]; then
    log "font already installed: $name"
    return
  fi
  if ((DRY_RUN)); then
    log "[dry-run] install font: $name"
    return
  fi

  tmp=$(mktemp -d)
  if ! download "$url" "$tmp/font.tar.xz"; then
    rm -rf "$tmp"
    warn "could not download font: $name"
    return
  fi
  mkdir -p "$target"
  if ! tar -xJf "$tmp/font.tar.xz" -C "$target"; then
    rm -rf "$tmp" "$target"
    warn "could not extract font: $name"
    return
  fi
  rm -rf "$tmp"
  log "installed font: $name"
}

install_font_file() {
  local name=$1 url=$2 file=$3
  local target="${FONT_DIR}/$name"

  if [[ -f $target/$file ]]; then
    log "font already installed: $name"
    return
  fi
  if ((DRY_RUN)); then
    log "[dry-run] install font: $name"
    return
  fi

  mkdir -p "$target"
  if ! download "$url" "$target/$file"; then
    rm -f "$target/$file"
    warn "could not download font: $name"
    return
  fi
  log "installed font: $name"
}

install_icon_archive() {
  local name=$1 url=$2
  local tmp src

  if [[ -d "${ICON_DIR}/$name" ]]; then
    log "icon theme already installed: $name"
    return
  fi
  if ((DRY_RUN)); then
    log "[dry-run] install icon theme: $name"
    return
  fi

  tmp=$(mktemp -d)
  if ! download "$url" "$tmp/theme.tar.xz" || ! tar -xf "$tmp/theme.tar.xz" -C "$tmp"; then
    rm -rf "$tmp"
    warn "could not download or extract icon theme: $name"
    return
  fi
  src=$(find "$tmp" -type f -name index.theme -printf '%h\n' | head -n 1)

  if [[ -z $src ]]; then
    rm -rf "$tmp"
    warn "no index.theme found in the $name archive, skipping"
    return
  fi

  rm -rf "${ICON_DIR:?}/$name"
  cp -a "$src" "${ICON_DIR}/$name"
  rm -rf "$tmp"
  log "installed icon theme: $name"
}

clone_repo() {
  local url=$1 dest=$2
  git clone --depth=1 --quiet "$url" "$dest"
}

install_nerd_fonts() {
  local base="https://github.com/ryanoasis/nerd-fonts/releases/download/v${NERD_FONTS_VERSION}"

  install_font_archive JetBrainsMono "${base}/JetBrainsMono.tar.xz"
  install_font_archive FiraCode "${base}/FiraCode.tar.xz"
}

install_extra_fonts() {
  # Hyprlock uses Alfa Slab One; it is not packaged for Fedora.
  install_font_file AlfaSlabOne \
    "https://raw.githubusercontent.com/google/fonts/main/ofl/alfaslabone/AlfaSlabOne-Regular.ttf" \
    AlfaSlabOne-Regular.ttf
}

install_bibata_cursors() {
  local variant
  local -a variants=(
    Bibata-Modern-Amber Bibata-Modern-Amber-Right
    Bibata-Modern-Classic Bibata-Modern-Classic-Right
    Bibata-Modern-Ice Bibata-Modern-Ice-Right
    Bibata-Original-Amber Bibata-Original-Amber-Right
    Bibata-Original-Classic Bibata-Original-Classic-Right
    Bibata-Original-Ice Bibata-Original-Ice-Right
  )

  for variant in "${variants[@]}"; do
    install_icon_archive "$variant" \
      "https://github.com/ful1e5/Bibata_Cursor/releases/download/v${BIBATA_VERSION}/${variant}.tar.xz"
  done
}

install_tela_icons() {
  local tmp

  if [[ -d "${ICON_DIR}/Tela-circle-purple" ]]; then
    log "icon theme already installed: Tela-circle"
    return
  fi
  if ((DRY_RUN)); then
    log "[dry-run] install icon theme: Tela-circle (all colors)"
    return
  fi

  tmp=$(mktemp -d)
  if ! clone_repo https://github.com/vinceliuice/Tela-circle-icon-theme "$tmp/tela" ||
    ! (cd "$tmp/tela" && ./install.sh -a >/dev/null); then
    rm -rf "$tmp"
    warn "could not install Tela-circle"
    return
  fi
  rm -rf "$tmp"
  log "installed icon themes: Tela-circle"
}

install_nordzy_icons() {
  local tmp

  if [[ -d "${ICON_DIR}/Nordzy" ]]; then
    log "icon theme already installed: Nordzy"
    return
  fi
  if ((DRY_RUN)); then
    log "[dry-run] install icon theme: Nordzy"
    return
  fi

  tmp=$(mktemp -d)
  if ! clone_repo https://github.com/MolassesLover/Nordzy-icon "$tmp/nordzy" ||
    ! (cd "$tmp/nordzy" && ./install.sh >/dev/null); then
    rm -rf "$tmp"
    warn "could not install Nordzy"
    return
  fi
  rm -rf "$tmp"
  log "installed icon theme: Nordzy"
}

install_gruvbox_plus_icons() {
  local tmp

  if [[ -d "${ICON_DIR}/Gruvbox-Plus-Dark" ]]; then
    log "icon theme already installed: Gruvbox-Plus"
    return
  fi
  if ((DRY_RUN)); then
    log "[dry-run] install icon themes: Gruvbox-Plus-Dark/Light"
    return
  fi

  tmp=$(mktemp -d)
  if ! clone_repo https://github.com/SylEleuth/gruvbox-plus-icon-pack "$tmp/gruvbox"; then
    rm -rf "$tmp"
    warn "could not install Gruvbox-Plus"
    return
  fi
  cp -a "$tmp/gruvbox/Gruvbox-Plus-Dark" "$tmp/gruvbox/Gruvbox-Plus-Light" "$ICON_DIR/"
  rm -rf "$tmp"
  log "installed icon themes: Gruvbox-Plus-Dark, Gruvbox-Plus-Light"
}

install_beautyline_icons() {
  # The original EliverLara repository is gone; this fork publishes the last
  # release as a tarball asset.
  install_icon_archive BeautyLine \
    "https://github.com/likeofollow/BeautyLine/releases/download/V1.3/BeautyLine.tar.gz"
}

install_icons() {
  log "installing icon and cursor themes"
  ((DRY_RUN)) || mkdir -p "$ICON_DIR"
  install_bibata_cursors
  install_tela_icons
  install_nordzy_icons
  install_gruvbox_plus_icons
  install_beautyline_icons
  warn "Gruvbox-Retro: the GTK theme ships with the HyDE package; the cursor theme has no maintained upstream and is skipped"
}

install_rmpc() {
  local tmp url bin arch

  if command -v rmpc >/dev/null 2>&1; then
    log "rmpc already installed"
    return
  fi

  arch=$(uname -m)
  if [[ $arch != x86_64 ]]; then
    warn "no prebuilt rmpc for $arch; install it with: cargo install rmpc"
    return
  fi
  if ((DRY_RUN)); then
    log "[dry-run] install rmpc binary"
    return
  fi

  url="https://github.com/mierak/rmpc/releases/download/v${RMPC_VERSION}/rmpc-v${RMPC_VERSION}-x86_64-unknown-linux-gnu.tar.gz"
  tmp=$(mktemp -d)
  if ! download "$url" "$tmp/rmpc.tar.gz" || ! tar -xzf "$tmp/rmpc.tar.gz" -C "$tmp"; then
    rm -rf "$tmp"
    warn "could not download rmpc"
    return
  fi
  bin=$(find "$tmp" -type f -name rmpc -perm -u+x | head -n 1)
  if [[ -z $bin ]]; then
    rm -rf "$tmp"
    warn "could not find the rmpc binary in the archive"
    return
  fi
  mkdir -p "$BIN_DIR"
  install -m 755 "$bin" "$BIN_DIR/rmpc"
  rm -rf "$tmp"
  log "installed rmpc to $BIN_DIR/rmpc"
}

install_pyprland() {
  if command -v pypr >/dev/null 2>&1; then
    log "pyprland already installed"
    return
  fi

  if ! command -v pipx >/dev/null 2>&1; then
    warn "pipx is missing; install pyprland with: pipx install pyprland"
    return
  fi

  run pipx install pyprland || warn "pyprland installation failed; run: pipx install pyprland"
}

install_wlr_which_key() {
  if command -v wlr-which-key >/dev/null 2>&1; then
    log "wlr-which-key already installed"
    return
  fi

  if ! command -v cargo >/dev/null 2>&1; then
    warn "wlr-which-key is not packaged for Fedora; install Rust and run:"
    warn "  cargo install --locked --git https://github.com/maximbaz/wlr-which-key"
    return
  fi

  log "building wlr-which-key with cargo (this can take a minute)"
  CARGO_HOME="${CARGO_HOME:-${HOME}/.local/share/cargo}"
  run env CARGO_HOME="$CARGO_HOME" cargo install --locked \
    --git https://github.com/maximbaz/wlr-which-key ||
    warn "wlr-which-key build failed"
}

install_tmux_plugins() {
  local tpm="${HOME}/.config/tmux/plugins/tpm"

  if [[ ! -d $tpm ]]; then
    if ((DRY_RUN)); then
      log "[dry-run] clone tmux plugin manager"
    else
      mkdir -p "$(dirname "$tpm")"
      run git clone --depth=1 --quiet https://github.com/tmux-plugins/tpm "$tpm"
    fi
  else
    log "tmux plugin manager already present"
  fi

  if ((!DRY_RUN)) && [[ -x "$tpm/bin/install_plugins" ]]; then
    "$tpm/bin/install_plugins" >/dev/null 2>&1 ||
      warn "could not install tmux plugins; run prefix + I inside tmux"
  fi
}

setup_shell() {
  local zsh_path

  if ! grep -qs 'ZDOTDIR' "${HOME}/.zshenv" 2>/dev/null; then
    log "configuring ~/.zshenv to use ~/.config/zsh"
    if ((!DRY_RUN)); then
      cat >>"${HOME}/.zshenv" <<'EOF'

export ZDOTDIR="$HOME/.config/zsh"
[[ -f "$ZDOTDIR/.zshenv" ]] && source "$ZDOTDIR/.zshenv"
EOF
    fi
  else
    log "~/.zshenv already configures ZDOTDIR"
  fi

  zsh_path=$(command -v zsh || true)
  if [[ -n $zsh_path ]] && [[ ${SHELL:-} != "$zsh_path" ]]; then
    log "setting the login shell to zsh"
    run sudo chsh -s "$zsh_path" "$(id -un)" ||
      warn "could not change the login shell; run: chsh -s $zsh_path"
  fi
}

stow_dotfiles() {
  local -a shared_pkgs=(
    bat btop kanata kitty mpd mpv nvim opencode rmpc scripts starship
    tmux wlr-which-key yazi zellij zsh
  )
  local target_pkg

  case $WM in
    niri) target_pkg=niri ;;
    hyprland) target_pkg=$FLAVOR ;;
  esac

  log "removing links from previously stowed window managers"
  local pkg
  for pkg in niri jakoolit hyde; do
    if ((DRY_RUN)); then
      printf '    [dry-run] stow -D %s\n' "$pkg"
    else
      stow --no-folding -D -d "$DOTFILES_DIR" -t "$HOME" "$pkg" 2>/dev/null || true
    fi
  done

  log "stowing shared dotfiles"
  if ((DRY_RUN)); then
    printf '    [dry-run] stow %s\n' "${shared_pkgs[*]}"
  elif ! stow --no-folding -v -d "$DOTFILES_DIR" -t "$HOME" "${shared_pkgs[@]}"; then
    die "stow could not link the shared dotfiles; move the conflicting files aside and run the installer again"
  fi

  log "stowing $target_pkg"
  if ((DRY_RUN)); then
    printf '    [dry-run] stow %s\n' "$target_pkg"
  else
    # Both Hyprland flavours ship a kitty configuration; the shared kitty
    # package is the one that is actually used, so skip the flavour's copy.
    # HyDE also writes absolute "wall.set" links at runtime, which stow cannot
    # copy; they are recreated by the theme switcher. Its GTK assets link is
    # created against /usr/share by post_install.
    stow --no-folding -v -d "$DOTFILES_DIR" -t "$HOME" \
      --ignore='kitty$' \
      --ignore='wall\.set$' \
      --ignore='\.config/gtk-3\.0/assets$' \
      "$target_pkg" ||
      die "stow could not link $target_pkg; move the conflicting files aside and run the installer again"
  fi
}

post_install() {
  if ((!DRY_RUN)); then
    fc-cache -f >/dev/null 2>&1 || true
  fi

  ((DRY_RUN)) || mkdir -p "${HOME}/Pictures/wallpapers"

  if [[ $WM == hyprland && $FLAVOR == hyde ]]; then
    # HyDE's GTK theme links its assets from the adw-gtk3 theme; the repo
    # carries an absolute link, so recreate it here instead of stowing it.
    if ((DRY_RUN)); then
      printf '    [dry-run] link hyde gtk-3.0 assets\n'
    else
      mkdir -p "${HOME}/.config/gtk-3.0"
      ln -sfn /usr/share/themes/adw-gtk3/gtk-3.0/assets "${HOME}/.config/gtk-3.0/assets"
    fi
  fi

  if [[ $WM == niri ]] && command -v dms >/dev/null 2>&1; then
    log "binding the DMS service to niri"
    if ((DRY_RUN)); then
      printf '    [dry-run] dms systemd enable\n'
    else
      dms systemd enable || warn "could not enable the DMS service; run 'dms systemd enable' after logging in"
    fi
  fi
}

summary() {
  cat <<EOF

Installation complete.

  Window manager : $WM${FLAVOR:+ ($FLAVOR)}
  Dotfiles       : $DOTFILES_DIR

Next steps:
  - log out and pick the session in your display manager
  - nvim installs its plugins on first launch
  - add wallpapers to ~/Pictures/wallpapers
EOF
}

main() {
  parse_args "$@"
  require_fedora
  require_normal_user

  select_target

  if ((!DRY_RUN)); then
    sudo -v
  fi

  log "window manager: $WM${FLAVOR:+ ($FLAVOR)}"

  # dnf-plugins-core provides 'dnf copr'.
  dnf_install dnf-plugins-core

  local -a coprs=(
    lihaohong/yazi
    atim/starship
    arcticlore/candy
  )
  local -a packages=(
    stow git curl wget2-wget unzip tar 7zip jq less file which
    zsh starship fzf zoxide ripgrep fd-find bat btop fastfetch cava eza
    neovim kitty kitty-terminfo tmux zellij yazi mpv mpd libmpdclient
    ffmpeg ffmpegthumbnailer ImageMagick poppler-utils parallel
    tree-sitter-cli gcc gcc-c++ make python3 python3-pillow pipx
    xdg-desktop-portal xdg-desktop-portal-gtk xdg-user-dirs
    pipewire pipewire-alsa pipewire-pulseaudio wireplumber
    pavucontrol pamixer playerctl
    NetworkManager network-manager-applet bluez bluez-tools blueman
    brightnessctl upower
    wl-clipboard cliphist wtype libsecret libnotify
    grim slurp swappy swaybg swayidle
    jetbrains-mono-fonts fira-code-fonts google-rubik-fonts
    rsms-inter-fonts aajohan-comfortaa-fonts fontawesome-fonts-all
    google-noto-color-emoji-fonts gdouros-symbola-fonts
    adw-gtk3-theme gtk-murrine-engine sassc kvantum qt5ct qt6ct
    qt5-qtwayland qt6-qtwayland
  )

  case $WM in
    niri)
      coprs+=(yalter/niri duxlabs/dux-repo duxlabs/dms)
      packages+=(niri quickshell dms matugen cliphist cava qt6-qtmultimedia)
      ;;
    hyprland)
      coprs+=(pm4rcin/Hyprland alebastr/sway-extras trs-sod/swaylock-effects)
      packages+=(
        hyprland hypridle hyprlock hyprpaper hyprpicker hyprpolkitagent
        xdg-desktop-portal-hyprland
        waybar rofi SwayNotificationCenter swww wallust wlogout
        matugen swaylock-effects dunst udiskie nwg-look
      )
      ;;
  esac

  local copr
  for copr in "${coprs[@]}"; do
    enable_copr "$copr"
  done

  log "installing packages"
  dnf_install "${packages[@]}"

  if ((!SKIP_FONTS)); then
    log "installing fonts"
    mkdir -p "$FONT_DIR"
    install_nerd_fonts
    install_extra_fonts
  fi

  if ((!SKIP_ICONS)); then
    install_icons
  fi

  if [[ $WM == hyprland ]]; then
    install_pyprland
  fi

  install_rmpc
  install_wlr_which_key
  setup_shell
  stow_dotfiles
  install_tmux_plugins
  post_install

  summary
}

main "$@"
