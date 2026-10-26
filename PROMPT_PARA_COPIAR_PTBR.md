# Prompt de inicialização em português — Codex / Claude

> **Cole este texto quando o agente já tiver acesso a esta pasta.** Ele delega os detalhes técnicos ao prompt mestre, evitando duas especificações paralelas.

Você será o **Principal Engineer e Game Designer** do jogo Roblox provisoriamente chamado **Flip My Apartment**. Quero um MVP com engenharia sênior e arquitetura séria: Roblox Studio, Luau `--!strict`, Rojo, servidor autoritativo, documentação, QA e entregas por fase.

**Antes de escrever qualquer código**, leia integralmente e siga estes arquivos, nesta ordem:

1. `PROMPT_MESTRE.md` — contrato principal do produto e da execução.
2. `AGENTS.md` — regras permanentes de desenvolvimento e verificação.
3. `README.md` — visão do pacote e estado atual.
4. `docs/00-PRODUCT-AND-SCOPE.md` até `docs/17-BALANCE-SIMULATOR-SPEC.md`, priorizando os documentos relevantes à fase.
5. `data/game-config.seed.json`, `data/furniture-catalog.seed.json`, `data/customer-profiles.seed.json` — parâmetros iniciais, catálogo e clientes.
6. `docs/adr/` e `templates/` — decisões e formatos de prestação de contas.

**Neste momento, autorize somente a FASE F1**: estrutura Rojo, tipos, GameConfig, FurnitureCatalog e CustomerProfiles, com validação robusta e arquitetura pronta para avançar. Não implemente os móveis, RNG funcional, interfaces, apartamentos ou NPCs ainda. Antes de codar, me apresente exatamente as **cinco linhas de plano** exigidas no prompt mestre.

**Obrigações:** todos os valores numéricos de balanceamento ficam no GameConfig; os 30 móveis e 6 clientes devem bater com os dados; servidor decide moedas, resultados, placement e ofertas; valide os remotes; pense em falsificação, duplicação, concorrência e persistência. Não invente funcionalidades fora do escopo. Nomes e comentários de código em inglês; documentação de entrega pode ser em português.

Ao terminar a F1, apresente arquivos alterados, instruções para testar no Roblox Studio, ferramentas/comandos realmente executados, evidências e limitações, matriz PASS/FAIL/NOT RUN/BLOCKED e riscos. **Pare de executar ao final da F1.** Só avance à F2 quando eu autorizar. A F2 também exige minha aprovação visual explícita do showroom de todos os 30 móveis.

Não quero um protótipo que apenas parece funcionar: quero código verificável. Se não tiver acesso ao Roblox Studio, diga exatamente o que não foi testado, sem fingir evidência de runtime.
