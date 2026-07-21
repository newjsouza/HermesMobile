# ADR-0001: Utilizar SQLite como banco principal

## Contexto
Precisamos de um banco de dados persistente, embarcado e confiável para o Hermes Mobile rodar 100% offline.

## Decisão
SQLite via SQLite.swift. É nativo no iOS, zero setup, performático para o volume esperado (centenas de milhares de registros).

## Consequências
- Positivas: sem dependência externa, sem latência de rede, backup simples
- Negativas: limitações de concorrência (mitigadas com actor)

---

# ADR-0002: MLX Swift para inferência local

## Contexto
Precisamos rodar LLMs no dispositivo com performance aceitável no iPhone 16 Pro Max (Apple Silicon).

## Decisão
MLX Swift — framework nativo da Apple para ML em Apple Silicon. Suporta Qwen, Gemma, Phi em quantização Q4.

## Consequências
- Positivas: performance nativa, aceleração Neural Engine, modelos de código aberto
- Negativas: modelos limitados a ~4B params no dispositivo,下载 ocupam 1-3GB

---

# ADR-0003: Toda memória passa pelo MemoryManager

## Contexto
Precisamos garantir consistência e rastreabilidade em todas as operações de memória.

## Decisão
MemoryManager é o único ponto de entrada para escrita e leitura de memória. Nenhum módulo acessa SQLite diretamente.

## Consequências
- Positivas: auditoria fácil, consistência garantida, camada de cache natural
- Negativas: ponto central de contenção (mitigado com actor)

---

# ADR-0004: SwiftUI com arquitetura MVVM

## Contexto
Interface nativa iOS moderna, responsiva e de fácil manutenção.

## Decisão
SwiftUI com ObservableObject (ViewModels). Sem UIKit, sem storyboards.

## Consequências
- Positivas: desenvolvimento mais rápido, previews em tempo real, código declarativo
- Negativas: SwiftUI ainda tem limitações em componentes complexos

---

# ADR-0005: Actor-based concurrency

## Contexto
Múltiplos módulos concorrentes (Runtime, Memória, LLM) precisam compartilhar estado sem data races.

## Decisão
Todos os managers (MemoryManager, InferenceEngine, VoiceEngine) são Swift actors. Estado mutável protegido pelo sistema de atores.

## Consequências
- Positivas: segurança em concorrência, sem locks manuais
- Negativas: atores são relativamente novos no ecossistema Swift
