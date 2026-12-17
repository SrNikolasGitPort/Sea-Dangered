extends Node
## Barramento de sinais global.
## Os sistemas não se conhecem entre si: quem produz o fato emite aqui,
## quem se interessa escuta. Isso evita a teia de referências cruzadas.

## O mundo foi deslocado para manter o jogador perto da origem (origem flutuante).
## `deslocamento` é o valor que foi SUBTRAÍDO da posição de todos os nós do mundo.
signal origem_deslocada(deslocamento: Vector3)

signal dano_casco(quantidade: float, causa: String)
signal casco_reparado(quantidade: float)
signal barco_afundou()

signal monstro_avistado(monstro: Node3D)
signal monstro_morto(tipo: StringName)

signal evento_iniciado(id: StringName)
signal evento_finalizado(id: StringName)
signal tensao_mudou(valor: float)

signal jogador_morreu(causa: String)
signal chegou_ao_destino()

signal mensagem(texto: String, duracao: float)
signal inventario_mudou()
signal melhoria_comprada(id: StringName)
signal arma_mudou(id: StringName)
