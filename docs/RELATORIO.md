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
- Personagens a pé sem pulo, agachamento, escadas, ragdoll ou expressão facial; pedestres não atravessam ruas.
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
- A fluidez com os modelos novos não foi medida em celular.

## Pessoas, operações e efeitos

- Personagem que sai e entra no carro, pedestres nas calçadas, cabine 3D com mãos no volante.
- Moto e lancha na cidade, avião e helicóptero em um campo de pouso; rede local e música compartilhada.
- Três operações em várias etapas, liberadas em sequência.
- Luzes de freio, faróis e setas; semáforos obedecidos pelo trânsito comum; dois lagos com ondas; poças com pingos, respingos e escapamento na chuva; palmeiras ao vento; ajuste de cor por horário, brilho (qualidade Alta) e relâmpagos.

### Do documento de técnicas avançadas, o que não foi feito

- O renderizador usado (compatível com mais celulares) não oferece reflexo em espaço de tela, iluminação global em tempo real, névoa volumétrica, espalhamento sob a pele nem TAA.
- Moto, lancha, avião e helicóptero ainda são formas simples (blocos) com física básica; faltam modelos realistas e física própria.
- A rede local não foi testada entre dois aparelhos.
- Não há streaming de mundo aberto, pontes, rodovias, ragdoll, paralaxe nas texturas nem áudio 3D com efeito Doppler.
- Desempenho e aparência ainda não foram medidos em um celular real.

## Próximas etapas sugeridas
1. Ajustes a partir do teste no celular
2. Distritos com identidade (porto, indústria, centro) e pedestres
3. Personagens a pé e entrada no veículo
4. Música local e rádio
5. Multiplayer LAN e, depois, online
