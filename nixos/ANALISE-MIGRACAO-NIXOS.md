# Análise da migração para NixOS

Este documento registra os principais ajustes necessários na configuração antes ou durante a migração do CachyOS para o NixOS.

## Prioridade alta — corrigir antes da instalação

### 1. Definir uma senha inicial para o usuário

O usuário `biscoito` é criado em `modules/system/users.nix`, mas não possui `initialHashedPassword` nem `hashedPassword`. A instalação pode terminar sem uma forma simples de autenticar localmente.

Gerar uma senha hash:

```bash
mkpasswd -m yescrypt
```

Depois, adicionar a hash à configuração. Não versionar senhas em texto puro.

### 2. Integrar a configuração do Neovim ao repositório

O Nix já declara os plugins do Neovim, mas a configuração Lua continua fora do repositório, em `/home/biscoito/.config/nvim`.

O ideal é copiar essa configuração para dentro do projeto, por exemplo:

```text
home/biscoito/nvim/
```

E gerenciá-la com Home Manager:

```nix
home.file.".config/nvim".source = ./nvim;
```

Assim a configuração fica reproduzível em outra máquina.

### 3. Preencher a configuração do Home Manager

Atualmente `home/biscoito/default.nix` só contém `home.stateVersion`. Ainda faltam configurações de usuário, como:

- arquivos do Neovim;
- Git;
- variáveis de ambiente;
- aliases e configurações de shell específicas do usuário;
- programas instalados apenas no perfil do usuário.

## Prioridade média — decidir antes do primeiro boot

### 4. Escolher entre Hyprland e Niri como ambiente principal

Atualmente os dois ambientes Wayland estão habilitados:

- Hyprland, baseado em Wayland;
- Niri, baseado em Wayland e com tiling scrollable.

Isso permite escolher a sessão na tela de login, mas a configuração ainda não define qual será o ambiente principal. É necessário decidir se:

- Hyprland será o ambiente principal e Niri ficará como alternativa;
- Niri será o ambiente principal e Hyprland ficará como alternativa;
- apenas um deles será mantido.

Se for necessário usar aplicativos X11, considerar habilitar XWayland ou um equivalente compatível com a sessão escolhida.

### 5. Separar hardware específico da máquina

O bloco de aceleração Intel está atualmente em `hosts/nixos/default.nix`. Configurações específicas do notebook devem ficar no `hardware-configuration.nix` gerado pelo instalador, ou em um módulo próprio de hardware.

Depois que o hardware for gerado, o import opcional abaixo deve ser reavaliado:

```nix
lib.optional (builtins.pathExists ../../hardware-configuration.nix)
  ../../hardware-configuration.nix
```

Para a máquina final, é preferível que o arquivo seja obrigatório. Caso contrário, uma configuração pode ser aplicada sem filesystem, swap ou initrd adequados.

## Prioridade média — serviços e pacotes

### 6. Revisar pacotes duplicados

Há itens declarados tanto como parte de serviços quanto em `environment.systemPackages`, ou que poderiam ficar mais bem agrupados:

- `at` e `services.atd`;
- `pulseaudio`, enquanto o áudio usa PipeWire;
- `mangohud`, declarado em mais de um módulo;
- componentes relacionados a Bluetooth e áudio.

Isso não necessariamente quebra a instalação, mas torna a configuração menos clara.

### 7. Decidir o backend do Ollama

`services.ollama.enable = true` ativa o serviço, mas não configura aceleração de GPU. Na máquina Intel atual, é provável que o Ollama use CPU, a menos que seja configurado um backend compatível disponível no nixpkgs.

É preciso decidir se o uso em CPU é aceitável ou se será necessário investigar Vulkan/oneAPI.

### 8. Manter o CLI do OpenCode junto do plugin

O módulo do Neovim já inclui:

- `opencode-nvim`;
- `render-markdown-nvim`;
- o executável `opencode` em `extraPackages`.

Isso deve ser preservado, pois o plugin depende do CLI disponível no `PATH`.

## Compatibilidade da configuração atual

### 9. Corrigir o shell fixado no ToggleTerm

A configuração atual do Neovim usa:

```lua
shell = "/usr/bin/zsh"
```

No NixOS, o Zsh normalmente está dentro do `/nix/store`. O caminho fixo pode deixar de funcionar. Usar:

```lua
shell = vim.o.shell
```

ou remover essa opção e deixar o Neovim usar o shell padrão.

### 10. Verificar nomes dos plugins no nixpkgs

Os plugins atuais foram mapeados para os atributos do nixpkgs em `modules/programs/neovim.nix`. Assim que o Nix estiver disponível, validar com:

```bash
nix flake check
sudo nixos-rebuild build --flake .#nixos
```

O build é importante porque a versão do nixpkgs pode não conter algum plugin com exatamente o mesmo nome esperado.

## Ordem recomendada de trabalho

1. Gerar ou copiar o `hardware-configuration.nix` na instalação.
2. Definir a senha hash do usuário.
3. Decidir o ambiente principal: Hyprland ou Niri.
4. Integrar a configuração do Neovim ao Home Manager.
5. Corrigir o caminho do shell do ToggleTerm.
6. Executar `nix flake check`.
7. Executar `nixos-rebuild build --flake .#nixos`.
8. Só depois aplicar com `nixos-rebuild switch`.

## Problema conhecido: teclas de volume e brilho

No Hyprland, as teclas multimídia não funcionam automaticamente apenas por habilitar:

```nix
programs.hyprland.enable = true;
```

Os atalhos foram adicionados ao Home Manager em `home/biscoito/default.nix`:

- `XF86AudioRaiseVolume`: aumenta o volume;
- `XF86AudioLowerVolume`: diminui o volume;
- `XF86AudioMute`: alterna o mute;
- `XF86MonBrightnessUp`: aumenta o brilho;
- `XF86MonBrightnessDown`: diminui o brilho.

As ações usadas são:

- `wpctl`, para controlar o volume do PipeWire;
- `brightnessctl`, para controlar o brilho da tela.

O pacote `brightnessctl` também foi incluído em `packages/default.nix`.

### Se o problema persistir

1. Confirmar que a sessão atual é Hyprland, e não uma sessão diferente:

   ```bash
   echo "$XDG_CURRENT_DESKTOP"
   ```

2. Verificar se os nomes das teclas chegam ao sistema:

   ```bash
   wev
   ```

   Procurar pelos eventos `XF86AudioRaiseVolume`, `XF86AudioLowerVolume`, `XF86AudioMute`, `XF86MonBrightnessUp` e `XF86MonBrightnessDown`.

3. Testar os comandos manualmente:

   ```bash
   wpctl get-volume @DEFAULT_AUDIO_SINK@
   wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%+
   brightnessctl get
   brightnessctl set 5%+
   ```

4. Se o volume funcionar manualmente mas não pela tecla, revisar a configuração gerada do Hyprland e confirmar se o Home Manager foi aplicado.

5. Se o brilho não funcionar, verificar se o dispositivo correto foi detectado:

   ```bash
   brightnessctl -l
   ```

   Em notebooks com mais de um dispositivo de brilho, pode ser necessário selecionar um dispositivo explicitamente, por exemplo `brightnessctl -d intel_backlight set 5%+`.

