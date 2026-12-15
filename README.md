# 🎨 My Dotfiles

This repository contains my personal dotfiles for a customized and efficient Linux setup. These configurations are tailored for a Wayland-based workflow using either Niri or Hyprland as the window manager, along with various tools for an aesthetically pleasing and functional environment.

## 🛠 Included Configurations

- **Zsh** – Customized shell experience with plugins and theme.

- **Neovim** – Configured for a modern, minimal, and productive workflow.

- **GTK** – Theming for a consistent UI experience.

- **Kitty** – Fast and customizable terminal emulator setup.

- **Rofi** – Application launcher and menu replacement with multiple scripts.

- **Waybar** – Status bar with custom modules and styling.

- **Niri** – Scrollable-tiling Wayland compositor with DMS (Dux Modular Shell).

- **Hyprland** – Dynamic tiling Wayland compositor with JaKooLit and HyDE variants.

- **MPV** – Minimal media player with tweaks for a better experience.

## 🎨 Inspiration & Credits

The hyprland dotfiles are customized versions of the following setups:

- [fccapria/myTokyo](https://github.com/fccapria/myTokyo)
- [JaKooLit/Hyprland-Dots](https://github.com/JaKooLit/Hyprland-Dots)
- [Hyde-Project/hyde](https://github.com/Hyde-project/hyde)

A big thanks to the Linux customization community for providing awesome ideas and configurations!

## 📦 Installation

The installer targets Fedora. It installs the packages, fonts and icon themes the
configurations use, then stows the dotfiles.

#### Clone the repository

```
git clone https://github.com/your-username/dotfiles.git ~/.dotfiles
```

#### Run the installer

```
cd ~/.dotfiles
./install.sh
```

It asks which window manager to set up:

- **niri** – niri with DMS (Dux Modular Shell)
- **Hyprland** – then asks for either the **JaKooLit** or **HyDE** configuration

The shared configs (zsh, nvim, kitty, tmux, yazi, mpv, …) are always stowed.
To run without prompts, or to skip assets:

```
./install.sh -y --wm niri
./install.sh -y --wm hyprland --flavor hyde
./install.sh --dry-run              # show what would happen
```

Afterwards, log out and select the session in your display manager.

#### Manual stowing

If you only want some configs, stow them directly:

```
cd ~/.dotfiles
stow zsh nvim kitty mpv starship
stow niri                           # or: stow hyde / stow jakoolit
```

## 🖥 Screenshots

![Screenshot_29-Mar_15-22-30_18393](https://github.com/user-attachments/assets/4d1b1777-4280-4c49-b371-6280e42a10cc)
![Screenshot_29-Mar_15-21-41_29906](https://github.com/user-attachments/assets/7d58acc3-f299-4dee-98d7-03e7e8619423)
![Screenshot_08-Jul_16-35-58_22053](https://github.com/user-attachments/assets/5570da79-d89a-4445-a76a-1e50cac20f71)

## 🔧 Customization

Feel free to modify these dotfiles to fit your personal preferences. Contributions and suggestions are welcome!

## 📝 License

This repository is available under the MIT License. Happy tweaking! 🚀
