# DOTFILES

Minhas configurações pessoais e arquivos de configuração (dotfiles) para meu ambiente Linux:
Arch Linux + Hyprland.

## Organização

Cada pasta na raiz é um pacote do [GNU Stow](https://www.gnu.org/software/stow/). Dentro dela, os
arquivos ficam no mesmo caminho em que vão parar a partir da pasta pessoal (`~`):

| Pacote       | Destino                 | O que é                                   |
|--------------|-------------------------|-------------------------------------------|
| `hypr`       | `~/.config/hypr`        | Hyprland (config em Lua), hypridle, hyprlock |
| `quickshell` | `~/.config/quickshell`  | Barra e menus feitos com Quickshell       |
| `kitty`      | `~/.config/kitty`       | Terminal kitty                            |
| `rofi`       | `~/.config/rofi`        | Lançador rofi, tema rounded-gray-dark     |
| `zsh`        | `~/.zshrc`, `~/.p10k.zsh` | zsh com oh-my-zsh e tema powerlevel10k  |
| `autostart`  | `~/.config/autostart`   | Desliga autostarts do sistema (nm-applet) |

### Diferenças entre as máquinas

A mesma config roda nos dois PCs. O que depende do hardware é resolvido de dois jeitos:

- **Hyprland:** `hyprland.lua` é comum e, no fim, carrega `hosts/<hostname>.lua` (monitores, GPU,
  touchpad, regras de workspace, programas extras no autostart). Uma máquina sem arquivo próprio usa
  todas as telas na resolução preferida.
- **Quickshell:** os módulos detectam o hardware sozinhos (bateria, Bluetooth, tela embutida etc.).

Ficam fora do git, porque cada máquina gera os seus: `hypr/.config/hypr/hyprpaper.conf` (escrito
pelo seletor de papel de parede) e `hypr/.config/hypr/hyprland-gui.lua` (gerado pelo HyprMod).

## Instalação numa máquina nova

```sh
# python-pillow: miniaturas da galeria de wallpapers do Quickshell.
sudo pacman -S git stow zsh kitty rofi python-pillow
git clone https://github.com/Alison-Andrade/DOTFILES.git ~/dotfiles
cd ~/dotfiles

# Guarde as configs que já existem; o stow não sobrescreve arquivos.
mv ~/.config/hypr ~/.config/hypr.bak
mv ~/.config/quickshell ~/.config/quickshell.bak
mv ~/.config/kitty ~/.config/kitty.bak
mv ~/.config/rofi ~/.config/rofi.bak
mv ~/.zshrc ~/.zshrc.bak; mv ~/.p10k.zsh ~/.p10k.zsh.bak

# Crie a pasta antes: assim o stow liga só os arquivos, e não a pasta inteira ao repositório.
mkdir -p ~/.config/autostart

stow hypr quickshell kitty rofi zsh autostart

# As notificações são do Quickshell; o dunst ou o mako, se instalados, disputariam o mesmo nome
# no D-Bus. Não os coloque no autostart dos hosts: o mask não impede quem é iniciado direto.
systemctl --user mask --now dunst.service mako.service
```

O `.zshrc` usa o oh-my-zsh, o tema powerlevel10k e dois plugins, que não ficam neste repositório:

```sh
sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)" "" --unattended --keep-zshrc
ZSH_CUSTOM=~/.oh-my-zsh/custom
git clone --depth=1 https://github.com/romkatv/powerlevel10k.git $ZSH_CUSTOM/themes/powerlevel10k
git clone https://github.com/zsh-users/zsh-autosuggestions $ZSH_CUSTOM/plugins/zsh-autosuggestions
git clone https://github.com/zsh-users/zsh-syntax-highlighting.git $ZSH_CUSTOM/plugins/zsh-syntax-highlighting
chsh -s /bin/zsh
```

Depois, crie `hypr/.config/hypr/hosts/<hostname>.lua` com os monitores da máquina
(veja `hosts/archlinux.lua` e `hosts/archnt.lua` como exemplo).

## Uso no dia a dia

Os arquivos em `~/.config` são links para este repositório: editar um é editar o outro.

```sh
cd ~/dotfiles
git pull                  
git add -A && git commit  
git push

stow -R quickshell        
stow -D quickshell        
```
