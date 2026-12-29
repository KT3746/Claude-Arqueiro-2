# Arqueiro — contexto para novas sessões

Jogo de arco em 1ª pessoa, Godot 4.3 (GDScript), PT-BR. Usuário é leigo: respostas simples, em português.
Branch de trabalho: `claude/first-person-archer-game-3r1tl0`.

## Estado atual (pronto e testado)
- Campo de Treino (`scenes/TrainingRange.tscn`) e Modo Ondas (`scenes/WaveArena.tscn`), menu, HUD, pausa (Esc), recorde salvo.
- Autoloads: `GameState` (placar/vida/onda/recorde, `is_game_over`, `flush_save`), `Audio` (SFX sintetizados em código).
- Inimigos do Modo Ondas (`WaveManager._configure_enemy`): espectro comum, batedor (onda 3+, rápido e frágil) e colosso (onda 5+, grande, lento, avermelhado, 160+ de vida, bate 18).
- Também: feiticeiro (onda 4+, fica longe e lança `scripts/Orb.gd`) e o Guardião, chefe das ondas múltiplas de 5 (`_configure_boss`, barra de vida via `GameState.boss_changed`).
- Entre ondas o jogador escolhe 1 de 3 melhorias (`scripts/UpgradeMenu.gd`, lista em `GameState.UPGRADES`); valem só para a partida.
- 3 cenários (`GameState.scenario`): cores em `SceneAtmosphere.LOOKS`, folhagem em `ForestScatter`, partículas em `LeafParticles`. O menu mostra a paisagem ao fundo.
- `Arrow._sweep_tip` confere por raio o trecho entre quadros (flecha rápida pulava o alvo).
- Dificuldade no menu (botão criado em `MainMenu._add_difficulty_button`, salva em `GameState.difficulty`): multiplica dano (0,6/1/1,4) e velocidade (0,85/1/1,15) dos espectros em `WaveManager._configure_enemy`.
- Controles de toque (`TouchControls`) só aparecem em tela de toque.
- Visual 100% procedural (primitivas + materiais em código), sem assets externos.
- Builds: preset "Windows Desktop" e "Web" em `export_presets.cfg` (tests/ excluído). Web publicado pelo usuário via itch.io (upload do zip).
- Publicação: ramo `gh-pages` (órfão, só builds) tem o Web na raiz + `Arqueiro-Windows.zip`. Para atualizar: exportar, copiar `build/web/*` + zip do exe para um repo novo, commitar e dar push em `gh-pages`. Links: https://kt3746.github.io/Claude-Arqueiro-2/ (exige Pages ligado nas configurações) e https://github.com/KT3746/Claude-Arqueiro-2/raw/gh-pages/Arqueiro-Windows.zip.
- Windows usa renderizador Compatibility (`rendering_method.windows`) para rodar em PCs antigos/Windows 7.

## Validar mudanças (obrigatório antes de commit)
Container novo não tem Godot. Instalar:
```
curl -sSL -o /tmp/g.zip https://github.com/godotengine/godot/releases/download/4.3-stable/Godot_v4.3-stable_linux.x86_64.zip && unzip -o -q /tmp/g.zip -d /tmp && mv /tmp/Godot_v4.3-stable_linux.x86_64 /usr/local/bin/godot4
```
- Regressão: `godot4 --headless tests/BugProbe.tscn` (deve dar 18 ok, 0 falhas).
- Render real (pega erros que o headless não pega): `xvfb-run -a godot4 --rendering-driver opengl3 --quit-after 90 scenes/WaveArena.tscn`.
- Erro "Parameter m is null" em `--headless` puro é artefato do driver dummy — ignorar se some com opengl3.
- Exportar exige templates (~1GB): `Godot_v4.3-stable_export_templates.tpz` → `~/.local/share/godot/export_templates/4.3.stable/`.

## Armadilhas já conhecidas
- Grupos no `.tscn` vão no cabeçalho do nó (`[node ... groups=["x"]]`). Em linha separada o Godot ignora: foi assim que nenhuma flecha acertava os inimigos até dezembro/2026.
- O equilíbrio das ondas foi medido com um robô: mira perfeita passa da onda 10, mira ruim cai perto da 5.
- `.tscn` escrito à mão: conferir IDs/`load_steps`; mudar nó exige mudar `parent=` dos filhos.
- `create_timer()` ignora pausa por padrão — passar `false` no 2º arg em lógica de jogo.
- Não mexer em árvore/monitoring dentro de callback de física: usar `call_deferred`/`set_deferred`.
- Não sobrescrever `position` de Control ancorado sem guardar a base.

## Ideias pendentes (não pedidas ainda)
.apk Android, modo história, arcos diferentes.
