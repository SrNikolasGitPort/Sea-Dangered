# Sea-Dangered

Jogo 3D de terror e sobrevivência sobre **talassofobia**, feito em **Godot 4.4+** (renderer Mobile) para celular.

Você sai de **Natal, no Brasil**, num barco pequeno, e precisa atravessar o Atlântico até **Lisboa**. O mar é enorme, o tempo muda, a noite chega, e tem coisas lá embaixo.

> Status: **protótipo jogável da base** (v0.1). Todo o código foi escrito para ser lido e ajustado; os modelos 3D ainda são procedurais e provisórios. Veja o roteiro no fim.

## Como abrir

1. Instale o Godot **4.4 ou mais novo** (precisa do Jolt Physics embutido).
2. Abra a pasta do projeto (`project.godot`) e aperte **Executar** (F5). A cena principal é `scenes/main.tscn`.
3. Para Android: instale os templates de exportação, configure o SDK em *Editor Settings → Export → Android* e exporte com o preset Android (Vulkan Mobile).

### Controles

| Ação | Toque | Teclado (teste no PC) |
|---|---|---|
| Leme | roda à esquerda (arrastar) | A / D |
| Motor | alavanca à direita (fica onde deixar) | W / S |
| Câmera | arrastar em qualquer lugar livre | botão direito + mouse |
| Atirar | ATIRAR | Espaço |
| Trocar arma | ARMA | Q |
| Explorar ilha | EXPLORAR | E |
| Comer/beber/curar | COMER | G |
| Bomba do porão | BOMBA | B |
| Vela (0/50/100%) | VELA | V |
| Reparar casco/vela | REPARAR | R |
| Pescar | PESCAR | F |
| Sextante | SEXTANTE | N |
| Mapa / Oficina | MAPA / OFICINA | M / C |

## O que já existe

- **Oceano**: soma de 6 ondas de Gerstner. A *mesma* matemática roda no shader (`shaders/oceano.gdshader`) e na CPU (`scripts/ocean/mar.gd`), então a física acompanha exatamente a água que você vê. Absorção de luz por profundidade, refração, espuma de crista e de contato, bioluminescência.
- **Física do barco**: corpo rígido com 8 sondas de flutuação, arrasto de quilha, leme, motor, vela com curva de rendimento (zona proibida contra o vento, adernamento), vazamento, porão e bomba.
- **Mundo gigante**: escala 1:40 (~140 km de mar entre Natal e Lisboa) com **origem flutuante** para não perder precisão em float32. Ilhas da rota carregadas por streaming (Fernando de Noronha, São Pedro e São Paulo, Cabo Verde, Tenerife, Madeira, Lisboa).
- **Clima**: ciclo dia/noite, céu procedural com estrelas e nuvens, vento por latitude (alísios e ventos de oeste), tempestades, neblina, chuva, relâmpagos.
- **Navegação**: bússola, coordenadas, posição por **estima** (o erro cresce sem GPS), sextante (só com céu limpo, sol a pino ou à noite), GPS craftável, carta náutica.
- **Sobrevivência**: fome, sede, energia, frio, saúde e **sanidade**; pesca, coleta de chuva, comida, cura.
- **Crafting e melhorias**: 14 receitas e 10 melhorias do barco (casco reforçado, motor, vela maior, quilha, tanque, bomba, holofote, coletor de chuva, sonar).
- **Armas**: arpão, espingarda, pistola de sinalização, com mira assistida para toque.
- **Monstros**: tubarão, lula-gigante e leviatã, cada um com máquina de estados (emerge, ronda, ataca, recua, afunda).
- **Diretor de eventos**: uma "tensão" sobe com noite, névoa, distância da terra e medo; quando passa por dados, escolhe um evento conforme o contexto: neblina densa, tempestade súbita, calmaria estranha (aviso de ataque), destroços, navio fantasma, bioluminescência, onda gigante, redemoinho, sombra abissal, alucinação, ataques.

## Estrutura

```
scenes/main.tscn          cena vazia que carrega scripts/main.gd
scripts/main.gd           monta o mundo e liga os sistemas
scripts/core/             EventBus, Mundo (escala/origem), Jogo, Entradas
scripts/ocean/            Mar (ondas na CPU), Oceano (malha + shader)
scripts/boat/             Barco (física), BarcoVisual, CameraBarco
scripts/world/            Clima, CeuAmbiente, Chuva, Navegacao, Ilha, IlhasMundo
scripts/survival/         Sobrevivencia, Inventario, Itens, Receitas, Melhorias
scripts/monsters/         Monstro, MonstroVisual, Armas, Projetil
scripts/events/           DiretorEventos, EntidadesEvento
scripts/ui/               Hud, ControlesToque, PainelMapa, PainelOficina
shaders/                  oceano, céu, vinheta
```

Os sistemas conversam pelo `EventBus` (sinais globais) e por grupos (`barco`, `monstros`, `desloca_origem`, `diretor`) em vez de referências diretas entre si.

## Balanceamento

Tudo que pesa na jogabilidade está em constantes no topo dos arquivos:
`Mundo.ESCALA_DISTANCIA` (tamanho da viagem), `Barco.POTENCIA_MOTOR` / `FORCA_VELA` / `CONSUMO_COMBUSTIVEL`, `Clima.DURACAO_DIA_REAL`, `DiretorEventos.TEMPO_PROTEGIDO`, taxas em `Sobrevivencia`.

## Limitações conhecidas / roteiro

- **Ainda não foi testado dentro do editor do Godot.** O código foi escrito e revisado, mas a primeira abertura provavelmente vai pedir pequenos ajustes (nomes, tipos, valores de balanceamento).
- Modelos 3D (barco, monstros, ilhas) são provisórios; trocar por `.glb` mantendo os nomes de nós descritos em `BarcoVisual`.
- Sem áudio ainda (ondas, vento, rangidos, trovão, música de tensão). É a próxima grande prioridade para o terror funcionar de verdade.
- Sem andar no convés / primeira pessoa e sem cabine interior.
- Sem salvamento de partida.
- Vegetação nas ilhas, mais portos e vilas, rotas alternativas.
- Mais monstros e mais eventos (sinais de socorro, ilha que não existe, ondas de som no sonar).
- Qualidade gráfica adaptável (escala 3D, sombras, resolução do mar) por aparelho.
