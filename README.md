# Moonch — Lua de Requeijão

Jogo cozy/incremental em Godot 4.5. Um rato come a lua, que é de requeijão.

## Protótipo atual: a mordida (3D)

Cena principal: `main3d.tscn`. Lua-planetinha (raio 6), bite_map equiretangular 2048×1024 que afunda os vértices da esfera; normal por pixel vem do gradiente do bite_map. O rato anda em volta da esfera com controle tanque e desce nos buracos que cava. O protótipo 2D (`main.tscn`) fica de referência.

### Protótipo 2D (referência)

- Lua com shader `bite_map` (imagem L8, profundidade por pixel, sem voxel) e 4 camadas de queijo.
- Rato com controle tanque, engorda conforme come; câmera abre quando ele engorda.
- Som desde o dia 1: 4 variações de "nhac" (pitch cai nas camadas fundas), "tec-tec" ao morder o vazio, ambiente.
- Migalhas na cor da camada + tremidinha de câmera.

**Controles:** W/S anda, A/D gira, ESPAÇO morde (segurar = mastiga), 1–5 troca nível de dente.
**Celular:** joystick na metade esquerda, botão NHAC na direita.

## Teste dos 60 segundos (antes de qualquer polimento)

1. Entrega pra alguém sem explicar nada além dos controles.
2. Aos 60 s aparece o aviso. Pergunta: "quer continuar mordendo?"
3. Anota: sorriu na 1ª mordida? Mordeu de novo sem você mandar? Reclamou de quê?

## Rodar

- PC: abre `project.godot` no Godot 4.5 e aperta F5.
- Web (celular pelo navegador): Projeto → Exportar → Web → `export/web/`.
- Android: instala Android SDK + JDK 17 no Godot (Editor → Configurações → Exportar → Android), Projeto → Exportar → Android → APK.

## Sons

Placeholders gerados por `tools/gen_audio.py` (numpy). Troca por gravação real (morder iogurte/requeijão perto do microfone) quando o loop estiver bom.
