# DOTFILES

Minhas configurações pessoais e arquivos de configuração (dotfiles) para meu ambiente Linux:
Arch Linux + Hyprland, num desktop e num laptop.

## Organização

Cada pasta na raiz é um pacote do [GNU Stow](https://www.gnu.org/software/stow/). Dentro dela, os
arquivos ficam no mesmo caminho em que vão parar a partir da pasta pessoal (`~`):

| Pacote       | Destino                 | O que é                                   |
|--------------|-------------------------|-------------------------------------------|
| `hypr`       | `~/.config/hypr`        | Hyprland (config em Lua), hypridle, hyprlock |
| `quickshell` | `~/.config/quickshell`  | Barra e menus feitos com Quickshell       |

### Diferenças entre as máquinas

A mesma config roda nos dois PCs. O que depende do hardware é resolvido de dois jeitos:

- **Hyprland:** `hyprland.lua` é comum e, no fim, carrega `hosts/<hostname>.lua` (monitores, GPU,
  touchpad, regras de workspace, programas extras no autostart). Uma máquina sem arquivo próprio usa
  todas as telas na resolução preferida.
- **Quickshell:** os módulos detectam o hardware sozinhos (bateria, tela embutida etc.).

Ficam fora do git, porque cada máquina gera os seus: `hypr/.config/hypr/hyprpaper.conf` (escrito
pelo seletor de papel de parede) e `hypr/.config/hypr/hyprland-gui.lua` (gerado pelo HyprMod).

## Instalação numa máquina nova

```sh
sudo pacman -S git stow
git clone https://github.com/Alison-Andrade/DOTFILES.git ~/dotfiles
cd ~/dotfiles

# Guarde as configs que já existem; o stow não sobrescreve arquivos.
mv ~/.config/hypr ~/.config/hypr.bak
mv ~/.config/quickshell ~/.config/quickshell.bak

stow hypr quickshell
```

Depois, crie `hypr/.config/hypr/hosts/<hostname>.lua` com os monitores da máquina
(veja `hosts/archlinux.lua` e `hosts/archnt.lua` como exemplo).

## Uso no dia a dia

Os arquivos em `~/.config` são links para este repositório: editar um é editar o outro.

```sh
cd ~/dotfiles
git pull                  # trazer o que mudou no outro PC
git add -A && git commit  # registrar as mudanças
git push

stow -R quickshell        # recriar os links depois de adicionar/remover arquivos
stow -D quickshell        # remover os links de um pacote
```
