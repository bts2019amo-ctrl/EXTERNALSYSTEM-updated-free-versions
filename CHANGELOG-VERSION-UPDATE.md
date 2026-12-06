# Atualização de compatibilidade — EXTERNALSYSTEM

## Correções desta revisão

- iOS 16.0–16.7.x deixou de ser liberado pelo caminho de exploit nativo: `offsets_init` rejeita versões anteriores ao iOS 17. O AirLift só pode ser usado com pareamento já existente; a tela de primeiro pareamento não está conectada neste build.
- iOS 27 deixou de aceitar qualquer versão/build por número de versão. O caminho `worse_query` agora é liberado somente para os builds listados de iOS 27.0 e para iOS 27.3 Beta 1, build `24C5037i`.
- iOS 27.1, 27.2 e builds não listados ficam fora do caminho nativo até validação específica; o roteamento não presume compatibilidade.
- Mensagens de suporte foram alinhadas aos limites presentes no código: iOS 17.0–17.7.x, iOS 18.0–18.7.10, iOS 26.0–26.7.2, builds verificados de iOS 27.0 e iOS 27.3 Beta 1 (`24C5037i`).
- Testes de regressão agora cobrem a rejeição nativa no iOS 16 e os gates exatos dos builds de iOS 27.

## Limites de instalação e assinatura

- O app exige iOS 16.0 ou posterior. O projeto usa APIs SwiftUI de iOS 16; reduzir o mínimo para iOS 15 não é uma alteração segura de uma única configuração.
- O backend `worse_query` de iOS 26.1+ e iOS 27 exige um App Group próprio, autorizado no provisioning profile e presente na assinatura final. `FilzaCompatibility.entitlements` é apenas um modelo, não uma autorização.
- O artefato de GitHub Actions é unsigned. Sem a assinatura com App Group válido, o backend de versões altas recusará o acesso. Nenhum teste físico foi realizado nesta revisão.
