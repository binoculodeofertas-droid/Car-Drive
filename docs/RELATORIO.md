# Protocolo Cinza — relatório da etapa 1

## Implementado e testado no computador
- 6 veículos com comportamento próprio (massa, potência, aderência, esterço, marchas)
- 3 classes: Bombeiro (jato de água), Policial (sirene), Corredor (nitro)
- Campanha de 12 fases x 10 missões, com os 5 tipos de objetivo, desbloqueio e créditos
- Suspensão por roda, direção Ackermann nas rodas dianteiras, câmbio automático com RPM,
  freio-motor, controle de tração e ABS
- Danos: integridade, perda de potência, amassado simples, peças soltas e fumaça
- Câmeras perto, longe, cabine e cinematográfica
- Dia, pôr do sol, noite, ciclo e chuva (pista molhada reduz a aderência)
- Perfis Baixo, Médio, Alto, Ultra e Automático; FPS 30, 45 e 60
- Garagem com compra e reparo; progresso salvo

## Limitações atuais
- **Visual estilizado**, não fotorrealista. Os modelos são gratuitos (CC0).
- **Sem personagens a pé**, pedestres, animações humanas ou entrada e saída do veículo.
- **Sem multiplayer** (LAN ou online). Salas online exigem um servidor.
- Sem música local, rádio, voz (push-to-talk) e bodycam.
- As 12 fases compartilham o mesmo mapa; os distritos não têm arquitetura própria.
- Só o cupê tem interior 3D na cabine; nos outros veículos ela é um painel desenhado sobre a tela.
- O cupê usa um modelo mais detalhado (cerca de 94 mil triângulos); a fluidez com ele ainda não foi medida em celular.
- O dano é simplificado: sem vidros quebrados ou deformação da malha.
- A polícia e os suspeitos seguem as ruas; não há navegação livre.
- O fogo não se espalha.
- **FPS e controles não foram testados em um celular real.**
- A chave em `keystore/` é só de depuração. Para publicar, use uma chave própria nos Secrets
  `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEY_ALIAS` e `ANDROID_KEYSTORE_PASSWORD`.

## Visual realista (carros e cidade)
- Carros, prédios e palmeiras CC0 gerados por IA: de perto há deformações, e alguns desenhos lembram marcas reais. Revise isso antes de publicar em loja.
- O ônibus e o caminhão de carga ainda são os modelos simples; postes, semáforos e hidrantes também.
- Ainda não há pedestres nem personagem a pé.
- A fluidez com os modelos novos não foi medida em celular.

## Próximas etapas sugeridas
1. Ajustes a partir do teste no celular
2. Distritos com identidade (porto, indústria, centro) e pedestres
3. Personagens a pé e entrada no veículo
4. Música local e rádio
5. Multiplayer LAN e, depois, online
