# ffesp — painel ESP interno para Free Fire iOS (v1.28.0)

dylib injetado no processo, sem jailbreak. Monta um overlay pass-through com
quadradinho de abrir/fechar, ESP2D, skeleton, chams, wallhack e barra de vida,
com detecção de aliado (azul) × inimigo (vermelho).

## Arquivos

| arquivo | função |
|---|---|
| `ffesp.mm` | fonte do dylib (ObjC++17, iOS 12+ arm64) |
| `Makefile` | build via Theos (macOS) |
| `build.sh` | build direto com clang (macOS + Xcode CLT, sem Theos) |
| `build.yml` | GitHub Actions — builda no runner da Apple, baixa o `.dylib` do Windows |
| `inject.py` | injeta `LC_LOAD_DYLIB` no binário + remove assinatura antiga (Python 3, stdlib) |

---

## Passo 1 — build do `ffesp.dylib` (escolha UMA via)

**Via A — GitHub Actions (sem Mac):**
1. Crie um repo e suba o conteúdo desta pasta.
2. Copie `build.yml` para `.github/workflows/build.yml` no repo.
3. Na aba Actions rode `build-ffesp` → baixe o artifact `ffesp-dylib` → `ffesp.dylib`.

**Via B — Mac com Xcode:**
```bash
chmod +x build.sh && ./build.sh      # gera ./ffesp.dylib
```

**Via C — Theos:**
```bash
make                                # gera .theos/obj/libffesp.dylib
cp .theos/obj/libffesp.dylib ffesp.dylib
```

## Passo 2 — injetar no binário do jogo

1. Descompacte o IPA (é só um zip):
```powershell
Expand-Archive "FreeFire(IOS).ipa" -DestinationPath "ff_extract"
```
2. Rode o injetor no binário principal (fica em `ff_extract\Payload\freefireth.app\freefireth`):
```powershell
py -X utf8 inject.py "ff_extract\Payload\freefireth.app\freefireth" ffesp.dylib
```
   - cria `.bak` ao lado, remove a assinatura antiga, insere `@executable_path/ffesp.dylib`
   - rodar de novo é seguro (detecta e sai)
3. Copie o `ffesp.dylib` para dentro de `freefireth.app/` (junto do binário).

## Passo 3 — remontar o IPA

```powershell
cd ff_extract
Compress-Archive -Path Payload -DestinationPath "..\FreeFire_ESP.ipa"
```
`Payload/` tem que estar na raiz do zip — o `Compress-Archive` acima já faz isso.

## Passo 4 — assinar e instalar no ESign

1. Abra o ESign → Arquivos → importe `FreeFire_ESP.ipa`.
2. Toque no app → **Assinar** → escolha seu certificado → assinar → **Instalar**.
3. O ESign re-assina todos os Mach-O do bundle, incluindo o dylib injetado.
   - Se o app abrir e fechar em tela preta: dentro do ESign, entre no app, toque no
     `ffesp.dylib`, assine com o MESMO certificado, e só depois assine o app.

---

## Uso

- **Quadrado "FF"** (canto superior direito): arraste para mover, **toque para abrir/fechar** o painel. O painel abre colado no quadrado e acompanha o arrasto.
- **Painel** — botão verde = ligado:
  - `ESP2D` — caixa por jogador
  - `SKEL` — esqueleto
  - `CHAMS` — material trocado por `GUI/Text Shader` + tinta (inimigo vermelho, aliado azul), enxerga através da parede
  - `WH` — wallhack puro (atravessa parede, cor original)
  - `HP` — barra de vida na direita da caixa
- **Duplo toque em qualquer ponto da tela do jogo** — some TUDO (quadrado + painel). Duplo toque de novo — volta só o quadrado, painel fechado, toggles mantêm o estado. Os toques dentro do painel nunca disparam o sumiço (o detector fica na janela do jogo).
- **Cores:** vermelho/verde = inimigo, azul/ciano = aliado (caixa, esqueleto, HP, chams). Aliado é detectado pelo `IsSameTeam` do próprio jogo.
- Distância em metros aparece embaixo de cada caixa.
- O duplo toque na área do jogo também chega ao jogo (não é engolido) — em Free Fire não há ação crítica ligada a dois toques.

## Notas técnicas

- **RVAs e slots valem só para a v1.28.0** (`com.privateproject.ff2018.v128`). Atualizou o jogo → manda o novo IPA que a tabela é refeita (Il2CppDumper → `script.json` → remapear `namespace rva` / `namespace slot` no topo do `ffesp.mm`).
- Chamadas de jogo são por RVA direto (o binário não exporta `il2cpp_*`), ABI provada por desarm64: instância `x0=this`, estático `x0=0`, args a partir de `x1`, `Vector3`/`Color` em `s0..`.
- Sem alocação gerenciada: chams/wallhack editam o material in place com save/restore (`get_shader`/`set_shader`/`GetColor`/`SetColor`).
- `GUI/Text Shader` tem `ZTest Always` embutido — é o que faz o wallhack funcionar sem o literal `_ZTest` neste build. Se um update tirar esse shader, o fallback é `Hidden/Internal-Colored` + `SetInt("_ZWrite", 0)` (slots `0x386DF78`/`0x386DF88` já mapeados no `ffesp.mm`).
- `inject.py` é autoverificável: reparseia o binário depois de escrever e confere que os load commands preenchem exatamente o `sizeofcmds` — se falhar, não grava.
- O anti-cheat do jogo (`libac_sdk`) pode registrar a imagem extra do dylib; esconder a imagem em si (hide from dyld list / dissimulação) é outro corte, pedir se quiser.
