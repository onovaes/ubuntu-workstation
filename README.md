# ubuntu-workstation

Receita em Ansible para transformar um **Ubuntu 26.04 LTS recém-instalado** numa
workstation pronta, com um único comando.

É a máquina do dia a dia de um **DevOps**: Ansible, Terraform, Docker, CLIs de nuvem
(AWS), Tailscale, rede e backup (rclone, restic), além de clientes de banco e testes
de carga. Ela também serve ao **desenvolvimento**, principalmente PHP/Laravel (com os
projetos rodando em Docker), e a outras linguagens, como Node e Python.

Formatou a máquina, trocou de computador ou o disco morreu? Instale o Ubuntu, siga
os passos abaixo e em alguns minutos estão de volta os repositórios, os pacotes,
o Docker, os apps, os ajustes de sistema e o crontab. Sem lista no bloco de notas,
sem "o que era mesmo que eu tinha instalado?".

- Roda **na própria máquina**: não precisa de servidor, SSH nem inventário.
- **Idempotente**: pode rodar quantas vezes quiser; só muda o que estiver diferente.
- **Público e sem dados pessoais**: o que é seu fica num `local.yml` fora do git.
- Testado num container Ubuntu 26.04 descartável (`make test`).

---

## Sumário

- [O que é instalado](#o-que-é-instalado)
- [O que fica de fora (e por quê)](#o-que-fica-de-fora-e-por-quê)
- [Restaurando uma máquina, passo a passo](#restaurando-uma-máquina-passo-a-passo)
- [Configuração: o `local.yml`](#configuração-o-localyml)
- [Referência de variáveis](#referência-de-variáveis)
- [Rodando só uma parte (tags)](#rodando-só-uma-parte-tags)
- [Disco separado com a `/home`](#disco-separado-com-a-home)
- [Usando como base para a sua máquina](#usando-como-base-para-a-sua-máquina)
- [Testes](#testes)
- [Problemas comuns](#problemas-comuns)
- [Estrutura do repositório](#estrutura-do-repositório)

---

## O que é instalado

| Área | O quê | Role |
|---|---|---|
| Repositórios APT | Docker, HashiCorp, Tailscale e GitHub CLI, no formato deb822 com a chave oficial de cada fornecedor | `repos` |
| Pacotes APT | git, make, curl, htop, kitty, lazygit, nmap, rclone, restic, remmina, pipx, cliente MariaDB/MySQL, ansible, ansible-lint e outros | `packages` |
| Terceiros | `gh`, `terraform`, `tailscale` e Google Chrome (pelo `.deb` oficial) | `packages` |
| PHP | `php-cli` do Ubuntu com as extensões mais comuns e o `composer` (sem FPM: o desenvolvimento roda em Docker) | `php` |
| Docker | Docker Engine, Buildx e Compose plugin; usuário no grupo `docker` | `docker` |
| Snaps | VS Code, Firefox, Brave, Chromium, Bitwarden, Bruno, DBeaver, MySQL Workbench, LibreOffice, Telegram, AWS CLI, k6, git-cola | `snaps` |
| Ferramentas avulsas | `s5cmd` (release do GitHub, versão e checksum fixos) | `tools` |
| Sistema | sysctl (`inotify` alto para IDEs e watchers), entradas no `/etc/hosts`, crontab do usuário | `system` |
| Disco da `/home` | linha no `/etc/fstab` para montar um disco separado em `/home` (desligado por padrão) | `home_disk` |

As listas completas estão em [`group_vars/all.yml`](group_vars/all.yml).

## O que fica de fora (e por quê)

Este repositório cuida do que mora **fora da home**: pacotes, repositórios, grupos,
serviços, `/etc/hosts`, sysctl, crontab e fstab. É isso que se perde numa instalação
nova do sistema.

O que mora **dentro da home** não é tratado aqui:

- dotfiles (`.bashrc`, `.gitconfig`…) e chaves SSH;
- configurações do GNOME: dock, tema, atalhos e perfis do terminal (`~/.config/dconf`);
- ferramentas instaladas por usuário: nvm e Node, uv, bun, `~/.local/bin`;
- dados dos apps snap (`~/snap`).

A ideia é manter a `/home` num **disco separado**, que vai junto quando o sistema é
reinstalado ou a máquina muda (veja [Disco separado com a `/home`](#disco-separado-com-a-home)).
Se esse não for o seu caso, faça backup da home antes de formatar.

---

## Restaurando uma máquina, passo a passo

### 1. Instale o Ubuntu 26.04

Instalação normal do Ubuntu Desktop. Se for usar um disco separado com a `/home`,
crie o seu usuário com **o mesmo nome** da máquina antiga: o primeiro usuário recebe
o UID `1000`, que é o dono dos arquivos do disco.

### 2. Instale o mínimo e clone o repositório

Abra o terminal:

```bash
sudo apt-get update
sudo apt-get install -y git make

git clone https://github.com/onovaes/ubuntu-workstation.git
cd ubuntu-workstation

make bootstrap   # instala o ansible do próprio Ubuntu
```

### 3. Crie o seu `local.yml`

```bash
cp local.example.yml local.yml
```

Edite o arquivo com o que é só seu: pacotes a mais, entradas no `/etc/hosts`,
crontab. Se não precisar de nada disso, pode deixar como está.
Veja [Configuração: o `local.yml`](#configuração-o-localyml).

> Dica: guarde uma cópia do seu `local.yml` fora da máquina (no gerenciador de
> senhas, por exemplo). Ele não vai para o git.

### 4. Veja o que vai mudar e aplique

```bash
make check   # simula e mostra as diferenças, sem mudar nada
make apply   # aplica de verdade
```

Os dois pedem a senha do `sudo` (`BECOME password`). Numa máquina nova, o
`make check` pode acusar erro nos pacotes de terceiros: na simulação os repositórios
ainda não foram adicionados. É esperado; o `make apply` resolve.

### 5. Finalize

- **Saia e entre de novo na sessão** para o grupo `docker` valer (ou reinicie).
- `sudo tailscale up` para entrar na sua tailnet.
- `gh auth login` para autenticar o GitHub CLI.
- Confira: `docker run --rm hello-world`.

Pronto. Para conferir depois se a máquina continua igual à receita, rode
`make check` de novo: se nada mudou, ele termina com `changed=0`.

---

## Configuração: o `local.yml`

O repositório é **público**, então nada pessoal fica nele. Tudo o que é da sua
máquina vai no `local.yml`, que o `.gitignore` deixa de fora. O
[`local.example.yml`](local.example.yml) é o modelo.

As variáveis do `local.yml` **têm prioridade** sobre os padrões de
`group_vars/all.yml`. Use-o para acrescentar coisas (`*_extra`) ou para sobrescrever
um padrão.

Um `local.yml` completo, como exemplo:

```yaml
---
# Pacotes e snaps a mais, além dos padrões
apt_packages_extra:
  - wireshark
  - vlc
snaps_extra:
  - { name: postman }
  - { name: slack }
  - { name: intellij-idea-community, classic: true }

# /etc/hosts
extra_hosts:
  - { ip: 192.168.0.10, names: lab.exemplo.com.br }
  - { ip: 192.168.0.11, names: "nas.local nas" }

# Crontab do seu usuário
user_cron_jobs:
  - name: backup-diario
    minute: "30"
    hour: "12"
    job: "$HOME/bin/backup.sh >> $HOME/.cache/backup.log 2>&1"
  - name: relatorio-semanal
    minute: "0"
    hour: "9"
    weekday: "1"
    job: "$HOME/bin/relatorio.sh"

# Disco separado com a /home (deixe false até o disco estar na máquina)
home_disk_enabled: false
home_disk_uuid: "1234abcd-0000-0000-0000-000000000000"
```

Para **remover** algo de uma lista padrão (um snap que você não usa, por exemplo),
sobrescreva a lista inteira no `local.yml` copiando-a de `group_vars/all.yml` sem o
item. O playbook só instala: ele nunca desinstala o que sai da lista.

## Referência de variáveis

### Usuário

| Variável | Padrão | Para que serve |
|---|---|---|
| `workstation_user` | o usuário que roda o playbook (`$USER`) | Dono da workstation: entra no grupo `docker`, recebe o crontab e é conferido antes de montar a `/home`. |

### Pacotes

| Variável | Padrão | Para que serve |
|---|---|---|
| `apt_packages` | lista em `group_vars/all.yml` | Pacotes do Ubuntu. |
| `apt_packages_extra` | `[]` | Pacotes a mais desta máquina. **Use esta** para acrescentar. |
| `third_party_packages` | `gh`, `terraform`, `tailscale` | Pacotes dos repositórios de terceiros da role `repos`. |
| `php_packages` | `php-cli` + extensões + `composer` | PHP de linha de comando. |
| `docker_packages` | Engine, CLI, containerd, Buildx, Compose | Pacotes do Docker. |
| `snaps` | lista em `group_vars/all.yml` | Snaps. Cada item: `{ name: <snap>, classic: true }` (`classic` é opcional, padrão `false`). |
| `snaps_extra` | `[]` | Snaps a mais desta máquina, no mesmo formato. |

### Ferramentas avulsas

| Variável | Padrão | Para que serve |
|---|---|---|
| `s5cmd_version` | `2.3.0` | Versão do [s5cmd](https://github.com/peak/s5cmd). |
| `s5cmd_sha256` | checksum da `2.3.0` | SHA-256 do `s5cmd_<versão>_Linux-64bit.tar.gz` (está no `s5cmd_checksums.txt` da release). Troque junto com a versão. |

Cada versão fica em `/opt/s5cmd/<versão>` e `/usr/local/bin/s5cmd` aponta para a
versão configurada. Para atualizar, mude as duas variáveis e rode
`make apply TAGS=tools`.

### Sistema

| Variável | Padrão | Para que serve |
|---|---|---|
| `sysctl_settings` | `fs.inotify.max_user_watches: 524288` | Dicionário `chave: valor` gravado em `/etc/sysctl.d/60-workstation.conf` e aplicado na hora. |
| `extra_hosts` | `[]` | Entradas no `/etc/hosts`. Cada item: `{ ip: ..., names: "nome1 nome2" }`. Se o IP já existir, a linha é substituída. |
| `user_cron_jobs` | `[]` | Crontab do `workstation_user`. Cada item: `name` e `job` obrigatórios; `minute`, `hour`, `day`, `month`, `weekday` opcionais (padrão `*`). O `name` identifica a entrada: mudar o `name` cria outra. |

### Disco da `/home`

| Variável | Padrão | Para que serve |
|---|---|---|
| `home_disk_enabled` | `false` | Liga a role `home_disk`. |
| `home_disk_uuid` | `""` | UUID da partição (`lsblk -f`). Obrigatório quando ligado. |
| `home_disk_fstype` | `ext4` | Sistema de arquivos da partição. |
| `home_disk_expected_uid` | `1000` | UID que o seu usuário precisa ter para ser dono dos arquivos do disco. |

### Testes

| Variável | Padrão | Para que serve |
|---|---|---|
| `workstation_local_vars` | `local.yml` | Arquivo de variáveis locais. O `make test` e o `make lint` usam `local.example.yml`. |

---

## Rodando só uma parte (tags)

```bash
make apply TAGS=snaps
make apply TAGS=packages,docker
make check TAGS=system
```

| Tag | O que roda |
|---|---|
| `repos` | Repositórios APT de terceiros |
| `packages` | Pacotes APT, Chrome e Tailscale |
| `php` | PHP CLI e composer |
| `docker` | Docker e grupo do usuário |
| `snaps` | Snaps |
| `tools` | Ferramentas avulsas (s5cmd) |
| `system` | sysctl, `/etc/hosts` e crontab |
| `home_disk` | Linha da `/home` no fstab |
| `services` | Só as tarefas que ativam serviços (Docker, Tailscale) |

Se você precisar chamar o Ansible direto: `ansible-playbook site.yml -K --tags snaps`.

## Disco separado com a `/home`

Fluxo pensado para montar a máquina nova primeiro e **só depois** trazer o disco
com a home:

1. Instale o Ubuntu e crie o usuário com o **mesmo nome** da máquina antiga.
   Confira o UID com `id -u` (o esperado é `1000`).
2. Rode o `make apply` com `home_disk_enabled: false` e valide a máquina.
3. Desligue, conecte o disco, ligue e descubra o UUID da partição:
   ```bash
   lsblk -f
   ```
4. No `local.yml`:
   ```yaml
   home_disk_enabled: true
   home_disk_uuid: "<uuid da partição>"
   ```
5. Aplique e reinicie:
   ```bash
   make apply TAGS=home_disk
   sudo reboot
   ```

Antes de gravar, o playbook confere se o disco está presente e se o UID do usuário
bate com `home_disk_expected_uid`. Se algo não bater, ele para sem mexer no fstab.

Ele **só grava a linha no `/etc/fstab`**: a montagem acontece no boot, porque montar
por cima da `/home` com a sessão aberta quebra o login. A `/home` que o instalador
criou no disco do sistema não é apagada: ela fica escondida debaixo da montagem.

Para desfazer, comente a linha da `/home` no `/etc/fstab` e reinicie.

## Usando como base para a sua máquina

Fique à vontade para fazer um fork. O caminho mais curto:

1. Faça o fork e clone.
2. Ajuste as listas em [`group_vars/all.yml`](group_vars/all.yml) ao seu gosto:
   pacotes, snaps, sysctl.
3. Coloque o que é pessoal no seu `local.yml`.
4. Rode `make test` para validar num container antes de aplicar na sua máquina.

Para acrescentar um repositório APT de terceiros, copie um bloco de
[`roles/repos/tasks/main.yml`](roles/repos/tasks/main.yml) e coloque o pacote em
`third_party_packages`. Confira antes se o fornecedor já publica para a versão do
Ubuntu: `https://<repo>/dists/<codinome>/Release` precisa responder 200.

Para outra versão do Ubuntu, os repositórios usam o codinome da própria máquina
(`ansible_distribution_release`). Em geral basta rodar; confira se os pacotes
existem nela.

## Testes

```bash
make lint   # sintaxe do playbook + ansible-lint
make test   # roda o playbook num container Ubuntu 26.04 descartável
```

O `make test` precisa de Docker. Ele roda o playbook **duas vezes** e falha se a
segunda execução mudar alguma coisa (garante a idempotência). Ficam de fora o que não
funciona em container: snaps, serviços e o disco da `/home`.

No GitHub, a action [`Segredos`](.github/workflows/segredos.yml) roda o
[gitleaks](https://github.com/gitleaks/gitleaks) em todo PR e em todo push no `main`,
varrendo o código e o histórico do git atrás de chaves, tokens e senhas. Para rodar
localmente antes do commit:

```bash
docker run --rm -v "$PWD":/repo:ro zricethezav/gitleaks:latest git /repo
```

## Problemas comuns

**`Falta o local.yml`**: crie a partir do exemplo, `cp local.example.yml local.yml`.

**`permission denied` no Docker depois de aplicar**: o grupo `docker` só vale numa
sessão nova. Saia e entre de novo, ou reinicie.

**O `make check` falha em pacote de terceiros numa máquina nova**: na simulação os
repositórios ainda não existem. Rode o `make apply`.

**Erro de repositório "configured multiple times"**: sobrou um `.list` antigo para o
mesmo repositório. Veja `ls /etc/apt/sources.list.d/` e remova o duplicado (o deste
playbook é o `.sources`).

**Snap falha com `classic confinement`**: o snap precisa de `classic: true` na lista.

## Estrutura do repositório

```
.
├── site.yml              # playbook principal
├── group_vars/all.yml    # padrões: listas de pacotes, snaps, versões
├── local.example.yml     # modelo do local.yml (variáveis pessoais, fora do git)
├── inventory.ini         # localhost, connection local
├── ansible.cfg
├── Makefile              # bootstrap, check, apply, lint, test
└── roles/
    ├── repos/            # repositórios APT de terceiros
    ├── packages/         # pacotes APT, Chrome, Tailscale
    ├── php/              # PHP CLI e composer
    ├── docker/           # Docker e grupo
    ├── snaps/            # snaps
    ├── tools/            # binários de releases (s5cmd)
    ├── system/           # sysctl, /etc/hosts, crontab
    └── home_disk/        # /home em disco separado
```
